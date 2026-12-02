-- HzThoughtTrace: the steps body while thinking (done, active, pending), a
-- settled reasoning trace collapsed to four lines, and the search body.
-- Web reference: tools/references/stories.tsx `thought-trace`.

local horizon = require("@horizon")
local demo = require("@self/agent_demo")

return {
	{
		id = "thought-trace",
		component = "HzThoughtTrace",
		w = 560,
		h = 460,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				gap = "$horizon.space.20",
				horizon.HzThoughtTrace { steps = demo.STEPS },
				horizon.HzThoughtTrace {
					variant = "reasoning",
					reasoning = demo.REASONING,
					elapsed_ms = 12000,
					default_collapsed = true,
				},
				horizon.HzThoughtTrace { variant = "search", sources = demo.THOUGHT_SOURCES, elapsed_ms = 3000 },
			}
		end,
	},
}
