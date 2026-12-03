-- HzCodeBlock: a fenced code surface (web: horizon-ui `CodeBlock`,
-- components/ai/CodeBlock.tsx; desktop `HzCodeBlock`, native `HzCodeBlock`
-- with `HzDiffLine` / `HzDiffHunk`). A panel header (icon, title, the
-- language in caps, an optional tag, Copy) over a mono body on the inset
-- well, card radius.
--
--   HzCodeBlock { title = "RateTable.kt", code = source, language = "kotlin" }
--   HzCodeBlock { title = "RateTable.kt", badge = "+2 −1", lines = {
--       { hunk = "@@ -4,6 +4,7 @@" },
--       { text = "val cache = HashMap()", kind = "remove", number = 4 },
--       { text = "val cache = LruCache(64)", kind = "add", number = 4 },
--   } }
--
-- `code` is coloured with the `horizon.color.syn_*` tokens by `language`
-- (syntax.luau, the web's tokenizer; `diff` tints added and removed lines).
-- `lines` are the native's diff lines: a sign column (" ", "+", "−") in
-- fg_muted / success_fg / danger_fg on clear / success_tint / danger_tint,
-- an optional line number, and hunk headers on `hover` with a line above;
-- their text is coloured too when `language` is given. Copy writes the code
-- to the clipboard, calls `on_copy` with it, and reads "Copied" for
-- `horizon.code.copied` ms. Without a `title` the header shows the language
-- alone (web: no `filename`), as HzMarkdown's fences and HzToolRun's results
-- do; `max_height` caps the body, which then scrolls (web `maxHeight`).
-- `on_insert` adds an Insert button after Copy, `on_apply` an Apply one
-- (variant ai); `applied` (a value, a state or a function) swaps Apply for
-- an "Applied" success badge before Copy (web `onInsert`, `onApply`,
-- `applied`).

local HzBadge = require("@self/badge")
local HzButton = require("@self/button")
local HzTag = require("@self/tag")
local icons = require("@self/icons")
local syntax = require("@self/syntax")
local control = require("@self/control")

export type DiffLine = { text: string, kind: ("context" | "add" | "remove")?, number: number? }
export type Hunk = { hunk: string }
export type Props = {
	title: string?,
	icon: string?,
	badge: string?,
	lines: { DiffLine | Hunk }?,
	code: string?,
	language: string?,
	show_line_numbers: boolean?,
	-- Called with the code after Copy wrote it (web `onCopy`).
	on_copy: ((code: string) -> ())?,
	-- The body's greatest height in points; past it, it scrolls.
	max_height: number?,
	-- The body's accessible name (web `label`).
	label: string?,
	-- Insert and Apply buttons after Copy (web `onInsert`, `onApply`).
	on_insert: (() -> ())?,
	on_apply: (() -> ())?,
	-- Applied: a success badge in Apply's place (a value, a state or a function).
	applied: any?,
}

local SIGN = { context = " ", add = "+", remove = "\u{2212}" }
local SIGN_COLOR = {
	context = "$horizon.color.fg_muted",
	add = "$horizon.color.success_fg",
	remove = "$horizon.color.danger_fg",
}
local TINT = { add = "$horizon.color.success_tint", remove = "$horizon.color.danger_tint" }

-- A line's tokens as coloured runs (literal: code is never a template).
local function runs(tokens: { syntax.Token }): { any }
	local out: { any } = { literal = true }
	if #tokens == 0 then
		table.insert(out, ui.span { " ", literal = true })
	end
	for _, t in tokens do
		table.insert(out, ui.span { t.text, literal = true, color = syntax.COLOR[t.kind or "plain"] })
	end
	return out
end

local function code_text(tokens: { syntax.Token }): Node
	local props = runs(tokens)
	props.font = "$horizon.font.mono"
	props.text_size = "$horizon.text.sm.size"
	props.line_height = "$horizon.code.line"
	props.color = "$horizon.color.fg"
	return control.rich(props)
end

-- The line-number gutter (web `w-9 pr-3 text-right text-hz-xs`).
local function gutter(n: number?): Node
	return ui.row {
		w = "$horizon.code.gutter",
		h = "$horizon.code.line",
		pr = "$horizon.space.12",
		shrink = 0,
		justify = "end",
		items = "center",
		control.text {
			if n then tostring(n) else "",
			literal = true,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.xs.size",
			color = "$horizon.color.fg_subtle",
			tabular = true,
		},
	}
end

-- One row of `code`: its gutter, then its tokens 12 in from the sides.
local function code_row(line: syntax.Line, number: number?): Node
	return ui.row {
		h = "$horizon.code.line",
		items = "start",
		if number then gutter(number) else nil,
		ui.row {
			pl = if number then nil else "$horizon.space.12",
			pr = "$horizon.space.12",
			code_text(line.tokens),
		},
	}
end

-- A native diff line: number, sign column, text.
local function diff_row(line: DiffLine, language: string?, numbers: boolean): Node
	local kind = line.kind or "context"
	local tokens = if language
		then (syntax.highlight(line.text, language)[1] or { tokens = {} }).tokens
		else { { text = line.text } }
	return ui.row {
		h = "$horizon.code.line",
		items = "start",
		if numbers then gutter(line.number) else nil,
		ui.row {
			pl = if numbers then nil else "$horizon.space.12",
			pr = "$horizon.space.12",
			ui.row {
				w = "$horizon.code.sign",
				shrink = 0,
				control.text {
					SIGN[kind],
					literal = true,
					font = "$horizon.font.mono",
					text_size = "$horizon.text.sm.size",
					line_height = "$horizon.code.line",
					color = SIGN_COLOR[kind],
				},
			},
			code_text(tokens),
		},
	}
end

-- A hunk header's text: muted mono, 6 in above and below (its `hover` fill
-- and the line above are its backdrop's, `hunk_tint`).
local function hunk_row(text: string, height: number): Node
	return ui.row {
		h = height,
		py = "$horizon.space.6",
		px = "$horizon.space.12",
		control.text {
			text,
			literal = true,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.code.line",
			color = "$horizon.color.fg_muted",
		},
	}
end

-- A line's backdrop: its diff tint (or nothing) the body's width.
local function tint(fill: string?): Node
	return ui.div { h = "$horizon.code.line", bg = fill }
end

-- A hunk header's backdrop: `hover` with the web's `hz-hairline-t` (an
-- inset shadow, so no taller) as a 1-point `line` along its top.
local function hunk_tint(height: number): Node
	return ui.column {
		h = height,
		bg = "$horizon.color.hover",
		ui.div { h = 1, bg = "$horizon.color.line" },
	}
end

-- The text Copy writes: `code`, else the lines' text one a row.
local function source(props: Props): string
	if props.code then
		return props.code
	end
	local out = {}
	for _, line in props.lines or {} do
		local l = line :: any
		table.insert(out, if l.hunk then l.hunk else l.text)
	end
	return table.concat(out, "\n")
end

return ui.component(function(props: Props): Node
	local copied = ui.use_state(false)
	-- "Copied" holds a while, then reads "Copy" again: the effect owns the
	-- timer, so a second copy restarts it and unmounting stops it.
	ui.effect(function()
		if copied:get() then
			ui.on_cleanup(ui.after(ui.theme.get("horizon.code.copied") :: number, function()
				copied:set(false)
			end))
		end
	end)

	local function copy()
		local text = source(props)
		if ui.clipboard.write(text) then
			copied:set(false) -- (a second copy holds "Copied" anew)
			copied:set(true)
			if props.on_copy then
				props.on_copy(text)
			end
		end
	end

	local language = props.language or (if props.lines then nil elseif props.code then "plain" else nil)
	-- Two layers a row each, the same heights: the backdrop (diff tints,
	-- hunk fills) spans the body's width and stays, the text over it scrolls
	-- sideways. So a tint runs the whole row however long its line, as the
	-- web's `min-w-max` rows do: zgx's scroll content is only as wide as
	-- its longest line, not the viewport (docs/Gaps.md).
	local rows: { Node } = {}
	local tints: { Node } = {}
	local pad = control.points("$horizon.space.6")
	local hunk_h = control.points("$horizon.code.line") + pad + pad
	if props.lines then
		local numbers = props.show_line_numbers == true
		for _, line in props.lines do
			local l = line :: any
			if l.hunk then
				table.insert(rows, hunk_row(l.hunk, hunk_h))
				table.insert(tints, hunk_tint(hunk_h))
			else
				table.insert(rows, diff_row(l, props.language, numbers))
				table.insert(tints, tint(TINT[l.kind or "context"]))
			end
		end
	else
		for i, line in syntax.highlight(props.code or "", language or "plain") do
			table.insert(rows, code_row(line, if props.show_line_numbers then i else nil))
			table.insert(tints, tint(if language == "diff" and line.diff then TINT[line.diff] else nil))
		end
	end

	local body = ui.overlay {
		py = "$horizon.space.10",
		label = props.label or (if props.title then `{props.title} source` else "Code"),
		ui.column { table.unpack(tints) },
		ui.scroll_x { ui.column { table.unpack(rows) } },
	}

	local function applied(): boolean
		return control.value(props.applied) == true
	end

	return ui.column {
		role = "group",
		label = props.title or `{language or "plain"} code`,
		bg = "$horizon.color.inset",
		rounded = "$horizon.radius.card",
		overflow = "hidden",
		color = "$horizon.color.fg",
		-- The header (web `h-8 bg-hz-panel pl-3 pr-1.5 gap-2`).
		ui.row {
			h = "$horizon.code.header",
			shrink = 0,
			bg = "$horizon.color.panel",
			pl = "$horizon.space.12",
			pr = "$horizon.space.6",
			gap = "$horizon.space.8",
			items = "center",
			if props.title then icons.svg((props.icon or "file") :: any, { tint = "$horizon.color.fg_subtle" }) else nil,
			if props.title
				then control.text {
					props.title,
					literal = true,
					truncate = true,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.sm.size",
					line_height = "$horizon.text.sm.line",
					weight = "$horizon.weight.medium",
					color = "$horizon.color.fg",
				}
				else nil,
			if language
				then control.text {
					string.upper(if language == "plain" then "text" else language),
					literal = true,
					shrink = 0,
					font = "$horizon.font.mono",
					text_size = "$horizon.text.xs.size",
					line_height = "$horizon.text.xs.line",
					letter_spacing = "$horizon.text.xs.caps",
					weight = "$horizon.weight.caps",
					color = if props.title then "$horizon.color.fg_subtle" else "$horizon.color.fg_muted",
				}
				else nil,
			ui.div { grow = 1 },
			if props.badge then HzTag { text = props.badge } else nil,
			ui.show(applied, function(): Node
				return HzBadge { text = "Applied", tone = "success", size = "sm", icon = "check" }
			end),
			ui.show(
				copied,
				HzButton {
					title = "Copied",
					label = "Copy code",
					variant = "ghost",
					size = "sm",
					icon = icons.svg("check", { tint = "$horizon.color.success_fg" }),
					action = copy,
				},
				HzButton {
					title = "Copy",
					label = "Copy code",
					variant = "ghost",
					size = "sm",
					icon = "copy",
					action = copy,
				}
			),
			if props.on_insert
				then HzButton { title = "Insert", variant = "ghost", size = "sm", action = props.on_insert }
				else nil,
			if props.on_apply
				then ui.show(function(): boolean
					return not applied()
				end, function(): Node
					return HzButton { title = "Apply", variant = "ai", size = "sm", action = props.on_apply }
				end)
				else nil,
		},
		-- The body (web `py-2.5 font-hz-mono text-hz-sm leading-5`, rows
		-- `min-w-max`): long lines scroll sideways, and down past `max_height`.
		if props.max_height then ui.scroll { max_h = props.max_height, body } else body,
	}
end)
