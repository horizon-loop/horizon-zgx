--!nonstrict
-- Tokens, the lexer and the statement splitter (lang-core `parser/tokens.ts`,
-- `lexer.ts`, `statements.ts`; horizon-gpui lang/lexer.rs).
--
-- A token is `{ t = <kind>, v = <value>?, start = <offset>? }`. Offsets are
-- byte offsets into the source, from 1. Every character the grammar reads is
-- ASCII, so scanning bytes finds the tokens lang-core finds scanning UTF-16.
--
-- Kinds: Newline LParen RParen LBrack RBrack LBrace RBrace Comma Colon Equals
-- True False Null Eof Str Num Ident (lowercase: a reference) Type (PascalCase:
-- a component or reference) StateVar (`$name`, with the `$`) Dot Plus Minus
-- Star Slash Percent EqEq NotEq Greater Less GreaterEq LessEq And Or Not
-- Question BuiltinCall (`@name`, without the `@`).

local L = {}

local byte, sub, find, char = string.byte, string.sub, string.find, string.char

local function fixed(t: string): any
	return table.freeze({ t = t })
end

local SINGLE = {
	[40] = fixed("LParen"), -- (
	[41] = fixed("RParen"), -- )
	[91] = fixed("LBrack"), -- [
	[93] = fixed("RBrack"), -- ]
	[123] = fixed("LBrace"), -- {
	[125] = fixed("RBrace"), -- }
	[44] = fixed("Comma"), -- ,
	[58] = fixed("Colon"), -- :
	[46] = fixed("Dot"), -- .
	[63] = fixed("Question"), -- ?
	[43] = fixed("Plus"), -- +
	[42] = fixed("Star"), -- *
	[37] = fixed("Percent"), -- %
}
local TOK = {
	EqEq = fixed("EqEq"),
	Equals = fixed("Equals"),
	NotEq = fixed("NotEq"),
	Not = fixed("Not"),
	GreaterEq = fixed("GreaterEq"),
	Greater = fixed("Greater"),
	LessEq = fixed("LessEq"),
	Less = fixed("Less"),
	And = fixed("And"),
	Or = fixed("Or"),
	Slash = fixed("Slash"),
	Minus = fixed("Minus"),
	True = fixed("True"),
	False = fixed("False"),
	Null = fixed("Null"),
}
L.TOK = TOK

-- Kinds after which `-` is an operator, not a sign.
local VALUE_END = {
	Num = true,
	Str = true,
	Ident = true,
	Type = true,
	RParen = true,
	RBrack = true,
	True = true,
	False = true,
	Null = true,
	StateVar = true,
	BuiltinCall = true,
}

local function is_alpha(b: number?): boolean
	return b ~= nil and ((b >= 65 and b <= 90) or (b >= 97 and b <= 122))
end

local function is_digit(b: number?): boolean
	return b ~= nil and b >= 48 and b <= 57
end

local function is_ident_start(b: number?): boolean
	return is_alpha(b) or b == 95
end

local function is_ident(b: number?): boolean
	return is_alpha(b) or is_digit(b) or b == 95
end
L.is_ident = is_ident
L.is_ident_start = is_ident_start
L.is_digit = is_digit
L.is_alpha = is_alpha

local SIMPLE_ESCAPES = {
	[34] = '"',
	[92] = "\\",
	[47] = "/",
	[98] = "\b",
	[102] = "\f",
	[110] = "\n",
	[114] = "\r",
	[116] = "\t",
}

-- `JSON.parse` of a `"..."` literal's inside; nil where JSON rejects it (a
-- bad escape, a raw control character). A lone surrogate escape reads as U+FFFD.
local function json_unquote(inner: string): string?
	if find(inner, '[%c"\\]') == nil then
		return inner
	end
	local out = {}
	local pending = nil
	local function flush()
		if pending then
			table.insert(out, "\u{fffd}")
			pending = nil
		end
	end
	local i, n = 1, #inner
	while i <= n do
		local c = byte(inner, i)
		if c == 34 or c < 32 then
			return nil
		end
		if c == 92 then
			local e = byte(inner, i + 1)
			if e == nil then
				return nil
			end
			local simple = SIMPLE_ESCAPES[e]
			if simple then
				flush()
				table.insert(out, simple)
				i += 2
			elseif e == 117 then -- u
				local hex = sub(inner, i + 2, i + 5)
				if #hex ~= 4 or not string.match(hex, "^%x%x%x%x$") then
					return nil
				end
				local unit = tonumber(hex, 16) :: number
				if unit >= 0xD800 and unit <= 0xDBFF then
					flush()
					pending = unit
				elseif unit >= 0xDC00 and unit <= 0xDFFF then
					if pending then
						local cp = 0x10000 + (pending - 0xD800) * 0x400 + (unit - 0xDC00)
						table.insert(out, utf8.char(cp))
						pending = nil
					else
						table.insert(out, "\u{fffd}")
					end
				else
					flush()
					table.insert(out, utf8.char(unit))
				end
				i += 6
			else
				return nil
			end
		else
			flush()
			local j = find(inner, '[%c"\\]', i) or (n + 1)
			table.insert(out, sub(inner, i, j - 1))
			i = j
		end
	end
	flush()
	return table.concat(out)
