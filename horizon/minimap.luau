-- HzMinimap: a 64-point overview of a file, one bar row per line in its
-- tokens' colours, the visible range a lighter box (web: horizon-ui
-- `Minimap`, components/shell/Minimap.tsx). Decorative (`aria_hidden`).
--
--   HzMinimap { code = source, language = "kotlin", viewport = { from = 1, to = 12 } }
--   HzMinimap { lines = editor_lines, viewport = visible }   -- HzCodeEditor's CodeLines
--
-- `horizon.minimap.width` wide, 8 in, clipped. Each line is a
-- `horizon.minimap.bar` row, 1 below it (a `horizon.minimap.pitch` a line),
-- at 40%: each token's text, its leading and trailing blanks left empty,
-- is a bar `horizon.minimap.char` a character long in its syntax colour
-- (plain in fg; syntax.luau COLOR). The viewport (`{ from, to }`, lines
-- from 1, inclusive; a value, a state or a function) is a chip-radius
-- `hover` box across the width from line `from` to `to`; none without one.
-- `lines` are syntax.luau's lines (`{ tokens = { { text, kind? } } }`, as
-- HzCodeEditor takes them), a list or a state of one, built in place by
-- position; `code` is tokenized in `language` (default plain) instead.
-- Blueprint's minimap is another thing (the diagram's boxes and the view):
-- HzBlueprint keeps its own.

local control = require("@self/control")
local syntax = require("@self/syntax")

export type Viewport = { from: number, to: number }
export type Props = {
	lines: any?,
	code: string?,
	language: string?,
	viewport: any?,
}

-- hz-literal: a row's opacity (web `opacity-40`), a literal there too.
local ROW_OPACITY = 0.4

-- One line's bars: a gap for blanks, a bar for each token's body.
local function line_row(line: syntax.Line, char: number): Node
	local p: { [any]: any } = {
		w_full = true,
		h = "$horizon.minimap.bar",
		mb = "$horizon.minimap.gap",
		shrink = 0,
		overflow = "hidden",
		opacity = ROW_OPACITY,
		class = "hz-minimap-row",
	}
	local gap = 0
	for _, t in line.tokens do
		local text = t.text
		local body = string.match(text, "^%s*(.-)%s*$") or ""
		local lead = #(string.match(text, "^%s*") or "")
		local size = utf8.len(text) or #text
		local body_size = utf8.len(body) or #body
		if body_size == 0 then
			gap += size * char
		else
			gap += lead * char
			if gap > 0 then
				table.insert(p, ui.div { w = gap, shrink = 0 })
			end
			table.insert(p, ui.div {
				w = body_size * char,
				h_full = true,
				shrink = 0,
				bg = syntax.COLOR[t.kind or "plain"],
			})
			gap = (size - lead - body_size) * char
		end
	end
	return ui.row(p)
end

return ui.component(function(props: Props): Node
	local char = control.points("$horizon.minimap.char")
	local pitch = control.points("$horizon.minimap.pitch")
	local lines = props.lines
	if lines == nil then
		lines = if props.code then syntax.highlight(props.code, props.language or "plain") else {}
	end
	local function viewport(): Viewport?
		return control.value(props.viewport)
	end
	return ui.column {
		aria_hidden = true,
		w = "$horizon.minimap.width",
		shrink = 0,
		overflow = "hidden",
		p = "$horizon.space.8",
		class = "hz-minimap",
		ui.column {
			w_full = true,
			relative = true,
			ui.show(function(): boolean
				return viewport() ~= nil
			end, ui.div {
				absolute = true,
				left = 0,
				right = 0,
				top = function(): number
					local v = viewport()
					return if v then (v.from - 1) * pitch else 0
				end,
				h = function(): number
					local v = viewport()
					return if v then math.max(1, v.to - v.from + 1) * pitch else 0
				end,
				rounded = "$horizon.radius.chip",
				class = "hz-minimap-viewport",
				bg = "$horizon.color.hover",
			}),
			ui.each(lines, function(line: syntax.Line): Node
				return line_row(line, char)
			end, { w_full = true }),
		},
	}
end)
