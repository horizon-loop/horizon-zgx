-- The review stories' data: horizon-ui's demo fixtures
-- (src/components/ai/fixtures.ts DEMO_DIFF, DEMO_FLOW, DEMO_INSIGHTS), as
-- the web references take them.

local M = {}

local function kt(text: string): any
	return { text = text }
end
local function add(text: string): any
	return { text = text, diff = "add" }
end
local function del(text: string): any
	return { text = text, diff = "remove" }
end

-- The InvoiceService to RateTable refactor: 2 files, 3 hunks.
function M.diff(): { any }
	return {
		{
			path = "billing/InvoiceService.kt",
			kind = "kotlin",
			hunks = {
				{
					id = "h1",
					header = "@@ -10,6 +10,5 @@ class InvoiceService",
					lines = {
						kt("class InvoiceService("),
						kt("    private val ledger: Ledger,"),
						del("    private val rates: Map<Currency, Rate>,"),
						del("    private val defaultRate: Rate = Rate.ONE,"),
						add("    private val rateTable: RateTable,"),
						kt(") {"),
						kt("    private val log = Logger.get<InvoiceService>()"),
					},
				},
				{
					id = "h2",
					header = "@@ -41,6 +40,8 @@ fun post",
					lines = {
						kt("    fun post(invoice: Invoice): Receipt {"),
						del("        val rate = rates[invoice.currency] ?: defaultRate"),
						add("        val rate = rateTable.lookup(invoice.currency)"),
						add("            ?: throw MissingRateException(invoice.currency)"),
						kt("        val amount = invoice.total.convert(rate)"),
						del("        ledger.record(invoice, amount)"),
						del("        return Receipt(invoice.id, amount)"),
						add("        val entry = ledger.record(invoice, amount)"),
						add('        log.info("posted " + invoice.id + " at " + rate.value)'),
						add("        return Receipt(invoice.id, entry.amount)"),
						kt("    }"),
					},
				},
			},
		},
		{
			path = "billing/RateTable.kt",
			kind = "kotlin",
			hunks = {
				{
					id = "h3",
					header = "@@ -4,6 +4,16 @@ class RateTable",
					lines = {
						kt("    private val cache = HashMap<Currency, Rate>()"),
						kt(""),
						kt("    fun lookup(currency: Currency): Rate? {"),
						del("        return cache[currency]"),
						del("    }"),
						add("        cache[currency]?.let { return it }"),
						add("        val rate = source.fetch(currency) ?: return null"),
						add("        cache[currency] = rate"),
						add("        return rate"),
						add("    }"),
						add(""),
						add("    /** Rate for the pair, or throws when none is published. */"),
						add("    fun require(currency: Currency): Rate ="),
						add("        lookup(currency) ?: throw MissingRateException(currency)"),
						add(""),
						add("    /** Drops every cached rate, used when the feed reconnects. */"),
						add("    fun clear() = cache.clear()"),
						kt("}"),
					},
				},
			},
		},
	}
end

M.flow = {
	nodes = {
		{ id = "pr", label = "PR opened", kind = "trigger", status = "done", detail = "billing/rate-table" },
		{ id = "review", label = "Review agent", kind = "agent", status = "running", detail = "Reading 6 files" },
		{ id = "tests", label = "Tests pass?", kind = "condition", status = "idle", detail = "Billing tests" },
		{ id = "merge", label = "Merge", kind = "output", status = "idle", detail = "Squash into main" },
		{ id = "changes", label = "Request changes", kind = "output", status = "idle", detail = "Comment on PR" },
	},
	edges = {
		{ from = "pr", to = "review" },
		{ from = "review", to = "tests" },
		{ from = "tests", to = "merge", label = "yes" },
		{ from = "tests", to = "changes", label = "no" },
	},
}

M.insights = {
	{
		id = "flaky",
		title = "Test flakiness",
		value = "2.1%",
		delta = -18.4,
		tone = "success",
		series = { 4.2, 4.0, 3.8, 3.9, 3.4, 3.1, 2.9, 2.6, 2.4, 2.2, 2.1 },
		body = "Down since the fake clock landed in billing.",
	},
	{
		id = "build",
		title = "Build time",
		value = "6m 12s",
		delta = 4.3,
		tone = "warning",
		series = { 5.4, 5.5, 5.5, 5.7, 5.6, 5.9, 6.0, 5.9, 6.1, 6.2 },
		body = "Cache misses on the shared module.",
	},
	{
		id = "success",
		title = "Agent success rate",
		value = "87%",
		delta = 5.2,
		tone = "success",
		series = { 78, 80, 79, 82, 83, 85, 84, 86, 87 },
		body = "Tasks merged without human edits.",
	},
	{
		id = "review",
		title = "Review turnaround",
		value = "3h 40m",
		delta = -9.1,
		tone = "success",
		series = { 6.1, 5.8, 5.2, 4.9, 4.6, 4.1, 3.9, 3.7 },
		body = "Median time to first review.",
	},
	{
		id = "tokens",
		title = "Token spend",
		value = "1.42M",
		delta = 12.6,
		tone = "warning",
		series = { 820, 940, 760, 1100, 1240, 980, 1180, 1320, 1420 },
		body = "Mostly long-context refactors.",
	},
	{
		id = "incidents",
		title = "Open incidents",
		value = "2",
		delta = 0,
		tone = "neutral",
		series = { 3, 3, 2, 4, 3, 2, 2, 2 },
		body = "Both are in the billing export.",
	},
}

return M
