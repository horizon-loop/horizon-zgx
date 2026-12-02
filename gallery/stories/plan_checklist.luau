-- HzPlanChecklist: horizon-ui's demo plan as a list (with a nested step,
-- a skipped and a failed one) and as capsules. Web reference:
-- tools/references/stories.tsx `plan-checklist`.

local horizon = require("@horizon")
local demo = require("@self/agent_demo")

local NESTED = {
	{ id = "p1", label = "Read InvoiceService and its call sites", status = "done" },
	{
		id = "p2",
		label = "Replace the inline rate map with RateTable.lookup",
		status = "active",
		detail = "billing/InvoiceService.kt",
		children = {
			{ id = "p2a", label = "Remove defaultRate", status = "done" },
			{ id = "p2b", label = "Keep the legacy map", status = "skipped" },
		},
	},
	{ id = "p3", label = "Run InvoiceServiceTest", status = "failed", detail = "1 test failed" },
	{ id = "p4", label = "Update the other call sites", status = "pending" },
}

return {
	{
		id = "plan-checklist",
		component = "HzPlanChecklist",
		w = 560,
		h = 400,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				gap = "$horizon.space.24",
				horizon.HzPlanChecklist { title = "Plan", items = NESTED },
				horizon.HzPlanChecklist { title = "Plan", items = demo.PLAN, variant = "capsules" },
			}
		end,
	},
}
