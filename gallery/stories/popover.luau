-- HzPopover: the panel alone, a short note and two actions. Web reference:
-- tools/references/stories.tsx `popover`.

local horizon = require("@horizon")
local HzPopover = horizon.HzPopover
local HzButton = horizon.HzButton

return {
	{
		id = "popover",
		component = "HzPopover",
		w = 320,
		h = 150,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				items = "start",
				HzPopover.Panel {
					ui.column {
						gap = "$horizon.space.12",
						ui.text {
							"Show only the issues assigned to you.",
							wrap = true,
							color = "$horizon.color.fg_muted",
						},
						ui.row {
							gap = "$horizon.space.8",
							justify = "end",
							HzButton { title = "Reset", variant = "ghost", size = "sm" },
							HzButton { title = "Apply", variant = "primary", size = "sm" },
						},
					},
				},
			}
		end,
	},
}
