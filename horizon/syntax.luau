-- The code tokenizer HzCodeBlock colours with: a port of horizon-ui's
-- `lib/highlight.ts` (one scanner per language family classifying comments,
-- strings, numbers, annotations and words; not a parser). Every character
-- lands in exactly one token, so the text round-trips. Each kind is drawn in
-- its `horizon.color.syn_*` colour (`COLOR`).
--
--   syntax.highlight(code, "kotlin") -> { { tokens = { { text, kind? } }, diff = "add" | "remove" | nil } }

export type Kind =
	"keyword"
	| "string"
	| "number"
	| "comment"
	| "doc"
	| "function"
	| "type"
	| "constant"
	| "field"
	| "annotation"
	| "operator"
	| "tag"
export type Token = { text: string, kind: Kind? }
export type Line = { tokens: { Token }, diff: ("add" | "remove")? }
export type Language =
	"kotlin"
	| "typescript"
	| "tsx"
	| "javascript"
	| "python"
	| "go"
	| "rust"
	| "json"
	| "bash"
	| "diff"
	| "plain"

local M = {}

-- Each kind's colour (web SYNTAX_CLASS); plain text is `horizon.color.fg`.
M.COLOR = {
	plain = "$horizon.color.fg",
	keyword = "$horizon.color.syn_keyword",
	string = "$horizon.color.syn_string",
	number = "$horizon.color.syn_number",
	comment = "$horizon.color.syn_comment",
	doc = "$horizon.color.syn_doc",
	["function"] = "$horizon.color.syn_function",
	type = "$horizon.color.syn_type",
	constant = "$horizon.color.syn_constant",
	field = "$horizon.color.syn_field",
	annotation = "$horizon.color.syn_annotation",
	operator = "$horizon.color.syn_operator",
	tag = "$horizon.color.syn_tag",
} :: { [string]: string }

local function words(s: string): { [string]: boolean }
	local set = {}
	for w in string.gmatch(s, "%S+") do
		set[w] = true
	end
	return set
end

-- A scanner: the end (inclusive) of what it matches at `i`, or nil.
type Scan = (s: string, i: number) -> number?

local function byte(s: string, i: number): string
	return string.sub(s, i, i)
end

