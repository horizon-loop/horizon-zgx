-- The UI sizes (HzTheme `scale`): buttons and a menu in scoped subtrees,
-- and the declared size a state drives, for tests/scale.test.luau.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local HzButton = horizon.HzButton
local HzMenu = horizon.HzMenu
local HzTheme = horizon.HzTheme

local size = ui.state("size", "regular")
local menu_open = ui.state("menu_open", false)
ui.effect(function()
	HzTheme.scale(size:get())
end)

return ui.column {
	p = "$horizon.space.20",
	gap = "$horizon.space.8",
	items = "start",
	HzButton { id = "declared", title = "Declared" },
	HzTheme { scale = "small", items = "start", HzButton { id = "small", title = "Small" },
		HzTheme { scale = "regular", items = "start", HzButton { id = "restored", title = "Restored" } },
		horizon.HzDropdownMenu {
			items = { HzMenu.item("copy", "Copy"), HzMenu.item("cut", "Cut") },
			is_presented = menu_open,
			trigger = function(toggle)
				return HzButton { id = "menu-trigger", title = "Options", action = toggle }
			end,
		},
	},
	HzTheme { scale = "large", theme = "light", items = "start", HzButton { id = "large", title = "Large" } },
}
