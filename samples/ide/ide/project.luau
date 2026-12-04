-- The project the IDE opens: kotlin-service, the story horizonui.dev's hero
-- tells (horizon-ui playground/src/screens/AdeScreen.tsx). Apollo is moving
-- the rate lookup in InvoiceService.post() onto RateTable; its two hunks
-- wait in Review changes. The files are in memory: nothing touches the disk.

local horizon = require("@horizon")

export type File = { id: string, path: string, name: string, language: string, text: string }

local M = {}

local function lines(list: { string }): string
	return table.concat(list, "\n") .. "\n"
end

M.NAME = "kotlin-service"
M.BRANCH = "feature/rate-table"

M.FILES = {
	{
		id = "invoice",
		path = "billing/service/InvoiceService.kt",
		language = "kotlin",
		text = lines {
			"package billing.service",
			"",
			"class InvoiceService(private val rateTable: RateTable) {",
			"    fun post(invoice: Invoice): Receipt {",
			"        val rate = rates[invoice.currency]",
			"        val total = invoice.lines.sumOf { it.minor } * rate",
			"        return ledger.record(invoice.id, total)",
			"    }",
			"",
			"    fun refund(receipt: Receipt) = ledger.reverse(receipt)",
			"}",
		},
	},
	{
		id = "rates",
		path = "billing/service/RateTable.kt",
		language = "kotlin",
		text = lines {
			"package billing.service",
			"",
			"/** Exchange rates per currency, refreshed hourly from the treasury feed. */",
			"class RateTable(private val feed: RateFeed) {",
			"    private val cache = mutableMapOf<Currency, Rate>()",
			"",
			"    fun lookup(currency: Currency): Rate? =",
			"        cache.getOrPut(currency) { feed.latest(currency) ?: return null }",
			"",
			"    fun refresh() {",
			"        cache.clear()",
			"    }",
			"}",
		},
	},
	{
		id = "test",
		path = "billing/test/InvoiceServiceTest.kt",
		language = "kotlin",
		text = lines {
			"package billing.service",
			"",
			"import kotlin.test.Test",
			"import kotlin.test.assertEquals",
			"import kotlin.test.assertFailsWith",
			"",
			"class InvoiceServiceTest {",
			"    private val feed = FakeRateFeed(",
			"        \"EUR\" to 1.08,",
			"        \"GBP\" to 1.27,",
			"    )",
			"    private val service = InvoiceService(RateTable(feed))",
			"",
			"    private fun invoiceIn(currency: String) = Invoice(",
			"        id = \"inv-1\",",
			"        currency = Currency(currency),",
			"        lines = listOf(Line(minor = 1200), Line(minor = 300)),",
			"    )",
			"",
			"    @Test fun `posts a converted line item`() {",
			"        val receipt = service.post(invoiceIn(\"EUR\"))",
			"        assertEquals(1620, receipt.total)",
			"    }",
			"",
			"    @Test fun `refund reverses the ledger entry`() {",
			"        val receipt = service.post(invoiceIn(\"GBP\"))",
			"        service.refund(receipt)",
			"        assertEquals(0, ledger.balance)",
			"    }",
			"",
			"    @Test fun `rounds half up`() { /* ... */ }",
			"}",
		},
	},
	{
		id = "rates-json",
		path = "billing/rates.json",
		language = "json",
		text = lines {
			"{",
			"  \"base\": \"USD\",",
			"  \"updated\": \"2026-12-04T09:00:00Z\",",
			"  \"rates\": {",
			"    \"EUR\": 1.08,",
			"    \"GBP\": 1.27,",
			"    \"JPY\": 0.0067",
			"  }",
			"}",
		},
	},
	{
		id = "gradle",
		path = "build.gradle.kts",
		language = "kotlin",
		text = lines {
			"plugins {",
			"    kotlin(\"jvm\") version \"2.1.0\"",
			"}",
			"",
			"dependencies {",
			"    testImplementation(kotlin(\"test\"))",
			"}",
			"",
			"tasks.test {",
			"    useJUnitPlatform()",
			"}",
		},
	},
	{
		id = "readme",
		path = "README.md",
		language = "plain",
		text = lines {
			"# kotlin-service",
			"",
			"Billing for the storefront: invoices, receipts and refunds.",
			"",
			"- `./build test` runs the tests",
			"- Rates come from the treasury feed through RateTable",
		},
	},
} :: { File }

