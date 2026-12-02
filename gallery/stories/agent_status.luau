-- HzAgentStatus: the full row in four states (acting, waiting, error,
-- done) and two compact rows. Web reference: tools/references/stories.tsx
-- `agent-status`.

local horizon = require("@horizon")
local HzAgentStatus = horizon.HzAgentStatus

return {
	{
		id = "agent-status",
		component = "HzAgentStatus",
		w = 480,
		h = 312,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				gap = "$horizon.space.16",
				HzAgentStatus {
					name = "Apollo",
					state = "acting",
					detail = "Editing InvoiceService.kt",
					elapsed_milliseconds = 84000,
					model = "apollo-deep",
				},
				HzAgentStatus { name = "Apollo", state = "waiting", detail = "Needs approval to run tests" },
				HzAgentStatus { name = "Apollo", state = "error", detail = "Rate limited", model = "apollo-deep" },
				HzAgentStatus { name = "Apollo", state = "done", elapsed_milliseconds = 312000 },
				HzAgentStatus { name = "Apollo", state = "thinking", detail = "Reading RateTable.kt", compact = true },
				HzAgentStatus { name = "Apollo", state = "idle", elapsed_milliseconds = 5000, compact = true },
			}
		end,
	},
}
