-- HzLink: the accent link, muted, external, and a link in a sentence. Web
-- reference (Link): tools/references/stories.tsx `link`.

local horizon = require("@horizon")
local HzLink = horizon.HzLink

return {
	{
		id = "link",
		component = "HzLink",
		w = 520,
		h = 60,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.24",
				items = "center",
				HzLink { label = "Open documentation", href = "https://example.com/docs" },
				HzLink { label = "Status page", href = "https://example.com/status", muted = true },
				HzLink { label = "Release notes", href = "https://example.com/notes", external = true },
			}
		end,
	},
}
