-- HzRunControl: its four statuses stacked: idle (Run, Debug), running and
-- debugging (the tinted chip with its dot, Rerun, Stop), building (the
-- warning chip over its bar, Stop). Web reference:
-- tools/references/stories.tsx `run-control`.

local horizon = require("@horizon")
local HzRunControl = horizon.HzRunControl

return {
	{
		id = "run-control",
		component = "HzRunControl",
		w = 320,
		h = 176,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.12",
				gap = "$horizon.space.12",
				items = "start",
				HzRunControl {},
				HzRunControl { status = "running" },
				HzRunControl { status = "debugging", configuration = "RateTableTest" },
				HzRunControl { status = "building", configuration = "Application" },
			}
		end,
	},
}
