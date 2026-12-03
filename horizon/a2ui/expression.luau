--!nonstrict
-- The `${...}` template language of `formatString` (horizon-gpui's horizon-a2ui
-- `expression.rs`): literal text, data paths (`${/user/name}`, `${name}`) and
-- renderer function calls (`${formatDate(value: ${/date}, format: 'yyyy')}`).
-- Same grammar, limits and errors as the A2UI reference parsers.
--
-- An Expr is `{ kind = "literal", value = <J value> }`, `{ kind = "path",
-- path = string }` or `{ kind = "call", name = string, args = { { key, value } } }`
-- (args in written order; a repeated key replaces the earlier one in place).

local J = require("@self/json")
local E = require("@self/error")
local xid = require("@self/xid")

local is_xid_continue = xid.is_xid_continue

local M = {}

M.MAX_TEMPLATE_LENGTH = 10000
M.MAX_PARTS = 1000
-- Nesting limit for interpolations and call arguments; every reference engine uses 100.
M.MAX_DEPTH = 100

local MAX_TEMPLATE_LENGTH, MAX_PARTS, MAX_DEPTH = M.MAX_TEMPLATE_LENGTH, M.MAX_PARTS, M.MAX_DEPTH

local function fail(message: string): never
	E.raise(E.expression(message))
end

-- Rust's `char::is_whitespace` (Unicode White_Space).
local function is_whitespace(c: number): boolean
	return (c >= 9 and c <= 13)
		or c == 32
		or c == 0x85
		or c == 0xA0
		or c == 0x1680
		or (c >= 0x2000 and c <= 0x200A)
		or c == 0x2028
		or c == 0x2029
		or c == 0x202F
		or c == 0x205F
		or c == 0x3000
end
M.is_whitespace = is_whitespace

-- `str::trim`: Unicode White_Space off both ends.
function M.trim(text: string): string
	local first, last = nil, 0
	for at, c in utf8.codes(text) do
		if not is_whitespace(c) then
			first = first or at
			last = at + #utf8.char(c) - 1
		end
	end
	if first == nil then
		return ""
	end
	return string.sub(text, first, last)
end

local function is_digit(c: number): boolean
	return c >= 48 and c <= 57
end

