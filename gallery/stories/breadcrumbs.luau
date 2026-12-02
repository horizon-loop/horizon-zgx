-- HzBreadcrumbs: the whole path at both sizes, and the default fold. Web
-- references: tools/references/stories.tsx (`breadcrumbs*`, Navigation: Tabs,
-- Breadcrumbs).

local horizon = require("@horizon")

local function go() end

-- The web's demo path (Breadcrumbs.tsx DEFAULT_ITEMS).
local PATH = {
	{ label = "kotlin-service", icon = "folder", action = go },
	{ label = "src", action = go },
	{ label = "main", action = go },
	{ label = "kotlin", action = go },
	{ label = "InvoiceService.kt", icon = "fileCode" },
}

return {
	{
		id = "breadcrumbs",
		component = "HzBreadcrumbs",
		w = 600,
		h = 100,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				items = "start",
				horizon.HzBreadcrumbs { items = PATH, max_items = 10 },
				horizon.HzBreadcrumbs { items = PATH, max_items = 10, size = "sm" },
			}
		end,
	},
	{
		id = "breadcrumbs-collapsed",
		component = "HzBreadcrumbs",
		w = 500,
		h = 64,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				items = "start",
				horizon.HzBreadcrumbs { items = PATH },
			}
		end,
	},
}
