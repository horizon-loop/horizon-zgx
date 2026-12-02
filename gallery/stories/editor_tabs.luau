-- HzEditorTabs: the web demo's four files (a dirty one selected, a plain
-- one, an italic preview tab, a pinned one), closable. Web reference:
-- tools/references/stories.tsx `editor-tabs`.

local horizon = require("@horizon")
local HzEditorTabs = horizon.HzEditorTabs

local TABS = {
	{ id = "invoice", label = "InvoiceService.kt", kind = "kotlin", is_dirty = true },
	{ id = "rates", label = "RateTable.kt", kind = "kotlin" },
	{ id = "json", label = "rates.json", kind = "json", is_preview = true },
	{ id = "readme", label = "README.md", kind = "md", is_pinned = true },
}

return {
	{
		id = "editor-tabs",
		component = "HzEditorTabs",
		w = 680,
		h = 40,
		bg = "$horizon.color.surface",
		build = function(): Node
			return HzEditorTabs { tabs = TABS, on_close = function(_id: string) end }
		end,
	},
}
