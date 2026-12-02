-- HzSparkline in four tones (ai with its gradient), one without an area,
-- and one filling its width. Web reference (Sparkline):
-- tools/references/stories.tsx `sparkline`.

local horizon = require("@horizon")
local HzSparkline = horizon.HzSparkline

local DATA = { 4, 6, 5, 8, 7, 9, 8, 11, 10, 9, 12, 14, 13, 12, 15, 14, 17, 16, 19, 21 }
local DOWN = { 21, 19, 20, 16, 17, 14, 15, 12, 13, 9, 10, 8, 6, 7, 5 }

return {
	{
		id = "sparkline",
		component = "HzSparkline",
		w = 560,
		h = 120,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.16",
				ui.row {
					gap = "$horizon.space.16",
					HzSparkline { data = DATA },
					HzSparkline { data = DATA, tone = "success" },
					HzSparkline { data = DOWN, tone = "danger", area = false },
					HzSparkline { data = DATA, tone = "ai" },
				},
				HzSparkline { data = DOWN, width = "fill", height = 24, tone = "neutral" },
			}
		end,
	},
}
