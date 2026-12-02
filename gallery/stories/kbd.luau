-- HzKbd: keycaps for shortcuts, sm and md. Web reference:
-- tools/references/stories.tsx `kbd`.

local horizon = require("@horizon")
local HzKbd = horizon.HzKbd

return {
	{
		id = "kbd",
		component = "HzKbd",
		w = 300,
		h = 66,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.16",
				items = "center",
				HzKbd { keys = { "⌘", "K" } },
				HzKbd { keys = { "⇧", "⌘", "P" } },
				HzKbd { keys = { "↵" }, size = "md" },
				HzKbd { keys = { "⌘K" }, size = "md" },
			}
		end,
	},
}
