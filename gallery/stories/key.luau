-- HzKey: raised square keys (at rest, toggled on, small), ghost round keys
-- (hovered, toggled on) and an ai key with its live dot. Web reference:
-- tools/references/stories.tsx `key`.

local horizon = require("@horizon")
local HzKey = horizon.HzKey

return {
	{
		id = "key",
		component = "HzKey",
		w = 380,
		h = 80,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				items = "center",
				HzKey { icon = "pointer", label = "Select" },
				HzKey { icon = "grid", label = "Grid", is_on = true },
				HzKey { icon = "pointer", label = "Select", size = "sm" },
				HzKey { icon = "pointer", label = "Select", shape = "round", look = "ghost", state = "hover" },
				HzKey { icon = "grid", label = "Grid", shape = "round", look = "ghost", is_on = true },
				HzKey { icon = "sparkles", label = "Assist", tone = "ai", live = "ai" },
			}
		end,
	},
}
