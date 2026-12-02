-- The inputs with states a test reads and writes: what
-- tests/inputs.test.luau measures and drives.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local agree = ui.state("agree", false)
local mixed = ui.state("mixed", "indeterminate")
local strategy = ui.state("strategy", 1)
local temperature = ui.state("temperature", 0.7)
local budget = ui.state("budget", { 20, 80 })
local query = ui.state("query", "")
local opened = ui.state("opened", "none")
local notes = ui.state("notes", "")
local count = ui.state("count", 4)
local tags = ui.state("tags", { "frontend" })
local files = ui.state("files", 0)
local changes = ui.state("changes", "")
local resets = ui.state("resets", 0)
local clicks = ui.state("clicks", 0)

-- Five columns: the test window is 1200×240 (zgx.json).
local function column(children: { Node }): Node
	local c: { [any]: any } = { w = 220, gap = "$horizon.space.8" }
	for _, child in children do
		table.insert(c, child)
	end
	return ui.column(c)
end

return ui.row {
	p = "$horizon.space.8",
	gap = "$horizon.space.8",
	items = "start",
	column {
		horizon.HzCheckbox { id = "agree", title = "I agree", is_on = agree },
		horizon.HzCheckbox { id = "mixed", title = "Select all", checked = mixed },
		horizon.HzCheckbox { id = "off", title = "Locked", checked = "checked", disabled = true },
		horizon.HzRadioGroup {
			id = "strategy",
			label = "Strategy",
			selection = strategy,
			options = { "Merge", "Rebase", { label = "Squash", disabled = true } },
		},
	},
	column {
		horizon.HzSlider { id = "temperature", value = temperature, label = "Temperature" },
		horizon.HzSlider { id = "budget", values = budget, min = 0, max = 100, step = 1, label = "Budget" },
		horizon.HzSearchField { id = "search", text = query, shortcut = { "⌘", "K" } },
		horizon.HzSearchField {
			id = "open",
			placeholder = "Go to file",
			on_open = function(q: string)
				opened:set(q)
			end,
		},
		horizon.HzLink {
			id = "link",
			label = "Docs",
			action = function()
				clicks:add()
			end,
		},
	},
	column {
		horizon.HzTextArea { id = "notes", placeholder = "Notes", text = notes },
		horizon.HzNumberField { id = "count", value = count, min = 0, max = 5, label = "Count" },
		horizon.HzTagInput { id = "tags", value = tags, max = 3, suggestions = { "backend", "infra" } },
	},
	column {
		horizon.HzFormField {
			id = "form",
			label = "Branch",
			message = "Taken",
			validation = "error",
			horizon.HzField { id = "branch", placeholder = "name", text = "" },
		},
		horizon.HzFileDrop {
			id = "drop",
			title = "Drop files",
			multiple = true,
			on_files = function(list: { any })
				files:set(#list)
			end,
		},
	},
	column {
		horizon.HzParameterPanel {
			id = "panel",
			title = "Generation",
			fields = { { id = "temp", label = "Temp", min = 0, max = 2, step = 0.1, value = 1 } },
			options = { { id = "stream", label = "Stream", is_on = true } },
			on_change = function(id: string, v: any)
				changes:set(`{id}={v}`)
			end,
			on_reset = function()
				resets:add()
			end,
		},
	},
}
