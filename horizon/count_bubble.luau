-- The compact count bubble of the shell (web: horizon-ui `Counter`, neutral,
-- components/data/Counter.tsx; desktop: Shell/HzShellSupport.swift
-- `HzCountBubble`, internal there too): a pill at least
-- `$horizon.shell.counter.h` across, the count in 10-point semibold tabular
-- figures, muted on the `hover_2` tint; above `max` it reads `max+`. `small`
-- is the dock bar badge's (web `h-3.5 min-w-3.5 px-0.5`).
--
--   CountBubble { count = 3 }

local control = require("@self/control")

export type Props = { count: number, max: number?, small: boolean? }

-- hz-literal: the web Counter's default `max`, a count.
local MAX = 99

return function(props: Props): Node
	local max = props.max or MAX
	local side = if props.small then "$horizon.shell.counter.dock" else "$horizon.shell.counter.h"
	return ui.row {
		h = side,
		min_w = side,
		px = if props.small then "$horizon.space.2" else "$horizon.space.4",
		shrink = 0,
		items = "center",
		justify = "center",
		rounded = "$radius.full",
		bg = "$horizon.color.hover_2",
		aria_hidden = true,
		control.text {
			if props.count > max then `{max}+` else tostring(props.count),
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.shell.counter.text",
			line_height = "$horizon.shell.counter.text",
			weight = "$horizon.weight.semibold",
			tabular = true,
			color = "$horizon.color.fg_muted",
		},
	}
end
