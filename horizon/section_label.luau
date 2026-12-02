-- HzSectionLabel: a mono caps label heading a section (native
-- `HzSectionLabel`, Components/HzList.swift; web: none, the playground's
-- specimen labels `hz-caps text-hz-xs text-hz-fg-muted`).

local control = require("@self/control")

export type Props = {
	text: string,
	-- Space above it: a space token, `"space.16"` or `"$horizon.space.16"`
	-- (default `space.24`).
	top: string?,
}

return ui.component(function(props: Props): Node
	local top = props.top or "space.24"
	return ui.row {
		w_full = true,
		px = "$horizon.space.4",
		pt = if string.sub(top, 1, 1) == "$" then top else `$horizon.{top}`,
		pb = "$horizon.space.8",
		role = "heading",
		heading = 2, -- hz-literal: a heading level
		label = props.text,
		control.text {
			-- (zgx has no text-transform: the web's `uppercase`, applied here.)
			string.upper(props.text),
			literal = true,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			letter_spacing = "$horizon.text.xs.caps",
			weight = "$horizon.weight.caps",
			color = "$horizon.color.fg_muted",
			truncate = true,
		},
	}
end)
