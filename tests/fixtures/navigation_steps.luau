-- HzAccordion, HzStepper and HzProgressSteps with states the test reads and
-- writes (tests/navigation_steps.test.luau): `open_multi` and `open_single`
-- (open values), `step` (the stepper's current step) and `finished`, `build`
-- (the keyed progress steps).

local horizon = require("@horizon")
horizon.HzTheme.setup()

local open_multi = ui.state("open_multi", { "a" })
local open_single = ui.state("open_single", { "x" })
local step = ui.state("step", 1)
local finished = ui.state("finished", 0)
local build = ui.state("build", {
	{ id = "deps", label = "Resolve dependencies", status = "done" },
	{ id = "compile", label = "Compile", status = "active" },
	{ id = "test", label = "Run tests", status = "pending" },
})

return ui.column {
	w = 520,
	p = "$horizon.space.20",
	gap = "$horizon.space.16",
	ui.column {
		id = "multi",
		horizon.HzAccordion {
			value = open_multi,
			items = {
				{ value = "a", title = "Alpha", content = "Alpha body" },
				{ value = "b", title = "Beta", content = "Beta body", meta = "2" },
				{ value = "c", title = "Gamma", content = "Gamma body", icon = "gear" },
			},
		},
	},
	ui.column {
		id = "single",
		horizon.HzAccordion {
			type = "single",
			variant = "card",
			value = open_single,
			items = {
				{ value = "x", title = "Xray", content = "Xray body" },
				{ value = "y", title = "Yankee", content = "Yankee body" },
			},
		},
	},
	ui.column {
		id = "wizard",
		horizon.HzStepper {
			current = step,
			on_finish = function()
				finished:add()
			end,
			steps = {
				{ id = "one", label = "One", description = "First" },
				{ id = "two", label = "Two" },
				{ id = "three", label = "Three" },
			},
			ui.text { "Body one" },
			ui.text { "Body two" },
		},
	},
	ui.column {
		id = "build",
		horizon.HzProgressSteps { steps = build },
	},
}