M.BY_ID = {} :: { [string]: File }
for _, f in M.FILES do
	f.name = string.match(f.path, "[^/]+$") or f.path
	M.BY_ID[f.id] = f
end

-- The file tree (HzTree nodes): folders first, as a project view lists them.
local function file(id: string): { [string]: any }
	local f = M.BY_ID[id]
	return { id = id, label = f.name, kind = horizon.HzFileIcon.kind_from_name(f.name) }
end
M.TREE = {
	{
		id = "dir:billing",
		label = "billing",
		kind = "folder",
		children = {
			{
				id = "dir:billing/service",
				label = "service",
				kind = "folder",
				children = { file("invoice"), file("rates") },
			},
			{ id = "dir:billing/test", label = "test", kind = "folder", children = { file("test") } },
			file("rates-json"),
		},
	},
	file("gradle"),
	file("readme"),
}
M.EXPANDED = { ["dir:billing"] = true, ["dir:billing/service"] = true, ["dir:billing/test"] = true }

-- The run's first output (AdeScreen TERMINAL's), before anything has run here.
M.TERMINAL = {
	{ text = "./build test --only InvoiceServiceTest", is_prompt = true },
	{ text = "Compiling 14 sources", tone = "muted" },
	{ text = "✓ InvoiceServiceTest › posts a converted line item  (42 ms)", tone = "success" },
	{ text = "✓ InvoiceServiceTest › refund reverses the ledger entry  (11 ms)", tone = "success" },
	{ text = "✓ InvoiceServiceTest › rounds half up  (18 ms)", tone = "success" },
	{ text = "3 checks · 3 ok", tone = "info" },
}

-- Apollo's change, as Review changes shows it (AdeScreen DIFF): each hunk's
-- lines are context (no `diff`), removed or added.
local function hunk(id: string, old: number, new: number, scope: string, rows: { { string } }): { [string]: any }
	local out, before, after = {}, 0, 0
	for _, r in rows do
		local diff, text = r[1], r[2]
		table.insert(out, { text = text, diff = if diff == "" then nil else diff })
		if diff ~= "add" then
			before += 1
		end
		if diff ~= "remove" then
			after += 1
		end
	end
	return { id = id, header = `@@ -{old},{before} +{new},{after} @@ {scope}`, lines = out, status = "pending" }
end
local function diff_file(id: string, hunks: { { [string]: any } }): { [string]: any }
	local added, removed = 0, 0
	for _, h in hunks do
		for _, l in h.lines do
			if l.diff == "add" then
				added += 1
			elseif l.diff == "remove" then
				removed += 1
			end
		end
	end
	return { id = id, path = M.BY_ID[id].path, language = "kotlin", added = added, removed = removed, hunks = hunks }
end
M.DIFF = {
	diff_file("invoice", {
		hunk("h1", 4, 4, "class InvoiceService", {
			{ "", "    fun post(invoice: Invoice): Receipt {" },
			{ "remove", "        val rate = rates[invoice.currency]" },
			{ "add", "        val rate = rateTable.lookup(invoice.currency)" },
			{ "add", "            ?: throw MissingRateException(invoice.currency)" },
			{ "", "        val total = invoice.lines.sumOf { it.minor } * rate" },
		}),
	}),
	diff_file("test", {
		hunk("h2", 31, 31, "class InvoiceServiceTest", {
			{ "", "    @Test fun `rounds half up`() { /* ... */ }" },
			{ "add", "" },
			{ "add", "    @Test fun `missing rate throws MissingRateException`() {" },
			{ "add", '        assertFailsWith<MissingRateException> { service.post(invoiceIn("XTS")) }' },
			{ "add", "    }" },
		}),
	}),
}

-- A hunk applied to `text`: its context and removed lines replaced by its
-- context and added lines. Nil when the text no longer holds them (edited
-- since Apollo read it).
function M.apply_hunk(text: string, h: { lines: { { text: string, diff: string? } } }): string?
	local before, after = {}, {}
	for _, l in h.lines do
		if l.diff ~= "add" then
			table.insert(before, l.text)
		end
		if l.diff ~= "remove" then
			table.insert(after, l.text)
		end
	end
	local from = table.concat(before, "\n") .. "\n"
	local at, stop = string.find(text, from, 1, true)
	if not at or not stop then
		return nil
	end
	return string.sub(text, 1, at - 1) .. table.concat(after, "\n") .. "\n" .. string.sub(text, stop + 1)
end

return M
