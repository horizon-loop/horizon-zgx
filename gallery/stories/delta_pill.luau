-- HzDeltaPill by sign, with and without a value, and in a tone. Web
-- reference (DeltaPill): tools/references/stories.tsx `delta-pill`.

local horizon = require("@horizon")
local HzDeltaPill = horizon.HzDeltaPill

return {
	{
		id = "delta-pill",
		component = "HzDeltaPill",
		w = 520,
		h = 60,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.8",
				items = "center",
				HzDeltaPill { value = "1.2k", delta = 12.4 },
				HzDeltaPill { value = "$40", delta = -3.8 },
				HzDeltaPill { delta = 0 },
				HzDeltaPill { delta = 0.9 },
				HzDeltaPill { value = "84", delta = 5.2, tone = "ai" },
				HzDeltaPill { delta = -1.5, tone = "warning" },
			}
		end,
	},
}
