-- HzChip: a filter chip, a capsule of the control height: the hover fill
-- off, a raised keycap on, an optional count after the label in mono 600
-- in the risk ink (native: HorizonMobile `HzChip`, Components/HzControls.swift;
-- no desktop counterpart, so desktop sizes from the tokens; web: none, the
-- closest is `ToggleButton`).
--
--   HzChip { title = "Failing", is_on = only_failing, count = "3", action = toggle_failing }
--
-- `is_on` is a value, a state or a function the chip shows (the native
-- takes a plain Bool): `action` decides what a click does.

local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Props = {
	title: string,
	is_on: any?,
	count: string?,
	action: (() -> ())?,
}

-- hz-literal: pressed scale (native HzPressStyle, the web buttons' 0.97: a literal there too).
local PRESS = 0.97

return ui.component(function(props: Props): Node
	local function on(): boolean
		return control.value(props.is_on) == true
	end
	local p: { [any]: any } = {
		role = "button",
		label = props.title,
		selected = on,
		focusable = true,
		focus = control.ring,
		relative = true,
		shrink = 0,
		h = "$horizon.size.control_md",
		px = "$horizon.space.12",
		gap = "$horizon.space.6",
		items = "center",
		rounded = "$radius.full",
		color = "$horizon.color.fg",
		-- Off: the hover fill; on, the keycap layer below covers it.
		bg = function(): string
			return if on() then "transparent" else "$horizon.color.hover"
		end,
		active = { scale = PRESS },
		on_click = function()
			if props.action then
				props.action()
			end
		end,
		-- On: a raised keycap (web `hz-key` at rest), a layer of its own so
		-- the gradient fill shader stays as it is while it shows or hides.
		ui.div(hzDepth("key", {
			absolute = true,
			left = 0,
			top = 0,
			right = 0,
			bottom = 0,
			rounded = "$radius.full",
			pointer_events = "none",
			aria_hidden = true,
			opacity = function(): number
				return if on() then 1 else 0
			end,
		})),
		control.text {
			props.title,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.base.size",
			line_height = "$horizon.text.base.line",
			weight = "$horizon.weight.medium",
		},
	}
	if props.count then
		table.insert(
			p,
			control.text {
				props.count,
				font = "$horizon.font.mono",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				weight = "$horizon.weight.semibold",
				color = "$horizon.color.danger_fg",
			}
		)
	end
	return ui.row(p)
end)
