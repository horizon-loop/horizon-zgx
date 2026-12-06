-- HzMarkdown: Markdown-lite, no dependencies (web: horizon-ui `Markdown`,
-- components/ai/Markdown.tsx; desktop `HzMarkdown`,
-- Components/AI/HzMarkdown.swift). Paragraphs, bold, italic, code, safe
-- links, bullet and numbered lists, quotes, headings, fenced code (an
-- HzCodeBlock with Copy) and tables, 12 apart in md text. Source text is
-- shown, never interpreted as anything else.
--
--   HzMarkdown { source = "Moved **rate handling** onto `RateTable`." }
--   HzMarkdown { source = reply, streaming = live }   -- a state that grows
--
-- The parser is the web's, ported rule for rule (as the desktop's is), not
-- zgx's CommonMark `ui.markdown`: the same text breaks into the same blocks
-- and spans on every platform. `streaming` hides an unclosed opener on the
-- last line (`**`, `*`, a backtick) and fades the tail of the last block.
--
-- Data changes in place: the blocks are a keyed `ui.each` (by place), so as
-- `source` grows only the blocks whose value changed are built again (the
-- last one, as a reply streams in); every block before it keeps its nodes.

local HzCaret = require("@self/caret")
local HzCodeBlock = require("@self/code_block")
local control = require("@self/control")

export type Align = "left" | "center" | "right"
export type Block = {
	kind: "p" | "h" | "ul" | "ol" | "quote" | "code" | "table",
	text: string?,
	level: number?,
	items: { string }?,
	lang: string?,
	code: string?,
	head: { string }?,
	align: { Align }?,
	rows: { { string } }?,
}
export type Span = {
	kind: "text" | "code" | "strong" | "em" | "link",
	text: string?,
	children: { Span }?,
	url: string?,
}
export type Props = {
	-- The Markdown: a string, a state or a function.
	source: any,
	-- Text is still arriving (a value, a state or a function).
	streaming: any?,
	-- Called with a fenced block's code when its Copy is pressed.
	on_copy_code: ((code: string) -> ())?,
	-- HzStreamedAnswer's caret after the last block's text: true while
	-- waiting for the first token (it blinks), false solid, nil none (a
	-- value, a state or a function).
	caret: any?,
}

local M = {}

-- ---------------------------------------------------------------- parser

local function trim(s: string): string
	return (string.match(s, "^%s*(.-)%s*$")) :: string
end

local function fence(line: string): string?
	return string.match(line, "^%s*```([%w_+#%.%-]*)%s*$")
end

local function fence_close(line: string): boolean
	return string.match(line, "^%s*```%s*$") ~= nil
end

local function heading(line: string): (number?, string?)
	local hashes, text = string.match(line, "^(#+)%s+(.*)$")
	-- hz-literal: Markdown's deepest heading level, a count.
	if hashes and #hashes <= 6 then
		return #hashes, text
	end
	return nil, nil
end

local function ul(line: string): string?
	return string.match(line, "^%s*[%-%*%+]%s+(.*)$")
end

local function ol(line: string): string?
	return string.match(line, "^%s*%d+[%.%)]%s+(.*)$")
end

local function quote(line: string): string?
	return string.match(line, "^%s*>%s?(.*)$")
end

