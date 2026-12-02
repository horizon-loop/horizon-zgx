-- The controls with states a test reads and writes: what
-- tests/controls.test.luau measures and drives.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local clicks = ui.state("clicks", 0)
local wrap = ui.state("wrap", false)
local view = ui.state("view", 1)
local query = ui.state("query", "")
local submitted = ui.state("submitted", "")

local function count()
	clicks:add()
end

return ui.column {
	p = "$horizon.space.20",
	gap = "$horizon.space.8",
	items = "start",
	horizon.HzButton { id = "go", title = "Go", action = count },
	horizon.HzButton { id = "off", title = "Off", disabled = true, action = count },
	horizon.HzButton { id = "busy", title = "Busy", is_loading = true, action = count },
	horizon.HzButton { id = "sm", title = "Small", size = "sm" },
	horizon.HzButton { id = "lg", title = "Large", size = "lg", variant = "primary" },
	horizon.HzIconButton { id = "icon", icon = "gear", label = "Settings", action = count },
	horizon.HzSegmented { id = "seg", options = { "Code", "Split", "Preview" }, selection = view, label = "View" },
	horizon.HzSwitch { id = "wrap", is_on = wrap, title = "Wrap lines" },
	horizon.HzSwitch { id = "small-switch", size = "sm" },
	horizon.HzChip { id = "chip", title = "Failing", count = "3", action = count },
	horizon.HzTag { id = "tag", text = "Passing", tone = "ok", dot = true },
	ui.column {
		w = 240,
		gap = "$horizon.space.8",
		horizon.HzField {
			id = "field",
			placeholder = "Search",
			text = query,
			icon = "search",
			on_submit = function(text: string)
				submitted:set(text)
			end,
		},
		horizon.HzField { id = "pill", placeholder = "Find", shape = "pill", size = "lg" },
	},
}
