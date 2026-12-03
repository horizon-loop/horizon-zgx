-- HzCounter: the three tones, and counts past `max` ("99+", "999+"). Web
-- reference: tools/references/web_inputs.tsx `counter`.

local horizon = require("@horizon")
local HzCounter = horizon.HzCounter

return {
	{
		id = "counter",
		component = "HzCounter",
		w = 300,
		h = 56,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.8",
				items = "center",
				HzCounter { count = 3 },
				HzCounter { count = 12, tone = "accent" },
				HzCounter { count = 7, tone = "danger" },
				HzCounter { count = 120 },
				HzCounter { count = 1000, max = 999, tone = "danger" },
			}
		end,
	},
}