end
L.json_unquote = json_unquote

-- The length of the UTF-8 character starting with byte `b`.
local function char_len(b: number): number
	if b >= 0xF0 then
		return 4
	elseif b >= 0xE0 then
		return 3
	elseif b >= 0xC0 then
		return 2
	end
	return 1
end

local SINGLE_ESCAPES = { [39] = "'", [92] = "\\", [110] = "\n", [116] = "\t" }

-- The source as a flat token list, ending with `Eof` (lang-core `tokenize`).
function L.tokenize(src: string): { any }
	local tokens = {}
	local count = 0
	local n = #src
	local i = 1
	local function push(tok)
		count += 1
		tokens[count] = tok
	end
	while i <= n do
		local c = byte(src, i)
		while c == 32 or c == 9 or c == 13 do
			i += 1
			c = byte(src, i)
		end
		if c == nil then
			break
		end
		local nxt = byte(src, i + 1)
		local single = SINGLE[c]
		if c == 10 then
			push({ t = "Newline", start = i })
			i += 1
		elseif single then
			push(single)
			i += 1
		elseif c == 61 then -- =
			if nxt == 61 then
				push(TOK.EqEq)
				i += 2
			else
				push(TOK.Equals)
				i += 1
			end
		elseif c == 33 then -- !
			if nxt == 61 then
				push(TOK.NotEq)
				i += 2
			else
				push(TOK.Not)
				i += 1
			end
		elseif c == 62 then -- >
			if nxt == 61 then
				push(TOK.GreaterEq)
				i += 2
			else
				push(TOK.Greater)
				i += 1
			end
		elseif c == 60 then -- <
			if nxt == 61 then
				push(TOK.LessEq)
				i += 2
			else
				push(TOK.Less)
				i += 1
			end
		elseif c == 38 then -- & (a single one reads as the operator too)
			push(TOK.And)
			i += if nxt == 38 then 2 else 1
		elseif c == 124 then -- |
			push(TOK.Or)
			i += if nxt == 124 then 2 else 1
		elseif c == 35 or (c == 47 and nxt == 47) then -- a `#` or `//` line comment
			local nl = find(src, "\n", i, true)
			i = nl or (n + 1)
		elseif c == 47 then -- /
			push(TOK.Slash)
			i += 1
		elseif c == 34 then -- "
			local start = i
			i += 1
			local closed = false
			while i <= n do
				local b = byte(src, i)
				if b == 92 then
					i += 2
				elseif b == 34 then
					i += 1
					closed = true
					break
				else
					local j = find(src, '["\\]', i)
					i = j or (n + 1)
				end
			end
			local stop = math.min(i, n + 1)
			local raw = sub(src, start, stop - 1)
			local inner = if closed then sub(raw, 2, -2) else sub(raw, 2)
			local text = json_unquote(inner)
			if text == nil then
				-- lang-core: JSON.parse failed (a bad escape mid-stream): the raw text without its quotes.
				text = sub(raw, 2)
				if sub(text, -1) == '"' then
					text = sub(text, 1, -2)
				end
			end
			push({ t = "Str", v = text })
		elseif c == 39 then -- '
			i += 1
			local out = {}
			local run = i
			local closed = false
			while i <= n do
				local b = byte(src, i)
				if b == 92 then
					table.insert(out, sub(src, run, i - 1))
					i += 1
					local e = byte(src, i)
					if e ~= nil then
						local esc = SINGLE_ESCAPES[e]
						if esc then
							table.insert(out, esc)
							i += 1
						else
							local len = char_len(e)
							table.insert(out, sub(src, i, i + len - 1))
							i += len
						end
					end
					run = i
				elseif b == 39 then
					table.insert(out, sub(src, run, i - 1))
					i += 1
					closed = true
					break
				else
					i += 1
				end
			end
			if not closed then
				table.insert(out, sub(src, run, math.min(i, n + 1) - 1))
			end
			push({ t = "Str", v = table.concat(out) })
		elseif c == 45 and (VALUE_END[count > 0 and tokens[count].t or ""] or not is_digit(nxt)) then
			push(TOK.Minus)
			i += 1
		elseif is_digit(c) or c == 45 then
			local start = i
			if c == 45 then
				i += 1
			end
			while is_digit(byte(src, i)) do
				i += 1
			end
			if byte(src, i) == 46 and is_digit(byte(src, i + 1)) then
				i += 1
				while is_digit(byte(src, i)) do
					i += 1
				end
			end
			local e = byte(src, i)
			if e == 101 or e == 69 then
				i += 1
				local s = byte(src, i)
				if s == 43 or s == 45 then
					i += 1
				end
				while is_digit(byte(src, i)) do
					i += 1
				end
			end
			push({ t = "Num", v = tonumber(sub(src, start, i - 1)) or 0 / 0 })
		elseif c == 36 and is_ident_start(nxt) then -- $
			local start = i
			i += 1
			while is_ident(byte(src, i)) do
				i += 1
			end
			push({ t = "StateVar", v = sub(src, start, i - 1), start = start })
		elseif is_ident_start(c) then
			local start = i
			while is_ident(byte(src, i)) do
				i += 1
			end
			local word = sub(src, start, i - 1)
			if word == "true" then
				push(TOK.True)
			elseif word == "false" then
				push(TOK.False)
			elseif word == "null" then
				push(TOK.Null)
			elseif c >= 65 and c <= 90 then
				push({ t = "Type", v = word, start = start })
			else
				push({ t = "Ident", v = word, start = start })
			end
		elseif c == 64 and is_ident_start(nxt) then -- @
			i += 1
			local start = i
			while is_ident(byte(src, i)) do
				i += 1
			end
			push({ t = "BuiltinCall", v = sub(src, start, i - 1) })
		else
			-- Any other character (an emoji): skipped whole.
			i += char_len(c)
		end
	end
	push({ t = "Eof", start = n + 1 })
	return tokens
