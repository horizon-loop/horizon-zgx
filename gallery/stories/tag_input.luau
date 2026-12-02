-- HzTagInput: two tags, enough to wrap, and empty (its placeholder). Web
-- reference (TagInput): tools/references/stories.tsx `tag-input`.

local horizon = require("@horizon")
local HzTagInput = horizon.HzTagInput

return {
	{
		id = "tag-input",
		component = "HzTagInput",
		w = 360,
		h = 186,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				HzTagInput { value = { "frontend", "urgent" } },
				HzTagInput { value = { "backend", "infra", "docs", "bug", "feature", "design" } },
				HzTagInput { value = {}, placeholder = "Add reviewers…" },
			}
		end,
	},
}
