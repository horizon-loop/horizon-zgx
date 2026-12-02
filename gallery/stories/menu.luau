-- HzMenu: the web's default menu (icons, a shortcut, a submenu, a checkbox,
-- a danger row), its first row highlighted. HzDropdownMenu and
-- hzContextMenu open this tray. Web reference: tools/references/stories.tsx
-- `menu`.

local horizon = require("@horizon")
local HzMenu = horizon.HzMenu

return {
	{
		id = "menu",
		component = "HzMenu, HzDropdownMenu",
		w = 300,
		h = 310,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				items = "start",
				HzMenu {
					highlights_first = true,
					items = {
						HzMenu.item("copy-path", "Copy path", { icon = "copy", shortcut = "⌘⇧C" }),
						HzMenu.item("copy-link", "Copy link", { icon = "link" }),
						HzMenu.item("open-window", "Open in new window", { icon = "externalLink" }),
						HzMenu.submenu("edit", "Edit", {
							HzMenu.item("rename", "Rename", { shortcut = "F2" }),
							HzMenu.item("duplicate", "Duplicate", { shortcut = "⌘D" }),
							HzMenu.item("move", "Move to…"),
						}, { icon = "edit" }),
						HzMenu.separator("sep-1"),
						HzMenu.checkbox("wrap", "Wrap lines", true),
						HzMenu.separator("sep-2"),
						HzMenu.item("delete", "Delete", { icon = "trash", danger = true }),
					},
				},
			}
		end,
	},
}
