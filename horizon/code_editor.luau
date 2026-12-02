-- HzCodeEditor: a read-only code surface (web: horizon-ui `CodeEditor`,
-- components/shell/CodeEditor.tsx, unwrapped and without the minimap;
-- desktop `HzCodeEditor`, HorizonDesktop Shell/HzCodeEditor.swift with
-- `HzCodeLine` from Shell/HzSyntax.swift). A gutter of breakpoints, line
-- numbers and VCS markers; the caret row, selected and diff lines; indent
-- guides at every full four-space indent; ghost suggestions with a "Tab to
-- accept" chip; the caret. Rows are one line tall; it scrolls both ways.
--
--   HzCodeEditor { code = source, language = "kotlin", caret_line = 11, default_breakpoints = { 8 } }
--   HzCodeEditor { lines = { { tokens = { { text = "val x = 1", kind = nil } }, marker = "added" } } }
--
-- `lines` are the native's `HzCodeLine`s (`tokens` as syntax.luau gives
-- them, `marker`, `diff`, `ghost`), a list or a state of one; `code` is
-- tokenized in `language` by syntax.luau instead. A state's rows are keyed
-- by each line's `id` where it has one, else by position, and only a line
-- that changes builds its row again. `breakpoints` is a state of the line
-- numbers that have one (the native's `Set<Int>` as a list, web `number[]`:
-- zgx state tables take no integer keys), which the gutter reads and
-- writes; without one the editor keeps its own, starting at
-- `default_breakpoints`. Line numbers (and
-- `caret_line`, `selection`, `breakpoints`, `inline_hints`) count from
-- `first_line`.
--
-- Gutter (16 + 34 + 3): the breakpoint toggle (a 9-point danger dot with a
-- 2-point danger/20% ring when set, danger/30% under the pointer), the line
-- number (xs, subtle, tabular, 12 from its right), the VCS marker. The
-- gutter is one Tab stop: Up, Down, Home and End move between lines, Return
-- or Space toggles. The caret is static (the web blinks it; docs/Gaps.md).

local hzDepth = require("@self/depth")
local control = require("@self/control")
local syntax = require("@self/syntax")

export type Marker = "added" | "modified" | "deleted"
export type CodeLine = {
	tokens: { syntax.Token },
	marker: Marker?,
	diff: ("add" | "remove")?,
	ghost: string?,
	-- A zgx extension: the row's key when `lines` is a state.
	id: (string | number)?,
}
export type Props = {
	lines: any?,
	code: any?,
	language: string?,
	first_line: number?,
	caret_line: number?,
	selection: { from: number, to: number }?,
	shows_gutter: boolean?,
	-- 12, 13 or 14 (Luau has no number literal types).
	font_size: number?,
	breakpoints: any?,
	default_breakpoints: { number }?,
	label: string?,
	inline_hints: { [number]: Node }?,
}

-- hz-literal: `font_size` is the native's choice of 12, 13 or 14 (web
-- `fontSize`), each a type step and its line (CodeEditor.tsx SIZE).
local SIZE = {
	[12] = { text = "$horizon.text.sm.size", line = "$horizon.shell.editor.line.sm" },
	[13] = { text = "$horizon.text.base.size", line = "$horizon.shell.editor.line.base" },
	[14] = { text = "$horizon.text.md.size", line = "$horizon.shell.editor.line.md" },
}

-- hz-literal: an indent guide every four columns (web INDENT), a count.
local INDENT = 4

-- hz-literal: JetBrains Mono's line box (hhea ascent 1020 + descent 300 per
-- 1000 em): how tall the browser draws an inline span's box, the indent
-- guides' hairlines, and where its text bottom (the caret's foot) falls.
local FONT_BOX = 1.32

local MARKER = {
	added = "$horizon.color.vcs_added",
	modified = "$horizon.color.vcs_modified",
	deleted = "$horizon.color.vcs_deleted",
}

type Entry = { key: string | number, number: number, line: CodeLine }

