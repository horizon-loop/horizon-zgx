-- HzChip off and on, with and without a count. Web reference (built from
-- utilities: horizon-ui has no chip): tools/references/stories.tsx `chip`.

local horizon = require("@horizon")
local HzChip = horizon.HzChip

return {
	{
		id = "chip",
		component = "HzChip",
		w = 400,
		h = 70,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.8",
				items = "center",
				HzChip { title = "All" },
				HzChip { title = "Failing", is_on = true, count = "3" },
				HzChip { title = "Flaky", count = "12" },
				HzChip { title = "Mine", is_on = true },
			}
		end,
	},
}
