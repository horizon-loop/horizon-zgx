-- HzField: rounded with and without an icon, the pill, and the small and
-- large sizes, all empty (placeholders). Web reference (TextField):
-- tools/references/stories.tsx `text-field`.

local horizon = require("@horizon")
local HzField = horizon.HzField

return {
	{
		id = "text-field",
		component = "HzField",
		w = 360,
		h = 256,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				HzField { placeholder = "Search files", text = "", icon = "search" },
				HzField { placeholder = "Project name", text = "" },
				HzField { placeholder = "Search", text = "", icon = "search", shape = "pill" },
				HzField { placeholder = "Small", text = "", size = "sm" },
				HzField { placeholder = "Large", text = "", size = "lg" },
			}
		end,
	},
}
