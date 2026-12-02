-- HzButtonGroup and HzToggleButton: a spaced group, an attached one, and
-- attached toggles with the first on. Web reference:
-- tools/references/stories.tsx `button-group`.

local horizon = require("@horizon")
local HzButtonGroup = horizon.HzButtonGroup
local HzToggleButton = horizon.HzToggleButton
local HzButton = horizon.HzButton

return {
	{
		id = "button-group",
		component = "HzButtonGroup, HzToggleButton",
		w = 300,
		h = 162,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.16",
				items = "start",
				HzButtonGroup { HzButton { title = "Day" }, HzButton { title = "Week" }, HzButton { title = "Month" } },
				HzButtonGroup {
					attached = true,
					HzButton { title = "Day" },
					HzButton { title = "Week" },
					HzButton { title = "Month" },
				},
				HzButtonGroup {
					attached = true,
					HzToggleButton { title = "Bold", is_on = true },
					HzToggleButton { title = "Italic", is_on = false },
					HzToggleButton { title = "Underline", is_on = false },
				},
			}
		end,
	},
}
