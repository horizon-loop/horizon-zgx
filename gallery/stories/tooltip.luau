-- HzTooltip: the bubble with a shortcut and without. Web reference:
-- tools/references/stories.tsx `tooltip`.

local horizon = require("@horizon")
local HzTooltip = horizon.HzTooltip

return {
	{
		id = "tooltip",
		component = "HzTooltip",
		w = 280,
		h = 70,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.16",
				items = "start",
				HzTooltip.Bubble { text = "Run tests", shortcut = { "⌘", "R" } },
				HzTooltip.Bubble { text = "Settings" },
			}
		end,
	},
}
