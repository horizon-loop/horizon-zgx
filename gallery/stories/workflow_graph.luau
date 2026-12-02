-- HzWorkflowGraph: horizon-ui's DEMO_FLOW top to bottom (a done trigger, a
-- running agent, a condition branching to two outputs). Shot under reduced
-- motion, as the web reference is: the running node's incoming dashes are
-- still. Web reference: tools/references/stories.tsx `workflow-graph`.

local horizon = require("@horizon")
local data = require("./review_data")
local HzWorkflowGraph = horizon.HzWorkflowGraph

return {
	{
		id = "workflow-graph",
		component = "HzWorkflowGraph",
		w = 540,
		h = 524,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				HzWorkflowGraph { nodes = data.flow.nodes, edges = data.flow.edges },
			}
		end,
	},
}
