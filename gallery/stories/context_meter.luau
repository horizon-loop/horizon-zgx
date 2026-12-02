-- HzContextMeter: the demo breakdown (42%), a meter past 80% (warning), and
-- the compact pills at each level. Web reference:
-- tools/references/stories.tsx `context-meter`.

local horizon = require("@horizon")
local demo = require("@self/agent_demo")
local HzContextMeter = horizon.HzContextMeter

return {
	{
		id = "context-meter",
		component = "HzContextMeter",
		w = 360,
		h = 216,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				gap = "$horizon.space.20",
				HzContextMeter { used = 84200, limit = 200000, breakdown = demo.BREAKDOWN },
				HzContextMeter { used = 172000, limit = 200000 },
				ui.row {
					gap = "$horizon.space.8",
					HzContextMeter { used = 84200, limit = 200000, compact = true },
					HzContextMeter { used = 172000, limit = 200000, compact = true },
					HzContextMeter { used = 194000, limit = 200000, compact = true },
				},
			}
		end,
	},
}