end

local CLOSE = { [40] = ")", [91] = "]", [123] = "}" }
local OPEN_OF = { [41] = 40, [93] = 91, [125] = 123 }

-- The input with unclosed strings and brackets closed, and whether it needed
-- closing (lang-core `autoClose`).
function L.auto_close(input: string): (string, boolean)
	local stack = {}
	local depth = 0
	local quote = nil
	local esc = false
	local i, n = 1, #input
	while i <= n do
		local c = byte(input, i)
		if esc then
			esc = false
		elseif quote then
			if c == 92 then
				esc = true
			elseif c == quote then
				quote = nil
			else
				-- Jump to the next quote or backslash.
				local j = find(input, if quote == 34 then '["\\]' else "['\\]", i)
				if j == nil then
					break
				end
				i = j - 1
			end
		elseif c == 34 or c == 39 then
			quote = c
		elseif c == 40 or c == 91 or c == 123 then
			depth += 1
			stack[depth] = c
		elseif OPEN_OF[c] then
			if depth > 0 and stack[depth] == OPEN_OF[c] then
				stack[depth] = nil
				depth -= 1
			end
		end
		i += 1
	end
	if quote == nil and depth == 0 then
		return input, false
	end
	local out = { input }
	if quote then
		if esc then
			table.insert(out, "\\")
		end
		table.insert(out, char(quote))
	end
	for d = depth, 1, -1 do
		table.insert(out, CLOSE[stack[d]])
	end
	return table.concat(out), true
end

local OPENERS = { LParen = true, LBrack = true, LBrace = true }
local CLOSERS = { RParen = true, RBrack = true, RBrace = true }

-- The token list cut into statements at depth-0 newlines; lines without
-- `name =` are skipped (lang-core `split`). A statement is
-- `{ id, state, tokens, start, stop }`: `state` when the name is a
-- `$variable`; `start` the name's offset and `stop` that of the newline (or
-- end) that ends the statement.
function L.split(tokens: { any }): { any }
	local stmts = {}
	local pos = 1
	local len = #tokens
	local function skip_line()
		while pos <= len do
			local t = tokens[pos].t
			if t == "Newline" or t == "Eof" then
				break
			end
			pos += 1
		end
	end
	while pos <= len do
		while pos <= len and tokens[pos].t == "Newline" do
			pos += 1
		end
		if pos > len or tokens[pos].t == "Eof" then
			break
		end
		local head = tokens[pos]
		local ht = head.t
		if ht ~= "Ident" and ht ~= "Type" and ht ~= "StateVar" then
			skip_line()
			continue
		end
		pos += 1
		if pos > len or tokens[pos].t ~= "Equals" then
			skip_line()
			continue
		end
		pos += 1
		local expr = {}
		local depth = 0
		local ternary = 0
		while pos <= len and tokens[pos].t ~= "Eof" do
			local tok = tokens[pos]
			local t = tok.t
			if t == "Newline" then
				if depth <= 0 and ternary <= 0 then
					local peek = pos + 1
					while peek <= len and tokens[peek].t == "Newline" do
						peek += 1
					end
					local nt = tokens[peek] and tokens[peek].t
					if nt == "Question" or (nt == "Colon" and ternary > 0) then
						pos += 1
						continue
					end
					break
				end
				pos += 1
				continue
			end
			if OPENERS[t] then
				depth += 1
			elseif CLOSERS[t] then
				if depth > 0 then
					depth -= 1
				end
			elseif t == "Question" and depth == 0 then
				ternary += 1
			elseif t == "Colon" and depth == 0 and ternary > 0 then
				ternary -= 1
			end
			table.insert(expr, tok)
			pos += 1
		end
		if #expr > 0 then
			table.insert(stmts, {
				id = head.v,
				state = ht == "StateVar",
				tokens = expr,
				start = head.start,
				stop = tokens[pos] and tokens[pos].start,
			})
		end
	end
	return stmts
end

return table.freeze(L)
