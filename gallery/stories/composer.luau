-- HzComposer: the pill and the rounded composer at rest, empty. Web
-- reference: tools/references/stories.tsx `prompt-composer`.

local horizon = require("@horizon")
local HzComposer = horizon.HzComposer

local PLACEHOLDER = "Ask Apollo to change code, explain, or run a task…"

return {
	{
		id = "prompt-composer",
		component = "HzComposer",
		w = 480,
		h = 220,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				gap = "$horizon.space.16",
				HzComposer { placeholder = PLACEHOLDER },
				HzComposer { placeholder = PLACEHOLDER, variant = "rounded" },
			}
		end,
	},
}
