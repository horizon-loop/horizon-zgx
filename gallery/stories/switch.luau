-- HzSwitch off and on at both sizes, with a title, and disabled. Web
-- reference: tools/references/stories.tsx `switch`.

local horizon = require("@horizon")
local HzSwitch = horizon.HzSwitch

return {
	{
		id = "switch",
		component = "HzSwitch",
		w = 480,
		h = 60,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.24",
				items = "center",
				HzSwitch { is_on = false },
				HzSwitch { is_on = true },
				HzSwitch { is_on = false, size = "sm" },
				HzSwitch { is_on = true, size = "sm" },
				HzSwitch { is_on = true, title = "Auto-save" },
				HzSwitch { is_on = true, disabled = true },
			}
		end,
	},
}
