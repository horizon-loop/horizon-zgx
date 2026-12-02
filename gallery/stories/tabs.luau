-- HzTabs: pill and underline, both sizes, closable editor tabs. Web
-- references: tools/references/stories.tsx (`tabs-*`, Navigation: Tabs).

local horizon = require("@horizon")

local DEMO = {
	{ value = "overview", label = "Overview" },
	{ value = "changes", label = "Changes", count = 12 },
	{ value = "checks", label = "Checks" },
	{ value = "files", label = "Files" },
}

return {
	{
		id = "tabs-pill",
		component = "HzTabs",
		w = 400,
		h = 106,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				horizon.HzTabs {
					items = DEMO,
					selection = "changes",
					label = "Run",
					horizon.HzTabPanel { value = "overview", text = "Overview of the current run." },
					horizon.HzTabPanel { value = "changes", text = "12 files changed in this run." },
				},
			}
		end,
	},
	{
		id = "tabs-underline",
		component = "HzTabs",
		w = 400,
		h = 108,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				horizon.HzTabs {
					items = {
						{ value = "agents", label = "Agents", icon = "bot" },
						{ value = "runs", label = "Runs", icon = "play", count = 4 },
						{ value = "evals", label = "Evals", icon = "test" },
					},
					selection = "runs",
					variant = "underline",
					label = "Workspace",
					horizon.HzTabPanel { value = "runs", text = "Four runs in the last hour." },
				},
			}
		end,
	},
	{
		id = "tabs-sizes",
		component = "HzTabs",
		w = 400,
		h = 118,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.16",
				horizon.HzTabs { items = DEMO, selection = "overview", size = "sm", label = "Run" },
				horizon.HzTabs { items = DEMO, selection = "checks", size = "sm", variant = "underline", label = "Run" },
			}
		end,
	},
	{
		id = "tabs-closable",
		component = "HzTabs",
		w = 420,
		h = 72,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				horizon.HzTabs {
					items = {
						{ value = "invoice", label = "InvoiceService.kt", icon = "fileCode", is_closable = true },
						{ value = "rates", label = "RateTable.kt", icon = "fileCode", is_closable = true },
						{ value = "config", label = "build.config", icon = "filePlain", is_disabled = true },
					},
					selection = "invoice",
					variant = "underline",
					size = "sm",
					label = "Open files",
				},
			}
		end,
	},
}
