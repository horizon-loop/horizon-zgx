-- HzSplitButton: a main action plus a chevron that opens related actions
-- (web: horizon-ui `SplitButton`, components/actions/SplitButton.tsx;
-- desktop HzSplitButton, Actions/HzSplitButton.swift).
--
--   HzSplitButton { title = "Run tests", action = run, menu = {
--       HzMenu.item("watch", "Run in watch mode"),
--       HzMenu.item("debug", "Debug", { shortcut = "⌘⇧D", action = debug }),
--   } }
--
-- Two halves of one pill, squared where they meet, a 1-point divider between
-- them (the on-ink colour at 30% on primary, the groove on secondary); the
-- chevron half is square (the control height) and opens `menu` (HzMenu
-- items) below it, lined up with its end (hzDropdownMenu: Return, Space or
-- Down open it from the keyboard; focus comes back to the chevron).
-- `variant` primary (default) or secondary; `size`; `disabled` both halves.

local HzButton = require("@self/button")
local HzIconButton = require("@self/icon_button")
local HzMenu = require("@self/menu")
local control = require("@self/control")
local dropdown = require("@self/dropdown_menu")

export type Props = {
	title: string,
	variant: ("primary" | "secondary")?,
	size: control.Size?,
	menu: { HzMenu.Item },
	disabled: any?,
	action: (() -> ())?,
	is_presented: any?,
}

-- One half, placed in the run (`horizon.button_group`, which HzButton reads).
local function half(position: { [string]: any }, node: Node): Node
	return ui.div { shrink = 0, provide = { ["horizon.button_group"] = position }, node }
end

return ui.component(function(props: Props): Node
	local variant = props.variant or "primary"
	assert(variant == "primary" or variant == "secondary", `HzSplitButton: variant is "primary" or "secondary", not "{variant}"`)
	local size: control.Size = props.size or "md"
	local open = control.binding(props.is_presented, false)
	local divider = if variant == "primary"
		then { bg = "$horizon.depth.split_divider" }
		else { bg = "$horizon.gradient.groove.top" }
	divider.w = 1
	divider.h = control.HEIGHT[size]
	divider.shrink = 0
	divider.aria_hidden = true
	return ui.row {
		role = "group",
		label = props.title,
		items = "stretch",
		shrink = 0,
		half(
			{ is_first = true, is_last = false, trims = false },
			HzButton {
				title = props.title,
				variant = variant,
				size = size,
				disabled = props.disabled,
				action = props.action,
			}
		),
		ui.div(divider),
		half(
			{ is_first = false, is_last = true, trims = false, pill = true },
			dropdown.attach(
				HzIconButton {
					icon = "chevronDown",
					label = "More options",
					fill = variant,
					size = size,
					tooltip = false,
					disabled = props.disabled,
					action = function()
						open:set(not open:peek())
					end,
				},
				{ items = props.menu, is_presented = open, align = "end" }
			)
		),
	}
end)
