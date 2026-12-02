-- HzActionBar: Cancel and Save in the pill tray. Web reference:
-- tools/references/stories.tsx `action-bar`.

local horizon = require("@horizon")
local HzActionBar = horizon.HzActionBar

return {
	{
		id = "action-bar",
		component = "HzActionBar",
		w = 400,
		h = 84,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				HzActionBar {
					secondary = { title = "Cancel" },
					primary = { title = "Save", variant = "primary" },
				},
			}
		end,
	},
}
