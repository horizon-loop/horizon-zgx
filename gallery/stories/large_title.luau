-- HzLargeTitle with a subtitle. Web reference: tools/references/stories.tsx
-- `large-title`.

local horizon = require("@horizon")

return {
	{
		id = "large-title",
		component = "HzLargeTitle",
		w = 400,
		h = 104,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.24",
				horizon.HzLargeTitle { title = "Projects", subtitle = "4 running · 12 this week" },
			}
		end,
	},
}
