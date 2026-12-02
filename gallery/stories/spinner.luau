-- HzSpinner and HzLiveDot at rest (the gallery renders statically): the
-- spinner's tones and a larger one, the live and ai dots. Web reference:
-- tools/references/stories.tsx `spinner`.

local horizon = require("@horizon")
local HzSpinner = horizon.HzSpinner
local HzLiveDot = horizon.HzLiveDot

return {
	{
		id = "spinner",
		component = "HzSpinner, HzLiveDot",
		w = 260,
		h = 60,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.16",
				items = "center",
				color = "$horizon.color.fg",
				HzSpinner {},
				HzSpinner { tone = "accent" },
				HzSpinner { tone = "ai" },
				HzSpinner { size = 20 },
				HzLiveDot {},
				HzLiveDot { kind = "ai" },
			}
		end,
	},
}
