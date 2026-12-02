-- HzTag in each native tone, two with the dot. Web reference (Badge soft):
-- tools/references/stories.tsx `tag`.

local horizon = require("@horizon")
local HzTag = horizon.HzTag

return {
	{
		id = "tag",
		component = "HzTag",
		w = 520,
		h = 62,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.8",
				items = "center",
				HzTag { text = "Draft" },
				HzTag { text = "Passing", tone = "ok", dot = true },
				HzTag { text = "Failed", tone = "risk", dot = true },
				HzTag { text = "Flaky", tone = "warn" },
				HzTag { text = "New", tone = "accent" },
				HzTag { text = "Suggested", tone = "ai" },
				HzTag { text = "Queued", tone = "info" },
			}
		end,
	},
}
