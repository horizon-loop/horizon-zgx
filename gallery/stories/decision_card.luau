-- HzDecisionCard: horizon-ui's demo decision (the recommended row picked and
-- open) and another set with its second option picked. Web references:
-- tools/references/stories.tsx `decision-card`, `decision-card-other`.

local horizon = require("@horizon")
local HzDecisionCard = horizon.HzDecisionCard

-- horizon-ui's demo decisions (components/ai/fixtures.ts DEMO_DECISIONS).
local DEMO = {
	{
		id = "fake-clock",
		title = "Inject a fake clock",
		recommended = true,
		effort = "medium",
		description = "The test waits on the real clock for the retry window. A fake clock removes the race.",
		pros = { "Fixes the cause, not the symptom", "Test runs in milliseconds" },
		cons = { "Touches InvoiceService's constructor" },
	},
	{
		id = "retry",
		title = "Retry up to 3 times",
		effort = "low",
		description = "Wrap the test in a retry rule so one slow run no longer fails the build.",
		pros = { "One-line change" },
		cons = { "Hides the race", "Triples worst-case runtime" },
	},
	{
		id = "integration",
		title = "Rewrite as an integration test",
		effort = "high",
		description = "Run the scenario against a real database and message queue.",
		pros = { "Covers the whole posting path" },
		cons = { "Needs a test container", "Slower CI" },
	},
}

local ROUNDING = {
	{
		id = "bigdecimal",
		title = "Switch to BigDecimal",
		recommended = true,
		effort = "high",
		description = "Store amounts as BigDecimal with HALF_EVEN rounding at the ledger boundary.",
		pros = { "Exact for every currency", "Matches the finance export" },
		cons = { "Touches 14 call sites" },
	},
	{
		id = "cents",
		title = "Keep cents as Long",
		effort = "medium",
		description = "Convert to minor units once in RateTable and keep integer maths everywhere else.",
		pros = { "Fast and simple" },
		cons = { "Breaks for 3-decimal currencies" },
	},
	{
		id = "round",
		title = "Round on display only",
		effort = "low",
		description = "Leave the stored values alone and round in the invoice template.",
		pros = { "No schema change" },
		cons = { "Ledger totals still drift" },
	},
}

return {
	{
		id = "decision-card",
		component = "HzDecisionCard",
		w = 640,
		h = 390,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				HzDecisionCard { title = "How should I fix the flaky test?", options = DEMO, on_confirm = function() end },
			}
		end,
	},
	{
		id = "decision-card-other",
		component = "HzDecisionCard",
		w = 640,
		h = 370,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				HzDecisionCard {
					title = "How should invoice amounts be rounded?",
					options = ROUNDING,
					value = "cents",
					on_confirm = function() end,
				},
			}
		end,
	},
}
