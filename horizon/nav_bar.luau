-- HzNavBar: a transparent bar: a back button, the title (with a subtitle,
-- stacked smaller) in the middle, trailing actions (native `HzNavBar`,
-- Components/HzBars.swift; web: none, closest `TitleBar`, built from
-- `IconButton` and text utilities). Desktop scale: `size.key` tall.

local HzIconButton = require("@self/icon_button")
local control = require("@self/control")

export type Props = {
	title: string?,
	subtitle: string?,
	on_back: (() -> ())?,
	-- Trailing nodes (icon buttons).
	actions: (Node | { Node })?,
}

return ui.component(function(props: Props): Node
	local stacked = props.subtitle ~= nil
	local middle: { [any]: any } = {
		grow = 1,
		basis = 0,
		min_w = 0,
		items = "center",
		justify = "center",
		truncate = true,
	}
	if props.title then
		local step = if stacked then "base" else "md"
		table.insert(middle, control.text {
			props.title,
			literal = true,
			role = "heading",
			heading = 1,
			font = "$horizon.font.sans",
			text_size = `$horizon.text.{step}.size`,
			line_height = `$horizon.text.{step}.line`,
			weight = "$horizon.weight.semibold",
			color = "$horizon.color.fg",
			truncate = true,
		})
	end
	if props.subtitle then
		table.insert(middle, control.text {
			props.subtitle,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			color = "$horizon.color.fg_muted",
			truncate = true,
		})
	end
	local bar: { [any]: any } = {
		w_full = true,
		h = "$horizon.size.key",
		px = "$horizon.space.8",
		gap = "$horizon.space.4",
		items = "center",
	}
	if props.on_back then
		table.insert(bar, HzIconButton { icon = "back", label = "Back", action = props.on_back })
	end
	table.insert(bar, ui.column(middle))
	if props.actions then
		table.insert(bar, ui.row { shrink = 0, items = "center", gap = "$horizon.space.4", props.actions })
	end
	return ui.row(bar)
end)
