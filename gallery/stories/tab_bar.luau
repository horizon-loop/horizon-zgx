-- HzTabBar: four tabs, the second selected, a badge on the third. Web
-- reference: tools/references/stories.tsx `tab-bar`.

local horizon = require("@horizon")

return {
	{
		id = "tab-bar",
		component = "HzTabBar",
		w = 400,
		h = 92,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				horizon.HzTabBar {
					items = {
						{ title = "Home", icon = "inbox" },
						{ title = "Agents", icon = "bot" },
						{ title = "Activity", icon = "activity", badge = "3" },
						{ title = "Settings", icon = "gear" },
					},
					selection = 2,
				},
			}
		end,
	},
}
