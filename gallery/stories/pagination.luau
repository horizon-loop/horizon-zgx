-- HzPagination: page 3 of 12 (the gap after), 6 of 12 (gaps on both sides)
-- and 2 of 5 (every page). Web reference: tools/references/web_inputs.tsx
-- `pagination`.

local horizon = require("@horizon")
local HzPagination = horizon.HzPagination

return {
	{
		id = "pagination",
		component = "HzPagination",
		w = 420,
		h = 154,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				items = "start",
				HzPagination { page = 3, page_count = 12 },
				HzPagination { page = 6, page_count = 12 },
				HzPagination { page = 2, page_count = 5 },
			}
		end,
	},
}
