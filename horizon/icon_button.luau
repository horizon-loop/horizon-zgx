-- HzIconButton: a square icon-only button at the control height, radius
-- control, with an accessible name that is also its tooltip (HzTooltip,
-- below it); toggled on it
-- sinks (ghost, secondary) or takes the ai ring (web: horizon-ui
-- `IconButton`, components/actions/IconButton.tsx; desktop HzIconButton,
-- `isSelected` is `is_on`).
--
--   HzIconButton { icon = "back", label = "Back", action = go_back }
--
-- `fill` (native) paints it as that HzButton variant instead, filled. With
-- no `icon` the square draws empty (the web's IconButton without a glyph).

local button = require("@self/button")
local control = require("@self/control")

export type Props = {
	icon: button.Icon?,
	label: string,
	variant: ("ghost" | "secondary" | "ai")?,
	size: control.Size?,
	is_on: any?,
	fill: button.Variant?,
	is_loading: any?,
	disabled: any?,
	action: (() -> ())?,
	-- Its label as an HzTooltip below it (default true; native `tooltip:`):
	-- off where the button already sits under a tooltip or opens a menu.
	tooltip: boolean?,
	-- Names the focusable button node (`#id`).
	id: string?,
}

local VARIANTS = { ghost = true, secondary = true, ai = true }

return ui.component(function(props: Props): Node
	local variant = props.fill or props.variant or "ghost"
	assert(props.fill or VARIANTS[variant], `HzIconButton: variant is "ghost", "secondary" or "ai", not "{variant}"`)
	local node = button.render({
		variant = variant,
		size = props.size,
		icon = props.icon,
		label = props.label,
		id = props.id,
		is_loading = props.is_loading,
		disabled = props.disabled,
		action = props.action,
	}, {
		square = true,
		selected = if props.is_on == nil then false else props.is_on,
		tooltip = props.tooltip,
	})
	return node
end)
