-- HzSearchField: empty with its shortcut, filled (the clear button), and the
-- small and large sizes. Web reference (SearchField):
-- tools/references/stories.tsx `search-field`.

local horizon = require("@horizon")
local HzSearchField = horizon.HzSearchField

return {
	{
		id = "search-field",
		component = "HzSearchField",
		w = 360,
		h = 206,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				HzSearchField { text = "", shortcut = { "⌘", "K" } },
				HzSearchField { text = "rate table" },
				HzSearchField { text = "", placeholder = "Filter files", size = "sm" },
				HzSearchField { text = "", placeholder = "Search everything", size = "lg" },
			}
		end,
	},
}
