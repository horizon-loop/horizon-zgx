-- HzTokenUsage: horizon-ui's demo card (cost, the budget row and bar,
-- input / output / cached, the 14-day trend). Web reference:
-- tools/references/stories.tsx `token-usage`.

local horizon = require("@horizon")
local demo = require("@self/agent_demo")

return {
	{
		id = "token-usage",
		component = "HzTokenUsage",
		w = 416,
		h = 340,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				horizon.HzTokenUsage {
					input = 1240000,
					output = 182000,
					cached = 640000,
					cost = 18.42,
					period = "Today",
					history = demo.TOKEN_HISTORY,
					budget = 50,
				},
			}
		end,
	},
}