-- `code` as lines (syntax.luau keeps a diff's `add`/`remove`).
local function tokenize(code: string, language: string): { CodeLine }
	local out: { CodeLine } = {}
	for i, line in syntax.highlight(code, language) do
		out[i] = { tokens = line.tokens, diff = line.diff }
	end
	return out
end

-- The leading run of spaces as guides: how many, and the tokens after it.
local function split_indent(tokens: { syntax.Token }): (number, { syntax.Token })
	local first = tokens[1]
	if not first or first.kind ~= nil then
		return 0, tokens
	end
	local _, lead = string.find(first.text, "^ *")
	local guides = (lead or 0) // INDENT
	if guides == 0 then
		return 0, tokens
	end
	local rest = table.clone(tokens)
	rest[1] = { text = string.sub(first.text, guides * INDENT + 1), kind = nil }
	return guides, rest
end

return ui.component(function(props: Props): Node
	local first = props.first_line or 1
	local size = SIZE[props.font_size or 13] -- hz-literal: the native's default `font_size` (`.regular`), a choice
	assert(size, `HzCodeEditor: font_size is 12, 13 or 14, not {props.font_size}`)
	local line_h = size.line
	local gutter = props.shows_gutter ~= false
	local hints = props.inline_hints or {}
	local caret_line = props.caret_line
	local selection = props.selection
	local breakpoints = control.binding(props.breakpoints, table.clone(props.default_breakpoints or {}))
	local hovered = ui.use_state(nil :: number?)
	local text_pt = control.points(size.text)
	local line_pt = control.points(line_h)
	local caret_h = text_pt * (ui.theme.get("horizon.shell.editor.caret_em") :: number)
	-- The font's box centred in the row (CSS half-leading): its top, its height.
	local box_h = text_pt * FONT_BOX
	local box_top = (line_pt - box_h) / 2 -- hz-literal: half the leading on each side

	-- Rows as entries (key, number, line); an unchanged line at the same
	-- number keeps its entry, so `each` keeps its row.
	local kept: { [any]: Entry } = setmetatable({}, { __mode = "k" }) :: any
	local function entries(list: { CodeLine }): { Entry }
		local out: { Entry } = {}
		for i, line in list do
			local n = first + i - 1
			local e = kept[line]
			if not e or e.number ~= n then
				e = { key = line.id or n, number = n, line = line }
				kept[line] = e
			end
			out[i] = e
		end
		return out
	end
	local rows: any
	if control.is_state(props.lines) then
		rows = ui.computed(function()
			return entries(props.lines:get())
		end)
	elseif props.lines then
		rows = entries(props.lines)
	elseif control.is_state(props.code) then
		rows = ui.computed(function()
			return entries(tokenize(props.code:get(), props.language or "plain"))
		end)
	else
		rows = entries(tokenize(props.code or "", props.language or "plain"))
	end
	local function key(e: Entry): string | number
		return e.key
	end

	local function toggle(n: number)
		local list = table.clone(breakpoints:peek())
		local at = table.find(list, n)
		if at then
			table.remove(list, at)
		else
			table.insert(list, n)
		end
		breakpoints:set(list)
	end

	-- A row's fill: the caret row, then the selection, then its diff tint.
	local function backdrop(e: Entry): Node
		local n = e.number
		local fill = nil
		if n == caret_line then
			fill = "$horizon.color.caret_row"
		elseif selection and n >= selection.from and n <= selection.to then
			fill = "$horizon.color.selected"
		elseif e.line.diff == "add" then
			fill = "$horizon.color.success_tint"
		elseif e.line.diff == "remove" then
			fill = "$horizon.color.danger_tint"
		end
		return ui.div {
			class = if n == caret_line then "hz-editor-caret-row" else nil,
			h = line_h,
			shrink = 0,
			bg = fill,
		}
	end

	-- The breakpoint toggle, the number and the VCS marker.
	local function gutter_row(e: Entry): Node
		local n = e.number
		local function on(): boolean
			return table.find(breakpoints:get(), n) ~= nil
		end
		return ui.row {
			h = line_h,
			shrink = 0,
			ui.row {
				role = "button",
				label = `Toggle breakpoint on line {n}`,
				selected = on,
				focusable = true,
				cursor = "pointer",
				w = "$horizon.shell.editor.breakpoint",
				h = line_h,
				shrink = 0,
				justify = "center",
				items = "center",
				rounded = "$horizon.radius.chip",
				focus = control.ring,
				on_hover = function(inside: boolean)
					if inside then
						hovered:set(n)
					elseif hovered:peek() == n then
						hovered:set(nil)
					end
				end,
				on_click = function()
					toggle(n)
				end,
				on_key = function(k): boolean
					-- Space toggles as Return does (a focusable row takes
					-- only Return as a click).
					if k.key == " " then
						toggle(n)
						return true
					end
					return false
				end,
				ui.div {
					w = "$horizon.shell.editor.dot",
					h = "$horizon.shell.editor.dot",
					rounded = "$radius.full",
					bg = function(): string
						return if on() then "$horizon.color.danger"
							elseif hovered:get() == n then "$horizon.depth.editor_breakpoint_hover"
							else "$horizon.depth.clear"
					end,
					shadow = function(): any
						return if on() then "$horizon.depth.editor_breakpoint_ring" else false
					end,
				},
			},
			ui.row {
				w = "$horizon.shell.editor.number",
				h = line_h,
				shrink = 0,
				pr = "$horizon.space.12",
				justify = "end",
				items = "center",
				aria_hidden = true,
				control.text {
					tostring(n),
					literal = true,
					font = "$horizon.font.mono",
					text_size = "$horizon.text.xs.size",
					line_height = line_h,
					color = "$horizon.color.fg_subtle",
					tabular = true,
				},
			},
			ui.div {
				w = "$horizon.shell.editor.marker",
				h = line_h,
				shrink = 0,
				rounded = "$horizon.radius.chip",
				bg = if e.line.marker then MARKER[e.line.marker] else nil,
				aria_hidden = true,
			},
		}
	end

	local function mono(text: string, extra: { [string]: any }?): Node
		local p: { [any]: any } = {
			text,
			literal = true,
			font = "$horizon.font.mono",
			text_size = size.text,
			shrink = 0,
		}
		for k, v in extra or {} do
			p[k] = v
		end
		return control.text(p)
	end

	-- A line of code: diff sign, indent guides, tokens, caret, ghost, chip
	-- and hint, 14 in from the gutter.
	local function code_row(e: Entry): Node
		local n, line = e.number, e.line
		local guides, tokens = split_indent(line.tokens)
		local out: { [any]: any } = {
			label = `Line {n}`,
			relative = true,
			h = line_h,
			shrink = 0,
			items = "center",
			pl = "$horizon.shell.editor.pl",
			pr = "$horizon.shell.editor.pr",
		}
		if line.diff then
			table.insert(
				out,
				mono(if line.diff == "add" then "+" else "\u{2212}", {
					absolute = true,
					left = control.points("$horizon.space.2"),
					top = 0,
					line_height = line_h,
					color = if line.diff == "add" then "$horizon.color.success_fg" else "$horizon.color.danger_fg",
					aria_hidden = true,
				})
			)
		end
		-- Each guide is its indent's four spaces with a hairline down their
		-- left edge, as tall as the font's box (web `hz-hairline-l` on an
		-- inline span), not the row.
		for _ = 1, guides do
			table.insert(
				out,
				ui.row {
					relative = true,
					shrink = 0,
					mono(string.rep(" ", INDENT), { line_height = line_h }),
					ui.div {
						absolute = true,
						left = 0,
						top = box_top,
						w = 1,
						h = box_h,
						bg = "$horizon.color.line",
					},
				}
			)
		end
		local text: { [any]: any } = {
			literal = true,
			shrink = 0,
			font = "$horizon.font.mono",
			text_size = size.text,
			line_height = line_h,
			color = "$horizon.color.fg",
		}
		for _, t in tokens do
			if t.text ~= "" then
				table.insert(
					text,
					ui.span {
						t.text,
						literal = true,
						color = syntax.COLOR[t.kind or "plain"],
						italic = t.kind == "comment",
					}
				)
			end
		end
		if #text > 0 then
			table.insert(out, control.rich(text))
		end
		if n == caret_line then
			-- 2 wide, 1.15em tall, 1 after the text (web `ml-px`: the box is
			-- that 1 wider, the bar at its end), its foot on the foot of the
			-- font's box (web `align-text-bottom`).
			table.insert(
				out,
				ui.row {
					relative = true,
					w = control.points("$horizon.shell.editor.caret_w") + 1,
					h = line_h,
					shrink = 0,
					aria_hidden = true,
					ui.div {
						class = "hz-editor-caret",
						absolute = true,
						left = 1,
						top = box_top + box_h - caret_h,
						w = "$horizon.shell.editor.caret_w",
						h = caret_h,
						rounded = "$horizon.radius.chip",
						bg = "$horizon.color.fg",
					},
				}
			)
		end
		if line.ghost then
			table.insert(
				out,
				mono(line.ghost, {
					italic = true,
					line_height = line_h,
					color = "$horizon.color.fg_subtle",
				})
			)
			table.insert(
				out,
				ui.row(hzDepth("key", {
					h = "$horizon.shell.editor.chip",
					px = "$horizon.space.8",
					ml = "$horizon.shell.editor.chip_ml",
					shrink = 0,
					items = "center",
					rounded = "$radius.full",
					aria_hidden = true,
					control.text {
						"Tab to accept",
						font = "$horizon.font.sans",
						text_size = "$horizon.text.xs.size",
						weight = "$horizon.weight.medium",
						color = "$horizon.color.fg_muted",
					},
				}))
			)
		end
		local hint = hints[n]
		if hint then
			table.insert(
				out,
				ui.row {
					ml = "$horizon.space.24",
					shrink = 0,
					items = "center",
					font = "$horizon.font.sans",
					text_size = "$horizon.text.sm.size",
					hint,
				}
			)
		end
		return ui.row(out)
	end

	-- Two layers: the row fills span the editor's width and stay put, the
	-- gutter and code over them scroll sideways (zgx's `scroll_x` content is
	-- only as wide as its longest line; docs/Gaps.md, Code block).
	return ui.scroll {
		role = "group",
		label = props.label or "Code editor",
		grow = 1,
		min_h = 0,
		py = "$horizon.space.10",
		bg = "$horizon.color.surface",
		color = "$horizon.color.fg",
		font = "$horizon.font.mono",
		ui.overlay {
			ui.each(rows, backdrop, { key = key }),
			ui.scroll_x {
				items = "start",
				if gutter
					then ui.column {
						role = "group",
						label = "Breakpoints",
						focus_group = "vertical",
						shrink = 0,
						ui.each(rows, gutter_row, { key = key }),
					}
					else nil,
				ui.column {
					shrink = 0,
					ui.each(rows, code_row, { key = key }),
				},
			},
		},
	}
end)
