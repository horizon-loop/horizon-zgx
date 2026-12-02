-- HzBlueprint with its bindings as states tests/blueprint.test.luau reads
-- and writes (`step`, `level`, `flow`, `clicked`): the web demo diagram at
-- its demo step, 358 wide (the narrow layout) in a 390 column.

local horizon = require("@horizon")
horizon.HzTheme.setup()
local demo = require("@gallery/blueprint_demo")

local D = demo.DEMO
local step = ui.state("step", 3)
local level = ui.state("level", "")
local flow = ui.state("flow", "render")
local clicked = ui.state("clicked", "")

return ui.column {
	w = 390,
	p = "$horizon.space.16",
	horizon.HzBlueprint {
		title = D.title,
		nodes = D.nodes,
		groups = D.groups,
		edges = D.edges,
		flows = D.flows,
		step = step,
		level = level,
		flow = flow,
		on_node_click = function(id: string)
			clicked:set(id)
		end,
	},
}