local function is_ascii_alpha(c: number): boolean
	return (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
end

local function text_of(chars: { number }, from: number, to: number): string
	-- Chunked: `utf8.char` takes its code points as arguments.
	local out = {}
	local i = from
	while i <= to do
		local j = math.min(to, i + 199)
		table.insert(out, utf8.char(table.unpack(chars, i, j)))
		i = j + 1
	end
	return table.concat(out)
end

local function literal(value: any)
	return { kind = "literal", value = value }
end

-- A scanner over `chars[from..to]` (1-based, inclusive); `pos` is 1-based.
local Scanner = {}
Scanner.__index = Scanner

local function scanner(chars: { number }, from: number, to: number)
	return setmetatable({ chars = chars, base = from - 1, len = to - from + 1, pos = 1 }, Scanner)
end

function Scanner:at_end(): boolean
	return self.pos > self.len
end

function Scanner:peek(offset: number): number
	local at = self.pos + offset
	if at > self.len then
		return 0
	end
	return self.chars[self.base + at]
end

function Scanner:next(): number
	local c = self:peek(0)
	self.pos += 1
	return c
end

function Scanner:eat(expected: string): boolean
	local matched = not self:at_end() and self:peek(0) == string.byte(expected)
	if matched then
		self.pos += 1
	end
	return matched
end

function Scanner:starts_with(text: string): boolean
	for offset = 1, #text do
		local at = self.pos + offset - 1
		if at > self.len or self.chars[self.base + at] ~= string.byte(text, offset) then
			return false
		end
	end
	return true
end

function Scanner:keyword(word: string): boolean
	if self:starts_with(word) and not is_xid_continue(self:peek(#word)) then
		self.pos += #word
		return true
	end
	return false
end

function Scanner:skip_whitespace()
	while not self:at_end() and is_whitespace(self:peek(0)) do
		self.pos += 1
	end
end

function Scanner:rest(): string
	return text_of(self.chars, self.base + self.pos, self.base + self.len)
end

-- Everything up to the `}` closing the `${` just consumed, as an absolute
-- (from, to) range; quoted strings may hold braces.
function Scanner:interpolation_content(): (number, number)
	local start = self.pos
	local balance = 1
	while not self:at_end() and balance > 0 do
		local c = self:next()
		if c == 123 then
			balance += 1
		elseif c == 125 then
			balance -= 1
		elseif c == 39 or c == 34 then
			while not self:at_end() do
				local d = self:next()
				if d == 92 then
					self.pos += 1
				elseif d == c then
					break
				end
			end
		end
	end
	if balance > 0 then
		fail("Unclosed interpolation: missing '}'")
	end
	return self.base + start, self.base + self.pos - 2
end

local ESCAPES = { [110] = 10, [116] = 9, [114] = 13 }

function Scanner:string_literal(): string
	local quote = self:next()
	local out = {}
	while not self:at_end() do
		local c = self:next()
		if c == 92 then
			local e = self:next()
			if e ~= 0 then
				table.insert(out, ESCAPES[e] or e)
			end
		elseif c == quote then
			break
		else
			table.insert(out, c)
		end
	end
	return text_of(out, 1, #out)
end

-- A digit, or `.` then a digit, optionally after one `+`/`-`.
function Scanner:at_number(): boolean
	local c = self:peek(0)
	local offset = if c == 45 or c == 43 then 1 else 0
	return is_digit(self:peek(offset)) or (self:peek(offset) == 46 and is_digit(self:peek(offset + 1)))
end

-- `^[+-]?(?:[0-9]+\.?[0-9]*|\.[0-9]+)(?:[eE][+-]?[0-9]+)?$`
local function valid_number(text: string): boolean
	local body = string.gsub(text, "^[+-]+", "")
	if #text - #body > 1 then
		return false
	end
	local i = 1
	local function run(): number
		local n = 0
		while string.find(body, "^%d", i) do
			i += 1
			n += 1
		end
		return n
	end
	local int_digits = run()
	local frac_digits = 0
	if string.sub(body, i, i) == "." then
		i += 1
		frac_digits = run()
	end
	if int_digits == 0 and frac_digits == 0 then
		return false
	end
	local e = string.sub(body, i, i)
	if e == "e" or e == "E" then
		i += 1
		local s = string.sub(body, i, i)
		if s == "+" or s == "-" then
			i += 1
		end
		if run() == 0 then
			return false
		end
	end
	return i == #body + 1
end
M.valid_number = valid_number

-- A JSON number for `value`: `-0` becomes `0` (every number is a Luau number,
-- so Rust's int/float split has no counterpart).
function M.number_from_f64(value: number): number
	if value == 0 then
		return 0
	end
	return value
end

function Scanner:number_literal(): number
	local start = self.pos
	local c = self:peek(0)
	if c == 45 or c == 43 then
		self.pos += 1
	end
	while not self:at_end() and (is_digit(self:peek(0)) or self:peek(0) == 46) do
		self.pos += 1
	end
	c = self:peek(0)
	if c == 101 or c == 69 then
		self.pos += 1
		c = self:peek(0)
		if c == 43 or c == 45 then
			self.pos += 1
		end
		while is_digit(self:peek(0)) do
			self.pos += 1
		end
	end
	local text = text_of(self.chars, self.base + start, self.base + self.pos - 1)
	if not valid_number(text) then
		fail(`Invalid number literal: '{text}'`)
	end
	local negative = string.sub(text, 1, 1) == "-"
	local magnitude = tonumber((string.gsub(text, "^[+-]", "")))
	if magnitude == nil then
		fail(`Invalid number literal: '{text}'`)
	end
	if magnitude == math.huge then
		fail(`Number literal is out of range: '{text}'`)
	end
	return M.number_from_f64(if negative then -magnitude else magnitude)
end

-- `@name` (ASCII) for system functions, else a run of XID_Continue characters, `/`, `.` and `-`.
function Scanner:path_or_identifier(): string
	local start = self.pos
	if self:peek(0) == 64 then
		local c = self:peek(1)
		if not (is_ascii_alpha(c) or c == 95) then
			fail("Invalid identifier starting with '@' in expression")
		end
		self.pos += 1
		while not self:at_end() do
			c = self:peek(0)
			if not (is_ascii_alpha(c) or is_digit(c) or c == 95) then
				break
			end
			self.pos += 1
		end
	else
		while not self:at_end() do
			local c = self:peek(0)
			if not (is_xid_continue(c) or c == 47 or c == 46 or c == 45) then
				break
			end
			self.pos += 1
		end
	end
	return text_of(self.chars, self.base + start, self.base + self.pos - 1)
end

local parse_expression

local function expression(s, depth: number)
	if depth > MAX_DEPTH then
		fail("Max recursion depth reached in parse")
	end
	s:skip_whitespace()
	if s:at_end() then
		return literal("")
	end
	if s:starts_with("${") then
		s.pos += 2
		local from, to = s:interpolation_content()
		return parse_expression(s.chars, from, to, depth + 1)
	end
	local c = s:peek(0)
	if c == 39 or c == 34 then
		return literal(s:string_literal())
	end
	if s:at_number() then
		return literal(s:number_literal())
	end
	if s:keyword("true") then
		return literal(true)
	end
	if s:keyword("false") then
		return literal(false)
	end
	if s:keyword("null") then
		return literal("")
	end
	local token = s:path_or_identifier()
	s:skip_whitespace()
	if s:peek(0) == 40 then
		-- function_call
		local name = token
		s.pos += 1
		s:skip_whitespace()
		local args = {}
		while not s:at_end() and s:peek(0) ~= 41 do
			local start = s.pos
			while not s:at_end() and is_xid_continue(s:peek(0)) do
				s.pos += 1
			end
			local arg = text_of(s.chars, s.base + start, s.base + s.pos - 1)
			s:skip_whitespace()
			if not s:eat(":") then
				fail(`Expected ':' after argument name '{arg}' in function '{name}'`)
			end
			s:skip_whitespace()
			local value = expression(s, depth + 1)
			local slot = nil
			for _, entry in args do
				if entry.key == arg then
					slot = entry
					break
				end
			end
			if slot then
				slot.value = value
			else
				table.insert(args, { key = arg, value = value })
			end
			s:skip_whitespace()
			if s:eat(",") then
				s:skip_whitespace()
			end
		end
		if not s:eat(")") then
			fail(`Expected ')' after function arguments for '{name}'`)
		end
		return { kind = "call", name = name, args = args }
	end
	if string.sub(token, 1, 1) == "@" then
		fail(`Expected '(' after function name '{token}'`)
	end
	if token == "" then
		return literal("")
	end
	return { kind = "path", path = token }
end

function parse_expression(chars: { number }, from: number, to: number, depth: number)
	if depth > MAX_DEPTH then
		fail("Max recursion depth reached in parse")
	end
	while from <= to and is_whitespace(chars[from]) do
		from += 1
	end
	while to >= from and is_whitespace(chars[to]) do
		to -= 1
	end
	if from > to then
		return literal("")
	end
	local s = scanner(chars, from, to)
	local result = expression(s, depth)
	if not s:at_end() then
		fail(`Unexpected characters at end of expression: '{s:rest()}'`)
	end
	return result
end

local function parse(chars: { number }, from: number, to: number, depth: number): { any }
	if depth > MAX_DEPTH then
		fail("Max recursion depth reached in parse")
	end
	local len = to - from + 1
	if len > MAX_TEMPLATE_LENGTH then
		fail(`Expression template length ({len}) exceeds maximum limit ({MAX_TEMPLATE_LENGTH})`)
	end
	local parts = {}
	local text = {}
	local s = scanner(chars, from, to)
	local count = 0
	local function flush()
		local joined = table.concat(text)
		table.clear(text)
		if joined ~= "" then
			table.insert(parts, literal(joined))
		end
	end
	while not s:at_end() do
		count += 1
		if count > MAX_PARTS then
			fail(`Expression parts count exceeds maximum limit ({MAX_PARTS})`)
		end
		if s:starts_with("${") then
			s.pos += 2
			local a, b = s:interpolation_content()
			local part = parse_expression(chars, a, b, depth + 1)
			if part.kind == "literal" and type(part.value) == "string" then
				table.insert(text, part.value)
			else
				flush()
				table.insert(parts, part)
			end
		elseif s:starts_with("\\${") then
			s.pos += 3
			table.insert(text, "${")
		else
			local start = s.pos
			while not s:at_end() and not s:starts_with("${") and not s:starts_with("\\${") do
				s.pos += 1
			end
			table.insert(text, text_of(chars, s.base + start, s.base + s.pos - 1))
		end
	end
	flush()
	return parts
end

-- Parses a template into parts; adjacent literal text is joined, empty text dropped.
function M.parse_template(input: string): { any }
	local chars = {}
	for _, c in utf8.codes(input) do
		table.insert(chars, c)
	end
	return parse(chars, 1, #chars, 0)
end

-- The reference parsers' JSON shape (`"text"`, `{path}`, `{call, args, returnType}`).
function M.to_json(expr): any
	if expr.kind == "literal" then
		return J.clone(expr.value)
	elseif expr.kind == "path" then
		return J.obj("path", expr.path)
	end
	local args = J.object()
	for _, entry in expr.args do
		J.set(args, entry.key, M.to_json(entry.value))
	end
	return J.obj("call", expr.name, "args", args, "returnType", "any")
end

return table.freeze(M)
