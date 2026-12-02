-- HzToolRun and HzToolRunGroup: horizon-ui's three demo calls in a group,
-- opened, the first run opened to its arguments and result; a running and
-- a failed call below. Web reference: tools/references/stories.tsx
-- `tool-run`.

local horizon = require("@horizon")
local demo = require("@self/agent_demo")

return {
	{
		id = "tool-run",
		component = "HzToolRun",
		w = 560,
		h = 520,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				gap = "$horizon.space.16",
				horizon.HzToolRunGroup { calls = demo.TOOL_CALLS, default_open = true },
				horizon.HzToolRun { call = demo.TOOL_CALLS[1], default_open = true },
				horizon.HzToolRunGroup {
					calls = {
						{ id = "r1", tool = "search", title = "Search for defaultRate", status = "running" },
						{ id = "r2", tool = "web", title = "Fetch currency table", status = "error", duration_ms = 1800 },
					},
					default_open = false,
				},
			}
		end,
	},
}
