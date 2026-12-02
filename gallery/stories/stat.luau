-- HzStat: with its change and trend, a falling one with a unit, and one in
-- a tone with an icon. Web reference (Stat): tools/references/stories.tsx
-- `stat`.

local horizon = require("@horizon")
local HzStat = horizon.HzStat

local SERIES = { 12, 14, 13, 16, 15, 18, 17, 20, 19, 22, 21, 24, 23, 26, 25, 29 }
local FALLING = { 30, 28, 29, 26, 27, 24, 25, 22, 23, 20 }

return {
	{
		id = "stat",
		component = "HzStat",
		w = 680,
		h = 128,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.24",
				items = "start",
				ui.column { w = 200, HzStat { label = "Tokens today", value = "184,203", delta = 8.1, spark = SERIES } },
				ui.column { w = 200, HzStat { label = "Latency", value = "212", unit = "ms", delta = -4.2, spark = FALLING } },
				ui.column {
					w = 200,
					HzStat { label = "Agent runs", value = "1,204", delta = 12.4, tone = "ai", icon = "sparkles", spark = SERIES },
				},
			}
		end,
	},
}
