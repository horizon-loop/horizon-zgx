-- HzEmptyState: horizon-ui's demo (md, an inbox tile, a primary action) and
-- a small one without actions. Web reference: tools/references/stories.tsx
-- `empty-state`, `empty-state-sm`.

local horizon = require("@horizon")

return {
	{
		id = "empty-state",
		component = "HzEmptyState",
		w = 400,
		h = 260,
		bg = "$horizon.color.surface",
		build = function(): Node
			return horizon.HzEmptyState {
				icon = "inbox",
				title = "No problems found",
				description = "Run checks to analyze the project.",
				actions = horizon.HzButton { title = "Run checks", variant = "primary" },
			}
		end,
	},
	{
		id = "empty-state-sm",
		component = "HzEmptyState",
		w = 320,
		h = 168,
		bg = "$horizon.color.surface",
		build = function(): Node
			return horizon.HzEmptyState {
				size = "sm",
				icon = "search",
				title = "No results",
				description = "Nothing matches “deploy”. Try another search.",
			}
		end,
	},
}
