-- HzInsightCarousel: horizon-ui's DEMO_INSIGHTS three a page, on its first
-- page (Previous off). Web reference: tools/references/stories.tsx
-- `insight-carousel`.

local horizon = require("@horizon")
local data = require("./review_data")
local HzInsightCarousel = horizon.HzInsightCarousel

return {
	{
		id = "insight-carousel",
		component = "HzInsightCarousel",
		w = 860,
		h = 240,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				HzInsightCarousel { insights = data.insights },
			}
		end,
	},
}
