-- HzSegmented at the three sizes, a different option selected in each.
-- Web reference: tools/references/stories.tsx `segmented-control`.

local horizon = require("@horizon")
local HzSegmented = horizon.HzSegmented

local OPTIONS = { "Code", "Split", "Preview" }

return {
	{
		id = "segmented-control",
		component = "HzSegmented",
		w = 320,
		h = 160,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.16",
				items = "start",
				HzSegmented { options = OPTIONS, selection = 1, size = "sm", label = "View" },
				HzSegmented { options = OPTIONS, selection = 2, label = "View" },
				HzSegmented { options = OPTIONS, selection = 3, size = "lg", label = "View" },
			}
		end,
	},
}