local function starts(s: string, i: number, lit: string): boolean
	return string.sub(s, i, i + #lit - 1) == lit
end

-- `//…` to the line's end.
local function line_comment(lead: string): Scan
	return function(s, i)
		if not starts(s, i, lead) then
			return nil
		end
		local nl = string.find(s, "\n", i, true)
		return if nl then nl - 1 else #s
	end
end

-- `/*…*/` (or `/**…*/`), running to the end when unclosed.
local function block_comment(open: string): Scan
	return function(s, i)
		if not starts(s, i, open) then
			return nil
		end
		local _, close = string.find(s, "*/", i + #open, true)
		return close or #s
	end
end

-- A quoted string: `q`, escapes (`\` and any character but a line break),
-- anything but `q`, `\` (and a line break unless `lines`), then `q`.
-- `closed = false` is its unclosed form, which takes as far as it got.
local function quoted(q: string, lines: boolean, closed: boolean, min: number?): Scan
	return function(s, i)
		if byte(s, i) ~= q then
			return nil
		end
		local j, n = i + 1, 0
		while j <= #s do
			local c = byte(s, j)
			if c == "\\" then
				local nxt = byte(s, j + 1)
				if nxt == "" or nxt == "\n" then
					break
				end
				j += 2 -- hz-literal: past the escape and its character
			elseif c == q or (c == "\n" and not lines) then
				break
			else
				j += 1
			end
			n += 1
		end
		if not closed then
			return j - 1
		end
		if byte(s, j) == q and n >= (min or 0) then
			return j
		end
		return nil
	end
end

-- `"""…"""`, running to the end when unclosed.
local function triple(q: string): Scan
	return function(s, i)
		if not starts(s, i, q) then
			return nil
		end
		local _, close = string.find(s, q, i + #q, true)
		return close or #s
	end
end

local function any(...: Scan): Scan
	local list = { ... }
	return function(s, i)
		for _, scan in list do
			local e = scan(s, i)
			if e then
				return e
			end
		end
		return nil
	end
end

local function word_char(c: string): boolean
	return string.find(c, "^[%w_]") ~= nil
end

-- `@Name.path` (Kotlin, TypeScript, Python).
local function at_annotation(s: string, i: number): number?
	if byte(s, i) ~= "@" or not string.find(byte(s, i + 1), "^[%a_]") then
		return nil
	end
	local _, e = string.find(s, "^[%w_.]*", i + 2) -- hz-literal: past `@` and its first letter
	return e
end

-- `#[…]`, `#![…]` (Rust).
local function rust_attribute(s: string, i: number): number?
	local _, e = string.find(s, "^#!?%[[^%]\n]*%]", i)
	return e
end

-- `<Tag`, `</Tag` (TSX).
local function jsx_tag(s: string, i: number): number?
	local _, e = string.find(s, "^</?%a[%w_.]*", i)
	return e
end

-- `${…}`, `$name`, `$#` (Bash).
local function shell_variable(s: string, i: number): number?
	if byte(s, i) ~= "$" then
		return nil
	end
	local _, e = string.find(s, "^%${[^}\n]*}", i)
	if e then
		return e
	end
	_, e = string.find(s, "^%$[%w_]+", i)
	if e then
		return e
	end
	_, e = string.find(s, "^%$[#?$!@*%-]", i)
	return e
end

-- A `#` comment that starts a word (Bash: `$#`, `${#x}` and `a#b` aren't).
local function shell_comment(s: string, i: number): number?
	if byte(s, i) ~= "#" then
		return nil
	end
	local before = byte(s, i - 1)
	if i > 1 and not string.find(before, "^[%s;|&(]") then
		return nil
	end
	local nl = string.find(s, "\n", i, true)
	return if nl then nl - 1 else #s
end

-- Numbers (web NUMBER), at a word boundary.
local function number(s: string, i: number): number?
	if not string.find(byte(s, i), "^%d") or (i > 1 and word_char(byte(s, i - 1))) then
		return nil
	end
	local _, e = string.find(s, "^0[xX][%x_]+", i)
	if e then
		return e
	end
	_, e = string.find(s, "^0[bB][01_]+", i)
	if e then
		return e
	end
	_, e = string.find(s, "^%d[%d_]*", i)
	local j = e :: number
	local _, frac = string.find(s, "^%.%d+", j + 1)
	if frac then
		j = frac
	end
	local _, exp = string.find(s, "^[eE][+%-]?%d+", j + 1)
	if exp then
		j = exp
	end
	if string.find(byte(s, j + 1), "^[fFLuUdD]") then
		j += 1
	end
	return j
end

type Grammar = {
	keywords: { [string]: boolean },
	constants: { [string]: boolean },
	doc: Scan?,
	comment: Scan,
	string: Scan,
	open: Scan,
	annotation: Scan?,
	tag: Scan?,
	variable: Scan?,
	json_keys: boolean?,
}

local SLASH_COMMENT = any(line_comment("//"), block_comment("/*"))
local SLASH_DOC = block_comment("/**")
local DQ, SQ, BT = quoted('"', false, true), quoted("'", false, true), quoted("`", true, true)
local DQ_OPEN, SQ_OPEN, BT_OPEN = quoted('"', false, false), quoted("'", false, false), quoted("`", true, false)

local TS_KEYWORDS =
	"import export from default const let var function return if else for while do switch case break continue new class extends implements interface type enum async await try catch finally throw typeof instanceof in of as public private protected readonly static abstract declare namespace void yield"
local JS_CONSTANTS = "true false null undefined this super NaN Infinity"

local GRAMMARS: { [string]: Grammar } = {
	kotlin = {
		doc = SLASH_DOC,
		comment = SLASH_COMMENT,
		keywords = words(
			"package import class interface object fun val var if else when for while do return break continue is in as try catch finally throw private public protected internal override open abstract sealed data enum companion const suspend inline init constructor typealias by where lateinit"
		),
		constants = words("true false null this super it"),
		string = any(triple('"""'), DQ, SQ),
		open = any(DQ_OPEN, SQ_OPEN),
		annotation = at_annotation,
	},
	typescript = {
		doc = SLASH_DOC,
		comment = SLASH_COMMENT,
		keywords = words(TS_KEYWORDS),
		constants = words(JS_CONSTANTS),
		string = any(DQ, SQ, BT),
		open = any(DQ_OPEN, SQ_OPEN, BT_OPEN),
		annotation = at_annotation,
	},
	tsx = {
		doc = SLASH_DOC,
		comment = SLASH_COMMENT,
		keywords = words(TS_KEYWORDS),
		constants = words(JS_CONSTANTS),
		string = any(DQ, SQ, BT),
		open = any(DQ_OPEN, SQ_OPEN, BT_OPEN),
		tag = jsx_tag,
	},
	javascript = {
		doc = SLASH_DOC,
		comment = SLASH_COMMENT,
		keywords = words(
			"import export from default const let var function return if else for while do switch case break continue new class extends async await try catch finally throw typeof instanceof in of static yield void delete"
		),
		constants = words(JS_CONSTANTS),
		string = any(DQ, SQ, BT),
		open = any(DQ_OPEN, SQ_OPEN, BT_OPEN),
	},
	python = {
		keywords = words(
			"def class return if elif else for while in not and or is import from as with try except finally raise pass break continue lambda yield async await global nonlocal del assert"
		),
		constants = words("True False None self cls"),
		comment = line_comment("#"),
		string = any(triple('"""'), triple("'''"), DQ, SQ),
		open = any(DQ_OPEN, SQ_OPEN),
		annotation = at_annotation,
	},
	go = {
		doc = SLASH_DOC,
		comment = SLASH_COMMENT,
		keywords = words(
			"package import func return if else for range switch case default break continue go defer select chan map struct interface type var const fallthrough goto"
		),
		constants = words("true false nil iota"),
		string = any(DQ, BT, quoted("'", false, true, 1)),
		open = any(DQ_OPEN, BT_OPEN, SQ_OPEN),
	},
	rust = {
		doc = any(line_comment("///"), block_comment("/**")),
		comment = SLASH_COMMENT,
		keywords = words(
			"fn let mut const static struct enum impl trait pub use mod crate super match if else for while loop return break continue as in ref move async await unsafe where type dyn"
		),
		constants = words("true false None Some Ok Err self Self"),
		string = DQ,
		open = DQ_OPEN,
		annotation = rust_attribute,
	},
	json = {
		keywords = {},
		constants = words("true false null"),
		comment = line_comment("//"),
		string = DQ,
		open = DQ_OPEN,
		json_keys = true,
	},
	bash = {
		keywords = words(
			"if then else elif fi for while until do done case esac in function return exit export local source echo cd set unset"
		),
		constants = {},
		comment = shell_comment,
		string = any(DQ, SQ),
		open = any(DQ_OPEN, SQ_OPEN),
		variable = shell_variable,
	},
}

local function classify(word: string, g: Grammar, prev: string, next: string): Kind?
	if g.keywords[word] then
		return "keyword"
	end
	if g.constants[word] or string.find(word, "^%u[%u%d_]+$") then
		return "constant"
	end
	if string.find(word, "^%u") then
		return "type"
	end
	if next == "(" then
		return "function"
	end
	if prev == "." then
		return "field"
	end
	return nil
end

local function tokenize(code: string, g: Grammar): { Token }
	local out: { Token } = {}
	local prev = ""
	local i = 1
	while i <= #code do
		local kind: Kind? = nil
		local e: number? = nil
		local space = false
		if g.doc then
			e = g.doc(code, i)
			kind = if e then "doc" else nil
		end
		if not e then
			e = g.comment(code, i)
			kind = if e then "comment" else nil
		end
		if not e then
			e = g.string(code, i)
			if e then
				kind = if g.json_keys and string.find(code, "^%s*:", e + 1) then "field" else "string"
			end
		end
		if not e then
			e = g.open(code, i) -- plain: an unclosed quote
		end
		if not e and g.annotation then
			e = g.annotation(code, i)
			kind = if e then "annotation" else nil
		end
		if not e and g.tag then
			e = g.tag(code, i)
			kind = if e then "tag" else nil
		end
		if not e and g.variable then
			e = g.variable(code, i)
			kind = if e then "constant" else nil
		end
		if not e then
			e = number(code, i)
			kind = if e then "number" else nil
		end
		if not e then
			local _, w = string.find(code, "^[%a_$][%w_$]*", i)
			if w then
				e = w
				kind = classify(string.sub(code, i, w), g, prev, byte(code, w + 1))
			end
		end
		if not e then
			local _, op = string.find(code, "^[+%-*/%%=<>!&|^~?:]+", i)
			if op then
				e = op
				kind = "operator"
			end
		end
		if not e then
			local _, sp = string.find(code, "^%s+", i)
			if sp then
				e = sp
				space = true
			end
		end
		local stop: number = e or i
		local text = string.sub(code, i, stop)
		if not space then
			prev = string.sub(text, -1)
		end
		local last = out[#out]
		-- Runs of plain text (whitespace, punctuation) merge into one token.
		if kind == nil and last and last.kind == nil then
			last.text ..= text
		else
			table.insert(out, { text = text, kind = kind })
		end
		i = stop + 1
	end
	return out
end

-- Splits tokens at line breaks, each piece on its own line.
local function to_lines(tokens: { Token }): { Line }
	local lines: { Line } = { { tokens = {} } }
	for _, t in tokens do
		local first = true
		for piece in string.gmatch(t.text .. "\n", "([^\n]*)\n") do
			if not first then
				table.insert(lines, { tokens = {} })
			end
			first = false
			if piece ~= "" then
				table.insert(lines[#lines].tokens, { text = piece, kind = t.kind })
			end
		end
	end
	return lines
end

local function split(code: string): { string }
	local out = {}
	for line in string.gmatch(code .. "\n", "([^\n]*)\n") do
		table.insert(out, line)
	end
	return out
end

local function diff_lines(code: string): { Line }
	local out: { Line } = {}
	for _, text in split(code) do
		local line: Line = { tokens = {} }
		if text ~= "" then
			line.tokens[1] = { text = text, kind = if starts(text, 1, "@@") then "keyword" else nil }
		end
		if starts(text, 1, "+") and not starts(text, 1, "+++") then
			line.diff = "add"
		elseif starts(text, 1, "-") and not starts(text, 1, "---") then
			line.diff = "remove"
		end
		table.insert(out, line)
	end
	return out
end

-- `code` as lines of classified tokens: joined with line breaks, the
-- tokens' text is `code` again. A language it doesn't know is plain.
function M.highlight(code: string, language: string): { Line }
	if language == "diff" then
		return diff_lines(code)
	end
	local g = GRAMMARS[language]
	if not g then
		local out: { Line } = {}
		for _, text in split(code) do
			table.insert(out, { tokens = if text == "" then {} else { { text = text } } })
		end
		return out
	end
	return to_lines(tokenize(code, g))
end

return M
