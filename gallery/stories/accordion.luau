-- HzAccordion: horizon-ui's demo items, plain and multiple with the first
-- open; and card items, single, with the second open. Web reference:
-- tools/references/stories.tsx `accordion`, `accordion-card`.

local horizon = require("@horizon")

local ITEMS = {
	{
		value = "workspace",
		title = "Workspace",
		icon = "edit",
		meta = "4 settings",
		content = "Font size 13 px, line height 1.5, ligatures on, wrap long lines off.",
	},
	{
		value = "appearance",
		title = "Appearance",
		icon = "palette",
		meta = "Dark",
		content = "Theme follows the system. Density is compact. Reduce motion is off.",
	},
	{
		value = "shortcuts",
		title = "Shortcuts",
		icon = "keyboard",
		content = "12 custom shortcuts. Open the command palette with ⌘K.",
	},
	{
		value = "agents",
		title = "Agents",
		icon = "bot",
		meta = "Apollo Balanced",
		content = "Apollo asks before running commands and before writing outside the workspace.",
	},
}

return {
	{
		id = "accordion",
		component = "HzAccordion",
		w = 440,
		h = 252,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				horizon.HzAccordion { items = ITEMS, value = { "workspace" } },
			}
		end,
	},
	{
		id = "accordion-card",
		component = "HzAccordion",
		w = 440,
		h = 276,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				horizon.HzAccordion { items = ITEMS, type = "single", variant = "card", value = { "appearance" } },
			}
		end,
	},
}
