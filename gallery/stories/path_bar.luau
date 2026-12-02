-- HzPathBar: the web demo's location, billing › service › InvoiceService ›
-- post(), between its hairlines. Web reference: tools/references/stories.tsx
-- `path-bar`.

local horizon = require("@horizon")
local HzPathBar = horizon.HzPathBar

return {
	{
		id = "path-bar",
		component = "HzPathBar",
		w = 480,
		h = 28,
		bg = "$horizon.color.surface",
		build = function(): Node
			return HzPathBar {
				segments = {
					{ label = "billing", kind = "module" },
					{ label = "service", kind = "folder" },
					{ label = "InvoiceService", kind = "kotlin" },
					{ label = "post()" },
				},
			}
		end,
	},
}
