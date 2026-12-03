-- HzSkeleton at rest (the gallery renders statically): a list item (an
-- avatar and two lines) over a paragraph of three. Web reference:
-- tools/references/web_overlays.tsx `skeleton`.

local horizon = require("@horizon")
local HzSkeleton = horizon.HzSkeleton

return {
	{
		id = "skeleton",
		component = "HzSkeleton",
		w = 320,
		h = 140,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.16",
				ui.row {
					gap = "$horizon.space.12",
					items = "center",
					HzSkeleton { width = 32, height = 32, radius = "full" },
					ui.column { grow = 1, HzSkeleton { lines = 2, width = "70%" } },
				},
				HzSkeleton {},
			}
		end,
	},
}
