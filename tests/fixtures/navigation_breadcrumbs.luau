-- HzBreadcrumbs, folded and whole, with crumbs a test clicks: what
-- tests/navigation_tabs.test.luau measures and drives.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local opened = ui.state("opened", "")

local function open(name: string): () -> ()
	return function()
		opened:set(name)
	end
end

return ui.column {
	p = "$horizon.space.20",
	gap = "$horizon.space.16",
	items = "start",
	horizon.HzBreadcrumbs {
		id = "path",
		items = {
			{ label = "kotlin-service", icon = "folder", action = open("root") },
			{ label = "src", action = open("src") },
			{ label = "main", action = open("main") },
			{ label = "kotlin", action = open("kotlin") },
			{ label = "InvoiceService.kt", icon = "fileCode" },
		},
	},
	horizon.HzBreadcrumbs {
		id = "full",
		max_items = 10,
		size = "sm",
		items = {
			{ label = "kotlin-service" },
			{ label = "a-directory-name-far-too-long-to-show-whole-in-a-crumb", action = open("long") },
			{ label = "InvoiceService.kt" },
		},
	},
}
