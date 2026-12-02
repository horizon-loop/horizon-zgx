-- HzStepper: horizon-ui's demo steps on the second, no children (the card
-- shows the step's description). Web reference: tools/references/stories.tsx
-- `stepper`.

local horizon = require("@horizon")

return {
	{
		id = "stepper",
		component = "HzStepper",
		w = 600,
		h = 220,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				horizon.HzStepper {
					current = 2,
					steps = {
						{ id = "repo", label = "Connect repository", description = "Pick where the code lives" },
						{ id = "agent", label = "Configure agent", description = "Model and instructions" },
						{ id = "permissions", label = "Review permissions", description = "What Apollo may touch" },
						{ id = "launch", label = "Launch", description = "Start the first run" },
					},
				},
			}
		end,
	},
}
