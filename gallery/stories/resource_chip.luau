-- HzResourceChip: static chips in a few colours, a given monogram, and a
-- clickable one at rest. Web reference (ResourceChip):
-- tools/references/stories.tsx `resource-chip`.

local horizon = require("@horizon")
local HzResourceChip = horizon.HzResourceChip

return {
	{
		id = "resource-chip",
		component = "HzResourceChip",
		w = 560,
		h = 64,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.8",
				items = "center",
				HzResourceChip { name = "payments-service" },
				HzResourceChip { name = "web-app", color = "cat-1" },
				HzResourceChip { name = "Data Platform", color = "cat-5" },
				HzResourceChip { name = "horizon-ui", monogram = "H", color = "cat-7" },
				HzResourceChip { name = "billing", color = "cat-3", action = function() end },
			}
		end,
	},
}
