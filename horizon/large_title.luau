-- HzLargeTitle: a screen's large title over an optional muted summary line
-- (native `HzLargeTitle`, Components/HzList.swift; web: none, built from
-- `text-hz-2xl font-semibold tracking-tight` and `text-hz-md
-- text-hz-fg-muted`). Desktop scale: the title is `text.xxl` semibold.

local control = require("@self/control")

export type Props = {
	title: string,
	subtitle: string?,
}

return ui.component(function(props: Props): Node
	local column: { [any]: any } = {
		w_full = true,
		gap = "$horizon.space.4",
		control.text {
			props.title,
			literal = true,
			role = "heading",
			heading = 1,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.xxl.size",
			line_height = "$horizon.text.xxl.line",
			letter_spacing = "$horizon.text.xxl.tight",
			weight = "$horizon.weight.semibold",
			color = "$horizon.color.fg",
			wrap = true,
		},
	}
	if props.subtitle then
		table.insert(column, control.text {
			props.subtitle,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.md.size",
			line_height = "$horizon.text.md.line",
			color = "$horizon.color.fg_muted",
			wrap = true,
		})
	end
	return ui.column(column)
end)
