-- HzContextTray: the web's demo context, three cards in a row (the first
-- pinned) and all five in the grid. Web reference:
-- tools/references/web_overlays.tsx `context-tray`, `context-tray-grid`.

local horizon = require("@horizon")
local HzContextTray = horizon.HzContextTray

-- ai/fixtures.ts DEMO_CONTEXT.
local CONTEXT = {
	{ id = "c1", kind = "file", label = "RateTable.kt", detail = "billing/", tokens = 1200, file_kind = "kotlin", pinned = true },
	{ id = "c2", kind = "selection", label = "InvoiceService.kt:41-52", detail = "12 lines", tokens = 340, file_kind = "kotlin" },
	{ id = "c3", kind = "symbol", label = "RateTable.lookup", detail = "function", tokens = 90 },
	{ id = "c4", kind = "url", label = "Rate table notes", detail = "docs.example.com", tokens = 2100 },
	{ id = "c5", kind = "terminal", label = "Last test run", detail = "InvoiceServiceTest, 1 failed", tokens = 620 },
}

return {
	{
		id = "context-tray",
		component = "HzContextTray",
		w = 680,
		h = 110,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				HzContextTray { items = { CONTEXT[1], CONTEXT[2], CONTEXT[3] } },
			}
		end,
	},
	{
		id = "context-tray-grid",
		component = "HzContextTray",
		w = 680,
		h = 180,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				HzContextTray { items = CONTEXT, layout = "grid" },
			}
		end,
	},
}
