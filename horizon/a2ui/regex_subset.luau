--!nonstrict
-- A2UI regex dialect: parser, static safety guard, and backtracking matcher.
-- Port of horizon-a2ui/src/regex_subset.rs (itself ported from the A2UI project's reference regex subset, Apache-2.0).
--
-- The dialect is a portable subset of ECMAScript `Pattern` syntax evaluated in Unicode (`u`) mode with no other
-- flags. Matching runs over Unicode scalar values with search semantics, like `RegExp.prototype.test`.
--
-- Errors: `new`/`regex_test` return `nil, message, code` where `message` is Rust's `RegexError` Display text and
-- `code` one of the codes below.

local M = {}

M.MAX_PATTERN_CODE_POINTS = 256
M.MAX_VALUE_CODE_POINTS = 4096

local MAX_QUANTIFIER_BOUND = 65535
local MAX_CODE_POINT = 0x10FFFF
local SURROGATE_START = 0xD800
local SURROGATE_END = 0xDFFF

local UNSUPPORTED_SYNTAX = "UNSUPPORTED_SYNTAX"
local PATTERN_TOO_LONG = "PATTERN_TOO_LONG"
local NESTED_QUANTIFIER = "NESTED_QUANTIFIER"
local OVERLAPPING_ALTERNATION = "OVERLAPPING_ALTERNATION"
local ADJACENT_OVERLAP = "ADJACENT_OVERLAP"
M.UNSUPPORTED_SYNTAX = UNSUPPORTED_SYNTAX
M.PATTERN_TOO_LONG = PATTERN_TOO_LONG
M.NESTED_QUANTIFIER = NESTED_QUANTIFIER
M.OVERLAPPING_ALTERNATION = OVERLAPPING_ALTERNATION
M.ADJACENT_OVERLAP = ADJACENT_OVERLAP

local function error_message(code: string, detail: string): string
	return `Invalid or unsafe regex pattern ({code}): {detail}`
end

-- Decodes UTF-8 into an array of code points. Invalid UTF-8 is not a Rust `&str`; treat bytes as Latin-1 then.
local function to_cps(text: string): { number }
	local out = {}
	if utf8.len(text) == nil then
		for i = 1, #text do
			out[i] = string.byte(text, i)
		end
		return out
	end
	for _, cp in utf8.codes(text) do
		table.insert(out, cp)
	end
	return out
end

-- ---------------------------------------------------------------------------------------------------------------
-- Code-point ranges: arrays of { lo, hi } closed intervals
-- ---------------------------------------------------------------------------------------------------------------

local DIGIT_RANGES = { { 0x30, 0x39 } }
local WORD_RANGES = { { 0x30, 0x39 }, { 0x41, 0x5A }, { 0x5F, 0x5F }, { 0x61, 0x7A } }
local SPACE_RANGES = {
	{ 0x09, 0x0D },
	{ 0x20, 0x20 },
	{ 0xA0, 0xA0 },
	{ 0x1680, 0x1680 },
	{ 0x2000, 0x200A },
	{ 0x2028, 0x2029 },
	{ 0x202F, 0x202F },
	{ 0x205F, 0x205F },
	{ 0x3000, 0x3000 },
	{ 0xFEFF, 0xFEFF },
}
local LINE_TERMINATOR_RANGES = { { 0x0A, 0x0A }, { 0x0D, 0x0D }, { 0x2028, 0x2029 } }

local function copy_ranges(ranges)
	local out = table.create(#ranges)
	for i, r in ranges do
		out[i] = { r[1], r[2] }
	end
	return out
end

local function exclude_surrogates(lo: number, hi: number, out)
	if lo > hi then
		return
	end
	if hi < SURROGATE_START or lo > SURROGATE_END then
		table.insert(out, { lo, hi })
		return
	end
	if lo < SURROGATE_START then
		table.insert(out, { lo, SURROGATE_START - 1 })
	end
	if hi > SURROGATE_END then
		table.insert(out, { SURROGATE_END + 1, hi })
	end
end

-- Sorts, merges, and strips surrogates from intervals.
local function normalize_ranges(ranges)
	local split = {}
	for _, r in ranges do
		exclude_surrogates(r[1], r[2], split)
	end
	table.sort(split, function(a, b)
		if a[1] ~= b[1] then
			return a[1] < b[1]
		end
		return a[2] < b[2]
	end)
	local merged = {}
	for _, curr in split do
		local prev = merged[#merged]
		if prev and curr[1] <= prev[2] + 1 then
			prev[2] = math.max(prev[2], curr[2])
		else
			table.insert(merged, { curr[1], curr[2] })
		end
	end
	return merged
end

-- Complement of `ranges` over all Unicode scalar values.
local function complement_ranges(ranges)
	local result = {}
	local cursor = 0
	for _, r in normalize_ranges(ranges) do
		if r[1] > cursor then
			exclude_surrogates(cursor, r[1] - 1, result)
		end
		cursor = r[2] + 1
	end
	if cursor <= MAX_CODE_POINT then
		exclude_surrogates(cursor, MAX_CODE_POINT, result)
	end
	return result
end

-- Whether two normalized interval lists intersect.
local function ranges_overlap(a, b): boolean
	local i, j = 1, 1
	while i <= #a and j <= #b do
		if a[i][2] < b[j][1] then
			i += 1
		elseif b[j][2] < a[i][1] then
			j += 1
		else
			return true
		end
	end
	return false
end

local function ranges_contain(ranges, cp: number): boolean
	local lo, hi = 1, #ranges
	while lo <= hi do
		local mid = (lo + hi) // 2
		local r = ranges[mid]
		if r[2] < cp then
			lo = mid + 1
		elseif r[1] > cp then
			hi = mid - 1
		else
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------------------------------------------------------
-- Parser
-- Nodes: { kind = "Empty" } | { kind = "CharSet", ranges } | { kind = "Group", child }
--   | { kind = "Lookahead", negated, child } | { kind = "Anchor", anchor } | { kind = "Concat", items }
--   | { kind = "Alt", items } | { kind = "Repeat", child, min, max (nil = unbounded), lazy }
-- Anchors: "Start" | "End" | "WordBoundary" | "NotWordBoundary".
-- Parse errors (Rust's `PResult` Err) are raised as { detail = string }.
-- ---------------------------------------------------------------------------------------------------------------

local ParseFail = {}
ParseFail.__index = ParseFail

local function fail(detail: string): never
	error(setmetatable({ detail = detail }, ParseFail), 0)
end

local function byte(c: string): number
	return string.byte(c)
end

local Scanner = {}
Scanner.__index = Scanner

function Scanner.new(cps)
	return setmetatable({ cps = cps, pos = 0 }, Scanner)
end

function Scanner:eof(): boolean
	return self.pos >= #self.cps
end

function Scanner:peek(offset: number): number?
	return self.cps[self.pos + offset + 1]
end

function Scanner:next(): number
	local cp = self:peek(0)
	if cp == nil then
		fail("Unexpected end of pattern")
	end
	self.pos += 1
	return cp
end

function Scanner:eat(cp: number): boolean
	local hit = self:peek(0) == cp
	if hit then
		self.pos += 1
	end
	return hit
end

local SYNTAX_CHARS = {}
for _, c in { "^", "$", "\\", ".", "*", "+", "?", "(", ")", "[", "]", "{", "}", "|", "/" } do
	SYNTAX_CHARS[byte(c)] = true
end

local function is_syntax_char(cp: number): boolean
	return SYNTAX_CHARS[cp] == true
end

local function class_escape(cp: number)
	if cp == byte("d") then
		return copy_ranges(DIGIT_RANGES)
	elseif cp == byte("D") then
		return complement_ranges(DIGIT_RANGES)
	elseif cp == byte("w") then
		return copy_ranges(WORD_RANGES)
	elseif cp == byte("W") then
		return complement_ranges(WORD_RANGES)
	elseif cp == byte("s") then
		return copy_ranges(SPACE_RANGES)
	elseif cp == byte("S") then
		return complement_ranges(SPACE_RANGES)
	end
	return nil
end

local CONTROL = { [byte("t")] = 0x09, [byte("n")] = 0x0A, [byte("v")] = 0x0B, [byte("f")] = 0x0C, [byte("r")] = 0x0D }

local function control_escape(cp: number): number?
	return CONTROL[cp]
end

local function is_ascii_digit(cp: number?): boolean
	return cp ~= nil and cp >= 0x30 and cp <= 0x39
end

-- `char::to_digit(16)`: ASCII 0-9, a-f, A-F.
local function hex_digit(cp: number?): number?
	if cp == nil then
		return nil
	elseif cp >= 0x30 and cp <= 0x39 then
		return cp - 0x30
	elseif cp >= 0x61 and cp <= 0x66 then
		return cp - 0x61 + 10
	elseif cp >= 0x41 and cp <= 0x46 then
		return cp - 0x41 + 10
	end
	return nil
end

local function parse_fixed_hex(s, digits: number): number
	local value = 0
	for _ = 1, digits do
		local hv = hex_digit(s:peek(0))
		if hv == nil then
			fail("Invalid hexadecimal escape")
		end
		s.pos += 1
		value = value * 16 + hv
	end
	return value
end

local function reject_if_surrogate(cp: number): number
	if cp >= SURROGATE_START and cp <= SURROGATE_END then
		fail("Surrogate code point escape is not supported")
	end
	return cp
end

local function parse_braced_hex(s): number
	local value, count = 0, 0
	while true do
		local c = s:peek(0)
		if c == nil or c == byte("}") then
			break
		end
		local hv = hex_digit(c)
		if hv == nil then
			fail("Invalid braced Unicode escape")
		end
		s.pos += 1
		value = value * 16 + hv
		count += 1
		if value > MAX_CODE_POINT then
			fail("Unicode escape exceeds U+10FFFF")
		end
	end
	if count == 0 or not s:eat(byte("}")) then
		fail("Malformed braced Unicode escape")
	end
	return reject_if_surrogate(value)
end

local function parse_unicode_escape(s): number
	if not s:eat(byte("{")) then
		return reject_if_surrogate(parse_fixed_hex(s, 4))
	end
	return parse_braced_hex(s)
end

local function parse_numeric_or_hex_escape(s, cp: number): number?
	if cp == byte("0") then
		if is_ascii_digit(s:peek(0)) then
			fail("Octal escape is not supported")
		end
		return 0
	elseif cp >= byte("1") and cp <= byte("9") then
		fail("Backreference or octal escape is not supported")
	elseif cp == byte("x") then
		return parse_fixed_hex(s, 2)
	elseif cp == byte("u") then
		return parse_unicode_escape(s)
	end
	return nil
end

-- Returns an Escape: { kind = "Single", cp } | { kind = "Ranges", ranges } | { kind = "Anchor", anchor }.
local function parse_escape(s, in_class: boolean)
	local cp = s:peek(0)
	if cp == nil then
		fail("Trailing backslash in pattern")
	end
	s.pos += 1
	if cp == byte("b") then
		if in_class then
			return { kind = "Single", cp = 0x08 }
		end
		return { kind = "Anchor", anchor = "WordBoundary" }
	elseif cp == byte("B") then
		if in_class then
			fail("\\B is not supported inside a character class")
		end
		return { kind = "Anchor", anchor = "NotWordBoundary" }
	end
	local ranges = class_escape(cp)
	if ranges then
		return { kind = "Ranges", ranges = ranges }
	end
	local control = control_escape(cp)
	if control then
		return { kind = "Single", cp = control }
	end
	local value = parse_numeric_or_hex_escape(s, cp)
	if value ~= nil then
		return { kind = "Single", cp = value }
	end
	if is_syntax_char(cp) or (in_class and cp == byte("-")) then
		return { kind = "Single", cp = cp }
	end
	fail("Unsupported escape sequence")
end

-- Parses one class atom: its single code point (if any) and its ranges.
local function parse_class_atom(s): (number?, any)
	local c = s:peek(0)
	if c == byte("\\") then
		s.pos += 1
		local esc = parse_escape(s, true)
		if esc.kind == "Single" then
			return esc.cp, { { esc.cp, esc.cp } }
		elseif esc.kind == "Ranges" then
			return nil, esc.ranges
		end
		error("anchors are rejected inside classes")
	elseif c == byte("[") then
		fail("Nested character class is not supported")
	elseif c == byte("&") and s:peek(1) == byte("&") then
		fail("Character class intersection is not supported")
	end
	local lit = s:next()
	return lit, { { lit, lit } }
end

local function parse_class_item(s)
	local first_single, first_ranges = parse_class_atom(s)
	if s:peek(0) ~= byte("-") or s:peek(1) == byte("]") then
		return first_ranges
	end
	s.pos += 1
	if s:peek(0) == byte("-") then
		fail("Character class subtraction is not supported")
	end
	local second_single = parse_class_atom(s)
	if first_single == nil or second_single == nil then
		fail("Character class escape cannot form a range")
	end
	if first_single > second_single then
		fail("Character class range out of order")
	end
	return { { first_single, second_single } }
end

local function parse_class(s)
	local negated = s:eat(byte("^"))
	local ranges = {}
	while not s:eof() and s:peek(0) ~= byte("]") do
		for _, r in parse_class_item(s) do
			table.insert(ranges, r)
		end
	end
	if not s:eat(byte("]")) then
		fail("Unclosed character class")
	end
	if #ranges == 0 then
		fail("Empty character class")
	end
	local normalized = normalize_ranges(ranges)
	return { kind = "CharSet", ranges = if negated then complement_ranges(normalized) else normalized }
end

local U64_MAX_TEXT = "18446744073709551615"
local SATURATED = math.huge

-- Returns the decimal value (saturating at u64::MAX, represented as `math.huge`), or nil when no digit.
local function parse_decimal_int(s): number?
	local value: number? = nil
	while is_ascii_digit(s:peek(0)) do
		local d = s:peek(0) - 0x30
		s.pos += 1
		local v = (value or 0) * 10 + d
		if v >= 18446744073709551615 then
			v = SATURATED
		end
		value = v
	end
	return value
end

local function int_text(n: number): string
	if n == SATURATED then
		return U64_MAX_TEXT
	end
	return string.format("%d", n)
end

local MALFORMED = "Malformed brace quantifier"

local function parse_braced_bounds(s): (number, number?)
	local min = parse_decimal_int(s)
	if min == nil then
		fail(MALFORMED)
	end
	if min > MAX_QUANTIFIER_BOUND then
		fail(`Quantifier lower bound {int_text(min)} exceeds {MAX_QUANTIFIER_BOUND}`)
	end
	if s:eat(byte("}")) then
		return min, min
	end
	if not s:eat(byte(",")) then
		fail(MALFORMED)
	end
	if s:eat(byte("}")) then
		return min, nil
	end
	local max = parse_decimal_int(s)
	if max == nil or not s:eat(byte("}")) then
		fail(MALFORMED)
	end
	if max > MAX_QUANTIFIER_BOUND then
		fail(`Quantifier upper bound {int_text(max)} exceeds {MAX_QUANTIFIER_BOUND}`)
	end
	if max < min then
		fail("Quantifier minimum exceeds maximum")
	end
	return min, max
end

local function is_quantifier_start(cp: number?): boolean
	return cp == byte("*") or cp == byte("+") or cp == byte("?") or cp == byte("{")
end

local function parse_quantifier(s, child)
	local c = s:next()
	local min, max
	if c == byte("*") then
		min, max = 0, nil
	elseif c == byte("+") then
		min, max = 1, nil
	elseif c == byte("?") then
		min, max = 0, 1
	else
		min, max = parse_braced_bounds(s)
	end
	local lazy = s:eat(byte("?"))
	if is_quantifier_start(s:peek(0)) then
		fail("Possessive or chained quantifiers are not supported")
	end
	return { kind = "Repeat", child = child, min = min, max = max, lazy = lazy }
end

local parse_disjunction

local function parse_group(s)
	if not s:eat(byte("?")) then
		local body = parse_disjunction(s)
		if not s:eat(byte(")")) then
			fail("Unclosed group")
		end
		return { kind = "Group", child = body }
	end
	local modifier = s:peek(0)
	if modifier ~= byte(":") and modifier ~= byte("=") and modifier ~= byte("!") then
		fail("Unsupported group extension")
	end
	s.pos += 1
	local body = parse_disjunction(s)
	if not s:eat(byte(")")) then
		fail("Unclosed group")
	end
	if modifier == byte(":") then
		return { kind = "Group", child = body }
	end
	return { kind = "Lookahead", negated = modifier == byte("!"), child = body }
end

local function parse_atom(s)
	local cp = s:next()
	if cp == byte("^") then
		return { kind = "Anchor", anchor = "Start" }
	elseif cp == byte("$") then
		return { kind = "Anchor", anchor = "End" }
	elseif cp == byte(".") then
		return { kind = "CharSet", ranges = complement_ranges(LINE_TERMINATOR_RANGES) }
	elseif cp == byte("[") then
		return parse_class(s)
	elseif cp == byte("(") then
		return parse_group(s)
	elseif cp == byte("\\") then
		local esc = parse_escape(s, false)
		if esc.kind == "Anchor" then
			return { kind = "Anchor", anchor = esc.anchor }
		elseif esc.kind == "Ranges" then
			return { kind = "CharSet", ranges = esc.ranges }
		end
		return { kind = "CharSet", ranges = { { esc.cp, esc.cp } } }
	elseif cp == byte("{") or cp == byte("}") or cp == byte("]") then
		fail("Unescaped brace or bracket is not supported")
	elseif cp == byte("*") or cp == byte("+") or cp == byte("?") then
		fail("Nothing to repeat")
	end
	return { kind = "CharSet", ranges = { { cp, cp } } }
end

local function parse_term(s)
	local atom = parse_atom(s)
	if not is_quantifier_start(s:peek(0)) then
		return atom
	end
	if atom.kind == "Anchor" or atom.kind == "Lookahead" then
		fail("Quantifier on an assertion is not supported")
	end
	return parse_quantifier(s, atom)
end

local function parse_alternative(s)
	local items = {}
	while not s:eof() and s:peek(0) ~= byte("|") and s:peek(0) ~= byte(")") do
		table.insert(items, parse_term(s))
	end
	if #items == 0 then
		return { kind = "Empty" }
	elseif #items == 1 then
		return items[1]
	end
	return { kind = "Concat", items = items }
end

function parse_disjunction(s)
	local branches = { parse_alternative(s) }
	while s:eat(byte("|")) do
		table.insert(branches, parse_alternative(s))
	end
	if #branches == 1 then
		return branches[1]
	end
	return { kind = "Alt", items = branches }
end

-- Returns `tree, nil` or `nil, detail`.
local function parse_regex_subset(pattern: string)
	local s = Scanner.new(to_cps(pattern))
	local ok, result = pcall(function()
		local tree = parse_disjunction(s)
		if not s:eof() then
			fail("Unmatched closing parenthesis")
		end
		return tree
	end)
	if ok then
		return result, nil
	end
	if type(result) == "table" and getmetatable(result) == ParseFail then
		return nil, result.detail
	end
	error(result, 0)
end

-- ---------------------------------------------------------------------------------------------------------------
-- Static safety analysis
-- ---------------------------------------------------------------------------------------------------------------

local EMPTY = {}

-- Strips outer group wrappers.
local function unwrap(node)
	local curr = node
	while curr.kind == "Group" do
		curr = curr.child
	end
	return curr
end

local function children_of(node)
	local k = node.kind
	if k == "Group" or k == "Lookahead" or k == "Repeat" then
		return { node.child }
	elseif k == "Concat" or k == "Alt" then
		return node.items
	end
	return EMPTY
end

-- Whether `node` can match the empty string.
local function nullable(node): boolean
	local k = node.kind
	if k == "Empty" or k == "Anchor" or k == "Lookahead" then
		return true
	elseif k == "CharSet" then
		return false
	elseif k == "Repeat" and node.min == 0 then
		return true
	elseif k == "Alt" then
		for _, b in node.items do
			if nullable(b) then
				return true
			end
		end
		return false
	end
	for _, c in children_of(node) do
		if not nullable(c) then
			return false
		end
	end
	return true
end

-- Code points that can start a non-empty match of `node`.
local function first(node)
	local k = node.kind
	if k == "CharSet" then
		return copy_ranges(node.ranges)
	elseif k == "Group" then
		return first(node.child)
	elseif k == "Repeat" then
		if node.max == 0 then
			return {}
		end
		return first(node.child)
	elseif k == "Alt" then
		local acc = {}
		for _, b in node.items do
			for _, r in first(b) do
				table.insert(acc, r)
			end
		end
		return normalize_ranges(acc)
	elseif k == "Concat" then
		local acc = {}
		for _, item in node.items do
			for _, r in first(item) do
				table.insert(acc, r)
			end
			if not nullable(item) then
				break
			end
		end
		return normalize_ranges(acc)
	end
	return {}
end

-- Union of all character sets consumed by `node` outside lookaheads.
local function chars(node)
	local k = node.kind
	local children
	if k == "CharSet" then
		return copy_ranges(node.ranges)
	elseif k == "Group" then
		children = { node.child }
	elseif k == "Repeat" then
		children = if node.max == 0 then EMPTY else { node.child }
	elseif k == "Concat" or k == "Alt" then
		children = node.items
	else
		children = EMPTY
	end
	if #children == 0 then
		return {}
	end
	local acc = {}
	for _, c in children do
		for _, r in chars(c) do
			table.insert(acc, r)
		end
	end
	return normalize_ranges(acc)
end

-- Whether `node` or any descendant is an unbounded quantifier.
local function has_unbounded(node): boolean
	if node.kind == "Repeat" and node.max == nil then
		return true
	end
	for _, c in children_of(node) do
		if has_unbounded(c) then
			return true
		end
	end
	return false
end

-- Rule 2: a quantifier with upper bound above 1 over a subexpression containing an unbounded quantifier.
local function has_nested_quantifier(node): boolean
	if node.kind == "Repeat" and (node.max == nil or node.max > 1) and has_unbounded(node.child) then
		return true
	end
	for _, c in children_of(node) do
		if has_nested_quantifier(c) then
			return true
		end
	end
	return false
end

local function branches_overlap(branches): boolean
	local first_sets = {}
	for i, b in branches do
		first_sets[i] = first(unwrap(b))
	end
	for i = 1, #first_sets do
		for j = i + 1, #first_sets do
			if ranges_overlap(first_sets[i], first_sets[j]) then
				return true
			end
		end
	end
	return false
end

-- Rule 3: an unbounded quantifier over an alternation whose branches share a first character.
local function has_overlapping_alternation(node): boolean
	if node.kind == "Repeat" and node.max == nil then
		local inner = unwrap(node.child)
		if inner.kind == "Alt" and branches_overlap(inner.items) then
			return true
		end
	end
	for _, c in children_of(node) do
		if has_overlapping_alternation(c) then
			return true
		end
	end
	return false
end

-- `tail` is `items[from..]`.
local function follows_with_overlapping_unbounded(x_chars, items, from: number): boolean
	for i = from, #items do
		local item = items[i]
		local u = unwrap(item)
		if u.kind == "Repeat" and u.max == nil and ranges_overlap(x_chars, chars(u.child)) then
			return true
		end
		if not nullable(item) then
			break
		end
	end
	return false
end

local function concat_has_adjacent_overlap(items): boolean
	for i, item in items do
		local u = unwrap(item)
		if u.kind == "Repeat" and u.max == nil and follows_with_overlapping_unbounded(chars(u.child), items, i + 1) then
			return true
		end
	end
	return false
end

-- Rule 4: overlapping unbounded atoms adjacent in a concatenation, separated only by nullable items.
local function has_adjacent_overlap(node): boolean
	if node.kind == "Concat" and concat_has_adjacent_overlap(node.items) then
		return true
	end
	for _, c in children_of(node) do
		if has_adjacent_overlap(c) then
			return true
		end
	end
	return false
end

-- Applies safety rules 2-4 to a parsed tree, returning the first rejection code.
local function check_regex_safety(tree): string?
	if has_nested_quantifier(tree) then
		return NESTED_QUANTIFIER
	elseif has_overlapping_alternation(tree) then
		return OVERLAPPING_ALTERNATION
	elseif has_adjacent_overlap(tree) then
		return ADJACENT_OVERLAP
	end
	return nil
end

-- Length check, parse, then safety check. Returns `tree` or `nil, message, code`.
local function analyze(pattern: string)
	if #to_cps(pattern) > M.MAX_PATTERN_CODE_POINTS then
		local detail = `Pattern exceeds maximum length of {M.MAX_PATTERN_CODE_POINTS} code points`
		return nil, error_message(PATTERN_TOO_LONG, detail), PATTERN_TOO_LONG
	end
	local tree, detail = parse_regex_subset(pattern)
	if tree == nil then
		return nil, error_message(UNSUPPORTED_SYNTAX, detail), UNSUPPORTED_SYNTAX
	end
	local code = check_regex_safety(tree)
	if code then
		return nil, error_message(code, `Unsafe regex pattern ({code})`), code
	end
	return tree
end

-- ---------------------------------------------------------------------------------------------------------------
-- Backtracking matcher
-- Instructions (program is 0-based to mirror Rust's pcs; registers are 0-based too):
--   Char{ranges} | Assert{anchor} | Split{first, second} | Jmp{target} | Look{negated, next}
--   | RepeatInit{counter} | RepeatCheck{counter, min, max?, lazy, exit} | IterStart{mark}
--   | IterEnd{counter, mark, min, check} | Match
-- ---------------------------------------------------------------------------------------------------------------

local MATCH = { op = "Match" }

local function compile(tree)
	local program = {}
	local len = 0
	local registers = 0

	local function push(inst): number
		program[len] = inst
		len += 1
		return len - 1
	end

	local function emit(node)
		local k = node.kind
		if k == "Empty" then
			return
		elseif k == "CharSet" then
			push({ op = "Char", ranges = node.ranges })
		elseif k == "Anchor" then
			push({ op = "Assert", anchor = node.anchor })
		elseif k == "Group" then
			emit(node.child)
		elseif k == "Concat" then
			for _, item in node.items do
				emit(item)
			end
		elseif k == "Lookahead" then
			local look = push(MATCH)
			emit(node.child)
			push(MATCH)
			program[look] = { op = "Look", negated = node.negated, next = len }
		elseif k == "Alt" then
			local jumps = {}
			local branches = node.items
			for i, branch in branches do
				if i == #branches then
					emit(branch)
					break
				end
				local split = push(MATCH)
				emit(branch)
				table.insert(jumps, push(MATCH))
				program[split] = { op = "Split", first = split + 1, second = len }
			end
			local finish = len
			for _, jump in jumps do
				program[jump] = { op = "Jmp", target = finish }
			end
		elseif k == "Repeat" then
			local counter, mark = registers, registers + 1
			registers += 2
			push({ op = "RepeatInit", counter = counter })
			local check = push(MATCH)
			push({ op = "IterStart", mark = mark })
			emit(node.child)
			push({ op = "IterEnd", counter = counter, mark = mark, min = node.min, check = check })
			program[check] = {
				op = "RepeatCheck",
				counter = counter,
				min = node.min,
				max = node.max,
				lazy = node.lazy,
				exit = len,
			}
		end
	end

	emit(tree)
	push(MATCH)
	return program, registers
end

-- `text` is a 1-based code-point array; `pos` is 0-based.
local function is_word_at(text, pos: number): boolean
	local c = text[pos + 1]
	return c ~= nil
		and ((c >= 0x30 and c <= 0x39) or (c >= 0x41 and c <= 0x5A) or (c >= 0x61 and c <= 0x7A) or c == 0x5F)
end

-- ASCII word boundary between `pos - 1` and `pos`.
local function is_boundary(text, pos: number): boolean
	return (pos > 0 and is_word_at(text, pos - 1)) ~= is_word_at(text, pos)
end

-- Stack frames are stored flat: { kind, a, b } triples; kind 1 = Branch{pc=a, pos=b}, 2 = Restore{reg=a, value=b}.
-- `st` = { n = top count }.

local function set_reg(regs, st, reg: number, value: number)
	local n = st.n
	st[n + 1], st[n + 2], st[n + 3] = 2, reg, regs[reg]
	st.n = n + 3
	regs[reg] = value
end

local function push_branch(st, pc: number, pos: number)
	local n = st.n
	st[n + 1], st[n + 2], st[n + 3] = 1, pc, pos
	st.n = n + 3
end

-- Runs the program from `pc` at `pos` until `Match`; `st` is scratch space restored to its entry height on return.
local function run(program, pc: number, pos: number, text, regs, st): boolean
	local base = st.n
	local text_len = #text
	while true do
		local inst = program[pc]
		local op = inst.op
		local ok
		if op == "Char" then
			local c = text[pos + 1]
			ok = c ~= nil and ranges_contain(inst.ranges, c)
			pos += 1
			pc += 1
		elseif op == "Assert" then
			pc += 1
			local a = inst.anchor
			if a == "Start" then
				ok = pos == 0
			elseif a == "End" then
				ok = pos == text_len
			elseif a == "WordBoundary" then
				ok = is_boundary(text, pos)
			else
				ok = not is_boundary(text, pos)
			end
		elseif op == "Split" then
			push_branch(st, inst.second, pos)
			pc = inst.first
			ok = true
		elseif op == "Jmp" then
			pc = inst.target
			ok = true
		elseif op == "Look" then
			local found = run(program, pc + 1, pos, text, regs, st)
			pc = inst.next
			ok = found ~= inst.negated
		elseif op == "RepeatInit" then
			set_reg(regs, st, inst.counter, 0)
			pc += 1
			ok = true
		elseif op == "RepeatCheck" then
			local n = regs[inst.counter]
			if n < inst.min then
				pc += 1
			elseif inst.max ~= nil and n >= inst.max then
				pc = inst.exit
			elseif inst.lazy then
				push_branch(st, pc + 1, pos)
				pc = inst.exit
			else
				push_branch(st, inst.exit, pos)
				pc += 1
			end
			ok = true
		elseif op == "IterStart" then
			set_reg(regs, st, inst.mark, pos)
			pc += 1
			ok = true
		elseif op == "IterEnd" then
			local n = regs[inst.counter]
			if n >= inst.min and pos == regs[inst.mark] then
				ok = false
			else
				set_reg(regs, st, inst.counter, n + 1)
				pc = inst.check
				ok = true
			end
		else -- Match
			-- Lookahead bodies are atomic: discard their remaining alternatives but keep register state.
			st.n = base
			return true
		end
		if not ok then
			while true do
				local n = st.n
				if n == base then
					return false
				end
				local kind, a, b = st[n - 2], st[n - 1], st[n]
				st.n = n - 3
				if kind == 1 then
					pc, pos = a, b
					break
				end
				regs[a] = b
			end
		end
	end
end

-- ---------------------------------------------------------------------------------------------------------------
-- Public API
-- ---------------------------------------------------------------------------------------------------------------

local Regex = {}
Regex.__index = Regex

-- Parses `pattern` and applies the static safety check. Returns `Regex` or `nil, message, code`.
function M.new(pattern: string)
	local tree, message, code = analyze(pattern)
	if tree == nil then
		return nil, message, code
	end
	local program, registers = compile(tree)
	return setmetatable({ program = program, registers = registers }, Regex), nil
end

-- Returns whether the pattern matches anywhere in `value`; values over MAX_VALUE_CODE_POINTS never match.
function Regex:is_match(value: string): boolean
	local text = to_cps(value)
	if #text > M.MAX_VALUE_CODE_POINTS then
		return false
	end
	local regs = table.create(self.registers, 0)
	for i = 0, self.registers - 1 do
		regs[i] = 0
	end
	local st = { n = 0 }
	for start = 0, #text do
		if run(self.program, 0, start, text, regs, st) then
			return true
		end
	end
	return false
end

-- Parses and safety-checks `pattern`, then tests `value` with search semantics. Pattern errors take precedence.
function M.regex_test(pattern: string, value: string): (boolean?, string?, string?)
	local re, message, code = M.new(pattern)
	if re == nil then
		return nil, message, code
	end
	return re:is_match(value), nil, nil
end

-- Internals exposed for tests only.
M._internal = {
	parse_regex_subset = parse_regex_subset,
	nullable = nullable,
	first = first,
	chars = chars,
	has_unbounded = has_unbounded,
	unwrap = unwrap,
	check_regex_safety = check_regex_safety,
	normalize_ranges = normalize_ranges,
	complement_ranges = complement_ranges,
	ranges_overlap = ranges_overlap,
}

return M