-- One alignment cell of a table's separator (`:?-{3,}:?`) from `i`; the
-- index after it, or nil.
local function sep_cell(s: string, i: number): number?
	i = (string.find(s, "[^ \t]", i) or #s + 1)
	if string.sub(s, i, i) == ":" then
		i += 1
	end
	local dashes = string.match(s, "^%-+", i)
	-- hz-literal: a separator cell's three dashes, a count.
	if not dashes or #dashes < 3 then
		return nil
	end
	i += #dashes
	if string.sub(s, i, i) == ":" then
		i += 1
	end
	return string.find(s, "[^ \t]", i) or #s + 1
end

-- web TABLE_SEP: `|? :?---:? (| :?---:?)* |?`, spaces anywhere between.
local function table_sep(line: string): boolean
	local s = trim(line)
	local i = 1
	if string.sub(s, 1, 1) == "|" then
		i = 2 -- hz-literal: past the leading pipe, a string offset
	end
	local at = sep_cell(s, i)
	if not at then
		return false
	end
	while at <= #s do
		if string.sub(s, at, at) ~= "|" then
			return false
		end
		if at == #s then
			return true
		end
		local nxt = sep_cell(s, at + 1)
		if not nxt then
			-- A trailing pipe and spaces end it.
			return string.find(s, "^%s*$", at + 1) ~= nil
		end
		at = nxt
	end
	return true
end

-- Splits a table row on unescaped pipes outside code spans; `\|` is a
-- literal pipe (web `cells`).
local function cells(line: string): { string }
	local t = trim(line)
	local out: { string } = {}
	local cur = {}
	local in_code = false
	local i = 1
	while i <= #t do
		local ch = string.sub(t, i, i)
		if ch == "\\" and string.sub(t, i + 1, i + 1) == "|" then
			table.insert(cur, "|")
			i += 2 -- hz-literal: past `\|`, a string offset
			continue
		end
		if ch == "`" then
			in_code = not in_code
		end
		if ch == "|" and not in_code then
			table.insert(out, trim(table.concat(cur)))
			cur = {}
		else
			table.insert(cur, ch)
		end
		i += 1
	end
	table.insert(out, trim(table.concat(cur)))
	if string.sub(t, 1, 1) == "|" then
		table.remove(out, 1)
	end
	-- A trailing unescaped pipe closes the row (web `/(^|[^\\])\|$/`).
	-- hz-literal: the row's last two characters, string offsets.
	if #out > 0 and string.sub(t, -1) == "|" and (#t == 1 or string.sub(t, -2, -2) ~= "\\") then
		table.remove(out)
	end
	return out
end

local function table_starts(lines: { string }, n: number): boolean
	local next_line = lines[n + 1]
	return string.find(lines[n], "|", 1, true) ~= nil
		and next_line ~= nil
		and string.find(next_line, "-", 1, true) ~= nil
		and table_sep(next_line)
end

-- The blocks of `source` (web `parseBlocks`). An unterminated fence runs to
-- the end (text still streaming).
function M.blocks(source: string): { Block }
	local text = string.gsub(string.gsub(source, "\r\n", "\n"), "\r", "\n")
	local lines: { string } = string.split(text, "\n")
	local blocks: { Block } = {}
	local function starts_block(n: number): boolean
		local l = lines[n]
		return fence(l) ~= nil
			or heading(l) ~= nil
			or ul(l) ~= nil
			or ol(l) ~= nil
			or quote(l) ~= nil
			or table_starts(lines, n)
	end
	local i = 1
	while i <= #lines do
		local line = lines[i]
		if trim(line) == "" then
			i += 1
			continue
		end
		local lang = fence(line)
		if lang then
			local body = {}
			i += 1
			while i <= #lines and not fence_close(lines[i]) do
				table.insert(body, lines[i])
				i += 1
			end
			i += 1 -- (the closing fence)
			table.insert(blocks, { kind = "code", lang = lang, code = table.concat(body, "\n") })
			continue
		end
		local level, htext = heading(line)
		if level then
			table.insert(blocks, { kind = "h", level = level, text = htext })
			i += 1
			continue
		end
		if table_starts(lines, i) then
			local head = cells(line)
			local align: { Align } = {}
			for _, c in cells(lines[i + 1]) do
				local left, right = string.sub(c, 1, 1) == ":", string.sub(c, -1) == ":"
				table.insert(align, if left and right then "center" elseif right then "right" else "left")
			end
			local rows: { { string } } = {}
			i += 2 -- hz-literal: the table's head and separator lines, a count
			while i <= #lines and trim(lines[i]) ~= "" and string.find(lines[i], "|", 1, true) do
				table.insert(rows, cells(lines[i]))
				i += 1
			end
			table.insert(blocks, { kind = "table", head = head, align = align, rows = rows })
			continue
		end
		if quote(line) then
			local body = {}
			while i <= #lines and quote(lines[i]) do
				table.insert(body, quote(lines[i]) :: string)
				i += 1
			end
			table.insert(blocks, { kind = "quote", text = table.concat(body, " ") })
			continue
		end
		local list = if ul(line) then ul elseif ol(line) then ol else nil
		if list then
			local items = {}
			while i <= #lines and list(lines[i]) do
				table.insert(items, list(lines[i]) :: string)
				i += 1
			end
			table.insert(blocks, { kind = if list == ul then "ul" else "ol", items = items })
			continue
		end
		local para = { trim(line) }
		i += 1
		while i <= #lines and trim(lines[i]) ~= "" and not starts_block(i) do
			table.insert(para, trim(lines[i]))
			i += 1
		end
		table.insert(blocks, { kind = "p", text = table.concat(para, " ") })
	end
	return blocks
end

-- web INLINE's alternatives, each tried at `i` (anchored); the match's end.
local function code_at(s: string, i: number): number?
	local m = string.match(s, "^`[^`\n]+`", i)
	return if m then i + #m - 1 else nil
end

local function strong_em_at(s: string, i: number): number?
	local m = string.match(s, "^%*%*%*[^%*\n]+%*%*%*", i)
	return if m then i + #m - 1 else nil
end

-- `\*\*(?=\S)(?:[^*\n]|\*[^*\n]+\*)+?\*\*`: lazily, units of a character
-- that is no star, or a starred run, until `**`.
local function strong_at(s: string, i: number): number?
	if string.sub(s, i, i + 1) ~= "**" then
		return nil
	end
	local j = i + 2 -- hz-literal: past `**`, a string offset
	local first = string.sub(s, j, j)
	if first == "" or string.find(first, "%s") then
		return nil
	end
	local units = 0
	while j <= #s do
		if units > 0 and string.sub(s, j, j + 1) == "**" then
			return j + 1
		end
		local ch = string.sub(s, j, j)
		if ch == "\n" then
			return nil
		elseif ch ~= "*" then
			j += 1
		else
			local run = string.match(s, "^%*[^%*\n]+%*", j)
			if not run then
				return nil
			end
			j += #run
		end
		units += 1
	end
	return nil
end

local function em_at(s: string, i: number): number?
	local m = string.match(s, "^%*[^%*%s][^%*\n]*%*", i)
	return if m then i + #m - 1 else nil
end

-- `\[[^\[\]\n]+\]\((?:[^()\s]|\([^()\s]*\))+\)`: the label and the URL.
local function link_at(s: string, i: number): (number?, string?, string?)
	local label = string.match(s, "^%[([^%[%]\n]+)%]%(", i)
	if not label then
		return nil, nil, nil
	end
	local start = i + #label + 3 -- hz-literal: past `[`, `]` and `(`, a string offset
	local j = start
	while j <= #s do
		local ch = string.sub(s, j, j)
		if ch == "(" then
			local group = string.match(s, "^%([^%(%)%s]*%)", j)
			if not group then
				break
			end
			j += #group
		elseif ch == ")" or string.find(ch, "%s") then
			break
		else
			j += 1
		end
	end
	if j == start or string.sub(s, j, j) ~= ")" then
		return nil, nil, nil
	end
	return j, label, string.sub(s, start, j - 1)
end

-- The inline spans of `text` (web `inline`): text, code, strong, emphasis
-- and safe links; nothing else is ever read as markup.
function M.spans(text: string): { Span }
	local out: { Span } = {}
	local rest = text
	while rest ~= "" do
		local found, last, kind, label, url = nil, nil, nil, nil, nil
		for i = 1, #rest do
			local c = string.sub(rest, i, i)
			if c == "`" then
				last = code_at(rest, i)
				kind = "code"
			elseif c == "*" then
				last = strong_em_at(rest, i)
				kind = "strong_em"
				if not last then
					last = strong_at(rest, i)
					kind = "strong"
				end
				if not last then
					last = em_at(rest, i)
					kind = "em"
				end
			elseif c == "[" then
				last, label, url = link_at(rest, i)
				kind = "link"
			end
			if last then
				found = i
				break
			end
		end
		if not found then
			table.insert(out, { kind = "text", text = rest })
			break
		end
		local at = found :: number
		local stop = last :: number
		if at > 1 then
			table.insert(out, { kind = "text", text = string.sub(rest, 1, at - 1) })
		end
		local tok = string.sub(rest, at, stop)
		if kind == "code" then
			table.insert(out, { kind = "code", text = string.sub(tok, 2, -2) }) -- hz-literal: inside the backticks
		elseif kind == "strong_em" then
			-- hz-literal: the three stars on either side, a string offset.
			local inner = string.sub(tok, 4, -4)
			table.insert(out, { kind = "strong", children = { { kind = "em", children = M.spans(inner) } } })
		elseif kind == "strong" then
			table.insert(out, { kind = "strong", children = M.spans(string.sub(tok, 3, -3)) })
		elseif kind == "em" then
			table.insert(out, { kind = "em", children = M.spans(string.sub(tok, 2, -2)) })
		elseif M.is_safe_url(url) then
			table.insert(out, { kind = "link", text = label, url = url })
		else
			-- An unsafe scheme: the label survives, the link does not.
			table.insert(out, { kind = "text", text = label })
		end
		rest = string.sub(rest, stop + 1)
	end
	return out
end

-- What a browser sees before it picks a scheme: C0 controls and spaces
-- trimmed, tab/newline/CR removed, backslashes read as slashes.
local function normalize(url: string): string
	local a, b = 1, #url
	-- hz-literal: C0 controls and the space are bytes 0 to 32.
	while a <= b and string.byte(url, a) <= 32 do
		a += 1
	end
	while b >= a and string.byte(url, b) <= 32 do
		b -= 1
	end
	local u = string.gsub(string.sub(url, a, b), "[\t\n\r]", "")
	return (string.gsub(u, "\\", "/"))
end

-- R85: only http(s), mailto and relative URLs become links; any other
-- scheme (javascript:, data:, …) and protocol-relative `//host` stay text.
function M.is_safe_url(url: string?): boolean
	if not url then
		return false
	end
	local u = string.lower(normalize(url))
	if u == "" or string.sub(u, 1, 2) == "//" then -- hz-literal: the first two characters
		return false
	end
	if string.find(u, "^https?:") or string.find(u, "^mailto:") then
		return true
	end
	return not string.find(u, "^[a-z][a-z0-9%+%.%-]*:")
end

-- An http(s) link (opens in the browser).
function M.is_external_url(url: string): boolean
	return string.find(string.lower(normalize(url)), "^https?:") ~= nil
end

local LANGS = {
	kotlin = true,
	typescript = true,
	tsx = true,
	javascript = true,
	python = true,
	go = true,
	rust = true,
	json = true,
	bash = true,
	diff = true,
	plain = true,
}
local ALIASES = {
	kt = "kotlin",
	ts = "typescript",
	js = "javascript",
	py = "python",
	sh = "bash",
	shell = "bash",
	zsh = "bash",
	rs = "rust",
	jsx = "tsx",
}

-- The code-block language of a fence's info string (web `toLanguage`): a
-- known name, an alias, else "plain".
function M.language(info: string): string
	local l = string.lower(info)
	return if LANGS[l] then l else ALIASES[l] or "plain"
end

local function count(s: string, needle: string): number
	local n, at = 0, 1
	while true do
		local i = string.find(s, needle, at, true)
		if not i then
			return n
		end
		n += 1
		at = i + #needle
	end
end

local function cut_last(s: string, needle: string): string
	local k: number? = nil
	local at = 1
	while true do
		local i = string.find(s, needle, at, true)
		if not i then
			break
		end
		k = i
		at = i + 1
	end
	if not k then
		return s
	end
	return string.sub(s, 1, k - 1) .. string.sub(s, k + #needle)
end

-- While text is still arriving, an opener on the last line that has not
-- closed yet (a backtick, `**`, `*`) is hidden instead of shown raw (web
-- `hideDangling`).
function M.hide_dangling(source: string): string
	local fences = 0
	for line in string.gmatch(source .. "\n", "([^\n]*)\n") do
		if string.find(line, "^%s*```") then
			fences += 1
		end
	end
	-- Inside an open code block everything is literal.
	if fences % 2 == 1 then -- hz-literal: an odd count of fences, parity
		return source
	end
	local nl = 0
	for i = #source, 1, -1 do
		if string.byte(source, i) == 10 then -- hz-literal: "\n"'s byte
			nl = i
			break
		end
	end
	local head, line = string.sub(source, 1, nl), string.sub(source, nl + 1)
	if count(line, "`") % 2 == 1 then -- hz-literal: parity
		return head .. cut_last(line, "`")
	end
	local bullet = string.match(line, "^%s*[%-%*%+]%s+") or string.match(line, "^%s*%d+[%.%)]%s+") or ""
	local body = string.sub(line, #bullet + 1)
	if count(body, "**") % 2 == 1 then -- hz-literal: parity
		body = cut_last(body, "**")
	end
	if count((string.gsub(body, "%*%*", "")), "*") % 2 == 1 then -- hz-literal: parity
		body = cut_last(body, "*")
	end
	return head .. bullet .. body
end

-- ---------------------------------------------------------------- views

export type Style = { size: string, line: string, weight: string?, color: string, italic: boolean?, font: string? }

local BODY: Style = { size = "$horizon.text.md.size", line = "$horizon.text.md.line", color = "$horizon.color.fg" }
local MUTED: Style = { size = "$horizon.text.md.size", line = "$horizon.text.md.line", color = "$horizon.color.fg_muted" }
local CELL_HEAD: Style = {
	size = "$horizon.text.base.size",
	line = "$horizon.text.base.line",
	weight = "$horizon.weight.semibold",
	color = "$horizon.color.fg",
}
local CELL: Style = { size = "$horizon.text.base.size", line = "$horizon.text.base.line", color = "$horizon.color.fg_muted" }

-- web HEADING_CLASS: h1 xl, h2 lg, h3-h4 md, h5-h6 base, all semibold.
local HEADING = { "xl", "lg", "md", "md", "base", "base" }
local function heading_style(level: number): Style
	local step = HEADING[level] or "base"
	return {
		size = `$horizon.text.{step}.size`,
		line = `$horizon.text.{step}.line`,
		weight = "$horizon.weight.semibold",
		color = "$horizon.color.fg",
	}
end

-- The streaming caret in the line (web `Caret`: a 2-wide, 16-tall ai_2 bar
-- 2 after the text, its foot 2 under the baseline): an inline icon 18
-- square, centred on the line, the bar 2 in from its left edge.
local CARET =
	[[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 18 18"><rect x="2" y="0" width="2" height="16" fill="currentColor"/></svg>]]

-- The web's `hz-stream-tail` (the last 3.5em of the text fading out) as
-- the last characters stepping down in alpha: `horizon.depth.tail.<n>` is
-- the ink at (n - 0.5) / TAIL (theme.luau; docs/Gaps.md).
-- hz-literal: how many characters the fade spans, a count (3.5em of md
-- text holds about seven).
local TAIL = 7

type Run = { text: string, code: boolean?, bold: boolean?, italic: boolean?, href: string? }

local function runs_of(spans: { Span }, bold: boolean?, italic: boolean?, out: { Run })
	for _, s in spans do
		if s.kind == "text" then
			table.insert(out, { text = s.text :: string, bold = bold, italic = italic })
		elseif s.kind == "code" then
			table.insert(out, { text = s.text :: string, code = true, bold = bold, italic = italic })
		elseif s.kind == "strong" then
			runs_of(s.children :: { Span }, true, italic, out)
		elseif s.kind == "em" then
			runs_of(s.children :: { Span }, bold, true, out)
		else
			table.insert(out, { text = s.text :: string, href = s.url, bold = bold, italic = italic })
		end
	end
end

-- Splits the last characters of the trailing text runs off, one run each,
-- marked with their tail step (1 the faintest, at the very end).
local function fade_tail(runs: { Run }): { any }
	local out: { any } = table.clone(runs)
	local left = TAIL
	local tail: { any } = {}
	while left > 0 and #out > 0 do
		local r = out[#out]
		if r.code then
			break
		end
		table.remove(out)
		local chars = {}
		for _, cp in utf8.codes(r.text) do
			table.insert(chars, utf8.char(cp))
		end
		local take = math.min(left, #chars)
		local keep = table.concat(chars, "", 1, #chars - take)
		for k = #chars, #chars - take + 1, -1 do
			local step = TAIL - left + 1
			local piece = table.clone(r)
			piece.text = chars[k]
			piece.tail = step
			table.insert(tail, 1, piece)
			left -= 1
		end
		if keep ~= "" then
			local rest = table.clone(r)
			rest.text = keep
			table.insert(out, rest)
			break
		end
	end
	for _, piece in tail do
		table.insert(out, piece)
	end
	return out
end

local function chip(name: string): number
	return control.points(name)
end

-- A paragraph of inline Markdown (or, `plain`, of text as it is): one
-- `ui.rich`, wrapping; `tail` fades its last characters, `caret` ends it.
local function paragraph(text: string, style: Style, tail: boolean?, caret: boolean?, plain: boolean?, lines: number?): Node
	local runs: { Run } = {}
	if plain then
		table.insert(runs, { text = text })
	else
		runs_of(M.spans(text), nil, nil, runs)
	end
	local list: { any } = if tail then fade_tail(runs) else runs
	local props: { [any]: any } = {
		wrap = true,
		lines = lines,
		truncate = if lines then true else nil,
		literal = true,
		min_w = 0,
		font = style.font or "$horizon.font.sans",
		text_size = style.size,
		line_height = style.line,
		weight = style.weight or "$horizon.weight.regular",
		color = style.color,
		italic = style.italic,
	}
	local muted = style.color == "$horizon.color.fg_muted"
	-- A span's font, size and weight are values, not tokens (zgx reads a
	-- span's `"$…"` there as a family name): resolved here.
	local semibold = ui.theme.get("horizon.weight.semibold")
	local mono = ui.theme.get("horizon.font.mono")
	local code_size = control.metric("horizon.text.sm.size")
	for _, r in list do
		local span: { [any]: any } = { r.text, literal = true }
		if r.bold then
			span.weight = semibold
		end
		if r.italic then
			span.italic = true
		end
		if r.code then
			-- web: `rounded-hz-chip bg-hz-inset px-1 py-px font-hz-mono text-hz-sm`.
			span.font = mono
			span.text_size = code_size
			span.bg = "$horizon.color.inset"
			span.padding = { chip("$horizon.space.4"), 1 }
			span.radius = chip("$horizon.radius.chip")
		elseif r.href then
			-- web: `text-hz-accent-fg underline-offset-2 hover:underline`.
			span.href = r.href
			span.color = "$horizon.color.accent_fg"
			span.underline_offset = chip("$horizon.space.2")
			span.hover = { underline = true }
		end
		if r.tail then
			span.color = if muted then `$horizon.depth.tail_muted.{r.tail}` else `$horizon.depth.tail.{r.tail}`
		end
		table.insert(props, ui.span(span))
	end
	if caret ~= nil then
		-- hz-literal: the caret's icon box (CARET's 18 viewBox), a literal as the web's bar is.
		table.insert(props, ui.span { "", icon = { code = CARET, size = 18, gap = 0, tint = "$horizon.color.ai_2" } })
	end
	return control.rich(props)
end

-- Text as a paragraph, for the other streaming texts (HzStreamedAnswer's
-- plain answer, HzThoughtTrace's reasoning): `markdown` reads it as inline
-- Markdown, else it shows as it is; `tail` fades its end and `caret` (true
-- blinking, false solid) follows it, as the last block's do.
function M.prose(
	text: string,
	style: Style,
	opts: { markdown: boolean?, tail: boolean?, caret: boolean?, lines: number? }?
): Node
	local o = opts or {}
	if text == "" and o.caret ~= nil then
		return ui.row { HzCaret { idle = o.caret } }
	end
	return paragraph(text, style, o.tail, o.caret, not o.markdown, o.lines)
end

M.BODY = BODY
M.MUTED = MUTED

-- A bullet or numbered list (web `flex flex-col gap-1 pl-5`): the marker in
-- the 20-point indent, a space before the item; the last item carries the
-- tail and the caret.
local function list(b: Block, tail: boolean?, caret: boolean?): Node
	local items = b.items :: { string }
	local rows: { Node } = {}
	for j, item in items do
		local last = j == #items
		table.insert(
			rows,
			ui.row {
				items = "start",
				ui.row {
					w = "$horizon.space.20",
					shrink = 0,
					justify = "end",
					pr = "$horizon.space.4",
					control.text {
						if b.kind == "ul" then "\u{2022}" else `{j}.`,
						literal = true,
						font = "$horizon.font.sans",
						text_size = BODY.size,
						line_height = BODY.line,
						color = if b.kind == "ul" then "$horizon.color.fg_subtle" else "$horizon.color.fg_muted",
					},
				},
				ui.column {
					grow = 1,
					min_w = 0,
					paragraph(item, BODY, last and tail, if last then caret else nil),
				},
			}
		)
	end
	return ui.column { gap = "$horizon.space.4", table.unpack(rows) }
end

-- A table (web: on the inset well, card radius, base text; header cells
-- semibold ink, body cells muted, a hairline over every body row, cells 12 ×
-- 6). Columns share the width as an auto table's do, by their longest text.
local function grid(b: Block): Node
	local head = b.head :: { string }
	local rows = b.rows :: { { string } }
	local align = b.align :: { Align }
	local weights = {}
	for j, h in head do
		local w = utf8.len(h) or #h
		for _, r in rows do
			w = math.max(w, utf8.len(r[j] or "") or 0)
		end
		table.insert(weights, `{math.max(w, 1)}fr`)
	end
	local function cell(text: string, j: number, style: Style, line: boolean): Node
		local a = align[j] or "left"
		return ui.column {
			relative = true,
			min_w = 0,
			px = "$horizon.space.12",
			py = "$horizon.space.6",
			items = if a == "center" then "center" elseif a == "right" then "end" else "start",
			-- web `hz-hairline-t`: an inset line, no taller.
			if line
				then ui.div { absolute = true, top = 0, left = 0, right = 0, h = 1, bg = "$horizon.color.line" }
				else nil,
			paragraph(text, style),
		}
	end
	local children: { Node } = {}
	for j, h in head do
		table.insert(children, cell(h, j, CELL_HEAD, false))
	end
	for _, r in rows do
		for j in head do
			table.insert(children, cell(r[j] or "", j, CELL, true))
		end
	end
	return ui.div {
		grid = true,
		w_full = true,
		cols = table.concat(weights, " "),
		bg = "$horizon.color.inset",
		rounded = "$horizon.radius.card",
		overflow = "hidden",
		table.unpack(children),
	}
end

-- A caret on a line of its own (after a code block or a table, or with no
-- text yet).
local function caret_line(idle: boolean): Node
	return ui.row { HzCaret { idle = idle } }
end

type Item = { key: number, block: Block, tail: boolean, caret: boolean? }

local function render(item: Item, on_copy_code: ((string) -> ())?): Node
	local b = item.block
	if b.kind == "code" then
		local block = HzCodeBlock {
			code = b.code,
			language = M.language(b.lang or ""),
			on_copy = on_copy_code,
		}
		if item.caret == nil then
			return block
		end
		return ui.column { gap = "$horizon.space.12", block, caret_line(item.caret) }
	elseif b.kind == "table" then
		if item.caret == nil then
			return grid(b)
		end
		return ui.column { gap = "$horizon.space.12", grid(b), caret_line(item.caret) }
	elseif b.kind == "ul" or b.kind == "ol" then
		return list(b, item.tail, item.caret)
	elseif b.kind == "quote" then
		-- web `border-l-2 border-hz-line-strong pl-3 text-hz-fg-muted`.
		return ui.row {
			border_sides = { 0, 0, 0, 2 }, -- hz-literal: web `border-l-2`, a border width
			border_color = "$horizon.color.line_strong",
			pl = "$horizon.space.12",
			paragraph(b.text :: string, MUTED, item.tail, item.caret),
		}
	elseif b.kind == "h" then
		return ui.column {
			role = "heading",
			paragraph(b.text :: string, heading_style(b.level :: number), item.tail, item.caret),
		}
	end
	return paragraph(b.text :: string, BODY, item.tail, item.caret)
end

-- The blocks to draw: each with its place (its key), and the last one
-- marked with the tail fade and the caret.
local function items(source: string, streaming: boolean, caret: boolean?): { Item }
	local blocks = M.blocks(if streaming then M.hide_dangling(source) else source)
	local out: { Item } = {}
	for i, b in blocks do
		local last = i == #blocks
		table.insert(out, {
			key = i,
			block = b,
			tail = streaming and last,
			caret = if last then caret else nil,
		})
	end
	return out
end

local function key(item: Item): number
	return item.key
end

local HzMarkdown = ui.component(function(props: Props): Node
	local source, streaming, caret = props.source, props.streaming, props.caret
	local live = type(source) == "function"
		or control.is_state(source)
		or type(streaming) == "function"
		or control.is_state(streaming)
		or type(caret) == "function"
		or control.is_state(caret)
	local list: any = if live
		then ui.computed(function(): { Item }
			return items(control.value(source) or "", control.value(streaming) == true, control.value(caret))
		end)
		else items(source or "", streaming == true, caret)
	local on_copy_code = props.on_copy_code
	local function empty_caret(): boolean?
		local now = if live then list:get() else list
		return if #now == 0 then control.value(caret) else nil
	end
	return ui.column {
		min_w = 0,
		gap = "$horizon.space.12",
		font = "$horizon.font.sans",
		text_size = BODY.size,
		line_height = BODY.line,
		color = BODY.color,
		-- No text yet: the caret alone, blinking (web `<p>{trailing}</p>`).
		ui.show(function(): boolean
			return empty_caret() ~= nil
		end, function(): Node
			return caret_line(empty_caret() == true)
		end),
		ui.each(list, function(item: Item): Node
			return render(item, on_copy_code)
		end, { key = key, w_full = true, gap = "$horizon.space.12" }),
	}
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzMarkdown(props)
	end,
})
