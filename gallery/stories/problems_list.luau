-- HzProblemsList: the web's demo problems (shell/fixtures.ts
-- DEMO_PROBLEMS), grouped by file and flat. Web references:
-- tools/references/stories.tsx `problems-list`, `problems-list-flat`.

local horizon = require("@horizon")
local HzProblemsList = horizon.HzProblemsList

local PROBLEMS = {
	{ id = "p1", severity = "error", message = "Cannot find 'lookup' in RateTable", file = "InvoiceService.kt", line = 9, column = 26, source = "compiler", quick_fix = "Import RateTable.lookup" },
	{ id = "p2", severity = "error", message = "Type mismatch: expected Money, found Long", file = "InvoiceService.kt", line = 11, column = 17, source = "compiler" },
	{ id = "p3", severity = "warning", message = "Variable 'amount' is used only once", file = "InvoiceService.kt", line = 11, column = 13, source = "lint", quick_fix = "Use the value directly" },
	{ id = "p4", severity = "warning", message = "Missing @param for 'currency' in the doc comment", file = "InvoiceService.kt", line = 7, column = 5, source = "lint" },
	{ id = "p5", severity = "error", message = "Unexpected token in JSON at line 14", file = "rates.json", line = 14, column = 5, source = "schema" },
	{ id = "p6", severity = "warning", message = 'Duplicate key "EUR"', file = "rates.json", line = 9, column = 5, source = "schema" },
	{ id = "p7", severity = "warning", message = "Function 'refresh' is too long (62 lines)", file = "RateTable.kt", line = 31, column = 5, source = "lint", quick_fix = "Split into smaller functions" },
}

return {
	{
		id = "problems-list",
		component = "HzProblemsList",
		w = 560,
		h = 320,
		bg = "$horizon.color.surface",
		build = function(): Node
			return HzProblemsList { problems = PROBLEMS }
		end,
	},
	{
		id = "problems-list-flat",
		component = "HzProblemsList",
		w = 640,
		h = 240,
		bg = "$horizon.color.surface",
		build = function(): Node
			return HzProblemsList { problems = PROBLEMS, group_by_file = false }
		end,
	},
}
