-- HzIconButton: the three variants, each toggled on, and the small and
-- large sizes. Web reference: tools/references/stories.tsx `icon-button`.

local horizon = require("@horizon")
local HzIconButton = horizon.HzIconButton

return {
	{
		id = "icon-button",
		component = "HzIconButton",
		w = 400,
		h = 76,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.8",
				items = "center",
				HzIconButton { icon = "gear", label = "Settings" },
				HzIconButton { icon = "gear", label = "Settings", variant = "secondary" },
				HzIconButton { icon = "sparkles", label = "Ask AI", variant = "ai" },
				HzIconButton { icon = "bell", label = "Notifications", is_on = true },
				HzIconButton { icon = "bell", label = "Notifications", variant = "secondary", is_on = true },
				HzIconButton { icon = "sparkles", label = "Ask AI", variant = "ai", is_on = true },
				HzIconButton { icon = "copy", label = "Copy", size = "sm" },
				HzIconButton { icon = "plus", label = "Add", variant = "secondary", size = "lg" },
			}
		end,
	},
}
