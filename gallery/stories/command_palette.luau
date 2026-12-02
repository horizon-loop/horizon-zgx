-- HzCommandPalette inline: the web's twenty items under All, and the query
-- "rate" fuzzy-matched. Web reference: tools/references/stories.tsx
-- `command-palette`, `command-palette-query`.

local horizon = require("@horizon")
local HzCommandPalette = horizon.HzCommandPalette

return {
	{
		id = "command-palette",
		component = "HzCommandPalette",
		w = 600,
		h = 588,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				items = "start",
				HzCommandPalette { query = "" },
			}
		end,
	},
	{
		id = "command-palette-query",
		component = "HzCommandPalette",
		w = 600,
		h = 400,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				items = "start",
				HzCommandPalette { query = "rate" },
			}
		end,
	},
}
