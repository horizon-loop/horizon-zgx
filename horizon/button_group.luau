-- HzButtonGroup and HzToggleButton (web: horizon-ui `ButtonGroup` and
-- `ToggleButton`, components/actions/ButtonGroup.tsx, ToggleButton.tsx;
-- desktop HzButtonGroup and HzToggleButton, Actions/HzButtonGroup.swift).
--
--   HzButtonGroup { HzButton { title = "Day" }, HzButton { title = "Week" }, HzButton { title = "Month" } }
--   HzButtonGroup { attached = true, HzToggleButton { title = "Bold", is_on = bold }, … }
--
-- HzButtonGroup: related buttons 8 apart (role group); `attached` joins them
-- into one bar: each overlaps the one before by a point (their rings share
-- a hairline), the corners that meet are square, every labelled button but
-- the last moves a point of padding from its start to its end, and the
-- hovered or focused one draws on top. Its buttons (HzButton, HzIconButton,
-- HzToggleButton) read their place from it (`horizon.button_group`).
--
-- HzToggleButton: a button that stays on (Radix Toggle): a ghost button,
-- sunk (key-down) while `is_on` (a state) is true, `selected` for
-- assistive technology; a click toggles it.

local button = require("@self/button")
local control = require("@self/control")

export type GroupProps = { attached: boolean?, label: string?, [number]: Node }
export type ToggleProps = {
	title: string,
	is_on: any,
	size: control.Size?,
	icon: button.Icon?,
	disabled: any?,
	id: string?,
}

local HzToggleButton = ui.component(function(props: ToggleProps): Node
	local on = control.binding(props.is_on, false)
	return button.render({
		title = props.title,
		variant = "ghost",
		size = props.size,
		icon = props.icon,
		disabled = props.disabled,
		id = props.id,
		action = function()
			on:set(not on:peek())
		end,
	}, { selected = on })
end)

local HzButtonGroup = ui.component(function(props: GroupProps): Node
	local attached = props.attached == true
	local row: { [any]: any } = {
		role = "group",
		label = props.label,
		items = "center",
		shrink = 0,
		gap = if attached then nil else "$horizon.space.8",
	}
	local count = #props
	for i, child in ipairs(props) do
		if attached then
			table.insert(row, ui.div {
				shrink = 0,
				-- hz-literal: the web's `-ml-px` overlap, a literal there too: drawn a
				-- point left of the one before per place (a margin takes no
				-- negative token; docs/Gaps.md).
				x = 1 - i,
				provide = { ["horizon.button_group"] = { is_first = i == 1, is_last = i == count } },
				child,
			})
		else
			table.insert(row, child)
		end
	end
	return ui.row(row)
end)

return {
	HzButtonGroup = HzButtonGroup,
	HzToggleButton = HzToggleButton,
}
