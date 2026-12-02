-- HzPermissionPrompt: horizon-ui's demo prompt pending (medium risk, the AI
-- ring) and a decided one as its receipt. Web reference:
-- tools/references/stories.tsx `permission-prompt`.

local horizon = require("@horizon")
local demo = require("@self/agent_demo")

return {
	{
		id = "permission-prompt",
		component = "HzPermissionPrompt",
		w = 560,
		h = 336,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				gap = "$horizon.space.16",
				horizon.HzPermissionPrompt { action = demo.ACTION, description = demo.ACTION_DESCRIPTION },
				horizon.HzPermissionPrompt {
					action = demo.ACTION,
					description = demo.ACTION_DESCRIPTION,
					decided = "allow-once",
				},
			}
		end,
	},
}
