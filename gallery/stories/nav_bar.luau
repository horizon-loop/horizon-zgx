-- HzNavBar: a bar with back, title and an action; a stacked title with a
-- subtitle. Web reference: tools/references/stories.tsx `nav-bar`.

local horizon = require("@horizon")
local HzNavBar = horizon.HzNavBar

return {
	{
		id = "nav-bar",
		component = "HzNavBar",
		w = 400,
		h = 112,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				py = "$horizon.space.8",
				gap = "$horizon.space.8",
				HzNavBar {
					title = "Settings",
					on_back = function() end,
					actions = horizon.HzIconButton { icon = "more", label = "More", action = function() end },
				},
				HzNavBar {
					title = "horizon-zgx",
					subtitle = "main · 3 changes",
					on_back = function() end,
				},
			}
		end,
	},
}
