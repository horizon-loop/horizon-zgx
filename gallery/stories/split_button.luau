-- HzSplitButton: primary and secondary. Web reference:
-- tools/references/stories.tsx `split-button`.

local horizon = require("@horizon")
local HzSplitButton = horizon.HzSplitButton
local HzMenu = horizon.HzMenu

local MENU = {
	HzMenu.item("tests", "Run tests", { shortcut = "⌘R" }),
	HzMenu.item("watch", "Run in watch mode"),
	HzMenu.item("debug", "Debug", { shortcut = "⌘⇧D" }),
	HzMenu.item("profile", "Profile build"),
}

return {
	{
		id = "split-button",
		component = "HzSplitButton",
		w = 300,
		h = 70,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				items = "center",
				HzSplitButton { title = "Run tests", menu = MENU },
				HzSplitButton { title = "Deploy", variant = "secondary", menu = MENU },
			}
		end,
	},
}
