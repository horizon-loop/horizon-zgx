-- horizon-ui's agent demo data (components/ai/fixtures.ts), shared by the
-- chat and agent-state stories; tools/references/stories.tsx passes the
-- same values to the web components. Not a story module.

local M = {}

-- DEMO_ANSWER: a full answer that exercises every Markdown block.
M.ANSWER = table.concat({
	"I moved the rate handling in **InvoiceService.kt** onto `RateTable`. `post()` now fails fast when a rate is missing instead of falling back to 1.0.",
	"",
	"### What changed",
	"",
	"- Removed the inline rate map and the `defaultRate` fallback",
	"- `post()` calls `rateTable.lookup(currency)` and throws `MissingRateException`",
	"- Added a test for the missing-rate path",
	"",
	"```kotlin",
	"fun post(invoice: Invoice): Receipt {",
	"    val rate = rateTable.lookup(invoice.currency)",
	"        ?: throw MissingRateException(invoice.currency)",
	"    return ledger.record(invoice, rate)",
	"}",
	"```",
	"",
	"| File | Change |",
	"|---|---|",
	"| InvoiceService.kt | use RateTable |",
	"| InvoiceServiceTest.kt | missing-rate test |",
	"",
	"> A missing rate used to be silent. Check the ledger export before deploying.",
	"",
	"Details are in the [rate table notes](https://docs.example.com/billing/rate-table).",
}, "\n")

-- DEMO_ANSWER_SOURCES, DEMO_FOLLOW_UPS.
M.SOURCES = {
	{ id = "1", title = "RateTable.kt", url = "https://docs.example.com/billing/rate-table" },
	{ id = "2", title = "InvoiceServiceTest.kt", url = "https://docs.example.com/billing/invoice-service-test" },
}
M.FOLLOW_UPS = { "Run InvoiceServiceTest", "Show the diff", "Update the other call sites" }

-- DEMO_SUGGESTIONS.
M.SUGGESTIONS = {
	"Explain how InvoiceService posts a ledger entry",
	"Add a test for the missing-rate path",
	"Refactor RateTable to cache per currency pair",
	"Find call sites that still use defaultRate",
}

-- DEMO_THOUGHT_STEPS, DEMO_REASONING, DEMO_SOURCES.
M.STEPS = {
	{ id = "read", label = "Reading InvoiceService.kt", detail = "214 lines, one hard-coded rate map", status = "done" },
	{ id = "find", label = "Finding RateTable usages", detail = "3 call sites in billing/", status = "done" },
	{ id = "plan", label = "Planning the edit", detail = "Replace the rate map with RateTable.lookup", status = "active" },
	{ id = "tests", label = "Choosing tests to run", status = "pending" },
}
M.REASONING =
	"InvoiceService.post() builds the rate map inline on every call. RateTable already caches lookups per currency pair, so the map can go. A missing rate should fail fast with a typed error instead of falling back to 1.0, which is what let the March ledger drift."
M.THOUGHT_SOURCES = {
	{ title = "RateTable.kt", url = "https://docs.example.com/billing/rate-table" },
	{ title = "Ledger drift postmortem", url = "https://docs.example.com/postmortems/ledger-drift" },
	{ title = "Currency rounding rules" },
	{ title = "InvoiceServiceTest.kt", url = "https://docs.example.com/billing/invoice-service-test" },
}

-- DEMO_TOOL_CALLS (arguments in the web's order).
M.TOOL_CALLS = {
	{
		id = "t1",
		tool = "read_file",
		title = "Read InvoiceService.kt",
		status = "success",
		duration_ms = 120,
		args = { { key = "path", value = "billing/InvoiceService.kt" }, { key = "lines", value = "1-214" } },
		result = "class InvoiceService(\n    private val ledger: Ledger,\n    private val rateTable: RateTable,\n) {\n    fun post(invoice: Invoice): Receipt {",
		result_kind = "code",
	},
	{
		id = "t2",
		tool = "edit_file",
		title = "Edit InvoiceService.kt",
		status = "success",
		duration_ms = 340,
		args = { { key = "path", value = "billing/InvoiceService.kt" }, { key = "replacements", value = 1 } },
		result = "@@ InvoiceService.kt\n-    val rate = rates[invoice.currency] ?: defaultRate\n+    val rate = rateTable.lookup(invoice.currency)\n+        ?: throw MissingRateException(invoice.currency)",
		result_kind = "diff",
	},
	{
		id = "t3",
		tool = "bash",
		title = "./build test --only InvoiceServiceTest",
		status = "success",
		duration_ms = 4200,
		args = { { key = "command", value = "./build test --only InvoiceServiceTest" }, { key = "cwd", value = "billing/" } },
		result = "InvoiceServiceTest\n  posts a ledger entry ........ ok\n  missing rate throws ......... ok\n2 passed, 0 failed",
	},
}

-- DEMO_MESSAGES.
M.MESSAGES = {
	{
		id = "m1",
		role = "user",
		content = "Refactor InvoiceService to use RateTable and fail fast when a rate is missing.",
		attachments = { { id = "a1", name = "InvoiceService.kt", kind = "kotlin", tokens = 1850 } },
		created_at = "10:42",
	},
	{
		id = "m2",
		role = "assistant",
		model = "Apollo Deep",
		created_at = "10:42",
		thinking = {
			elapsed_ms = 8000,
			steps = {
				{ id = "read", label = "Reading InvoiceService.kt", status = "done" },
				{ id = "find", label = "Finding RateTable usages", status = "done" },
				{ id = "plan", label = "Planning the edit", status = "done" },
			},
		},
		tool_calls = {
			{ id = "t1", tool = "read_file", title = "Read InvoiceService.kt", status = "success", duration_ms = 120 },
			{ id = "t2", tool = "edit_file", title = "Edit InvoiceService.kt", status = "success", duration_ms = 340 },
		},
		content = M.ANSWER,
	},
}

-- DEMO_PLAN.
M.PLAN = {
	{ id = "p1", label = "Read InvoiceService and its call sites", status = "done" },
	{
		id = "p2",
		label = "Replace the inline rate map with RateTable.lookup",
		status = "done",
		detail = "billing/InvoiceService.kt",
	},
	{ id = "p3", label = "Throw MissingRateException when a rate is absent", status = "active", detail = "Editing post()" },
	{ id = "p4", label = "Add a test for the missing-rate path", status = "pending" },
	{ id = "p5", label = "Run InvoiceServiceTest", status = "pending" },
}

-- DEMO_TOKEN_HISTORY.
M.TOKEN_HISTORY = { 820, 940, 760, 1100, 1240, 980, 410, 360, 1180, 1320, 1450, 1210, 1560, 1420 }

-- ContextMeter's DEFAULT_BREAKDOWN (cat-1…4).
M.BREAKDOWN = {
	{ label = "System", tokens = 6000, category = 1 },
	{ label = "Files", tokens = 52000, category = 2 },
	{ label = "Chat", tokens = 22000, category = 3 },
	{ label = "Tools", tokens = 4200, category = 4 },
}

-- PermissionPrompt's DEFAULT_ACTION and its demo description.
M.ACTION = {
	tool = "bash",
	summary = "Run the InvoiceService tests",
	command = "./build test --only InvoiceServiceTest",
	files = { "billing/InvoiceServiceTest.kt" },
	risk = "medium",
}
M.ACTION_DESCRIPTION = "The run checks the InvoiceService change. Nothing is written outside the workspace."

return M
