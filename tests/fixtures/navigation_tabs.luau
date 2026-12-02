-- HzTabs with states a test reads and writes: what
-- tests/navigation_tabs.test.luau measures and drives.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local tab = ui.state("tab", "changes")
local closed = ui.state("closed", "")

return ui.column {
	p = "$horizon.space.20",
	gap = "$horizon.space.16",
	items = "start",
	horizon.HzTabs {
		id = "tabs",
		items = {
			{ value = "overview", label = "Overview" },
			{ value = "changes", label = "Changes", count = 12 },
			{ value = "checks", label = "Checks", is_disabled = true },
			{ value = "files", label = "Files", is_closable = true },
		},
		selection = tab,
		label = "Run",
		on_close = function(value: string)
			closed:set(value)
		end,
		horizon.HzTabPanel { value = "overview", text = "Overview panel" },
		horizon.HzTabPanel { value = "changes", text = "Changes panel" },
		horizon.HzTabPanel { value = "files", text = "Files panel" },
	},
	horizon.HzTabs {
		id = "small",
		items = { { value = "a", label = "Alpha" }, { value = "b", label = "Beta" } },
		size = "sm",
		variant = "underline",
	},
}
