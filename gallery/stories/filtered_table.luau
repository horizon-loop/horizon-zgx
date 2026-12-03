-- HzFilteredTable: horizon-ui's design previews (FilteredTable.tsx: one
-- chip narrowing eight test runs to the failing two; two chips matching
-- none). Web references: tools/references/web_data.tsx.

local horizon = require("@horizon")

local TONE = { passing = "success", failing = "danger", running = "accent", flaky = "warning" }

local RUNS = {
	{ id = "r1", name = "InvoiceServiceTest", status = "passing", ms = 1240, owner = "Ada Lovelace", updated = "2 min ago" },
	{ id = "r2", name = "PaymentGatewayTest", status = "failing", ms = 3870, owner = "Grace Hopper", updated = "4 min ago" },
	{ id = "r3", name = "LedgerMigrationTest", status = "running", ms = 920, owner = "Alan Turing", updated = "just now" },
	{ id = "r4", name = "AuthTokenRefreshTest", status = "passing", ms = 410, owner = "Edsger Dijkstra", updated = "11 min ago" },
	{ id = "r5", name = "WebhookRetryTest", status = "flaky", ms = 2210, owner = "Barbara Liskov", updated = "18 min ago" },
	{ id = "r6", name = "CurrencyRoundingTest", status = "passing", ms = 160, owner = "Donald Knuth", updated = "26 min ago" },
	{ id = "r7", name = "RateTableTest", status = "failing", ms = 780, owner = "Grace Hopper", updated = "1 h ago" },
	{ id = "r8", name = "ReportExportTest", status = "passing", ms = 5120, owner = "Ada Lovelace", updated = "1 h ago" },
}

-- The preview's columns (its `fmt`: seconds to two places from 1000 ms).
local COLUMNS = {
	{ key = "name", header = "Test", sortable = true, mono = true, min_width = 180 },
	{
		key = "status",
		header = "Status",
		sortable = true,
		width = 110,
		cell = function(r): Node
			return horizon.HzBadge { text = r.status, tone = TONE[r.status] }
		end,
	},
	{
		key = "ms",
		header = "Duration",
		sortable = true,
		align = "right",
		mono = true,
		width = 120,
		text = function(r): string
			return if r.ms >= 1000 then string.format("%.2f s", r.ms / 1000) else `{r.ms} ms`
		end,
	},
	{
		key = "owner",
		header = "Owner",
		sortable = true,
		min_width = 150,
		cell = function(r): Node
			return ui.row {
				min_w = 0,
				items = "center",
				gap = "$horizon.space.8",
				horizon.HzAvatar { name = r.owner, size = 20 }, -- the preview's `size={20}`
				horizon.control.text {
					r.owner,
					literal = true,
					truncate = true,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.base.size",
					line_height = "$horizon.text.base.line",
				},
			}
		end,
	},
	{ key = "updated", header = "Updated", width = 110 },
}

local function pad(child: Node): Node
	return ui.column { w_full = true, p = "$horizon.space.16", child }
end

return {
	{
		id = "filtered-table",
		component = "HzFilteredTable",
		w = 734,
		h = 172,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return pad(horizon.HzFilteredTable {
				columns = COLUMNS,
				rows = RUNS,
				default_filters = { { id = "f1", field = "status", op = "is", value = "failing" } },
			})
		end,
	},
	{
		id = "filtered-table-empty",
		component = "HzFilteredTable",
		w = 734,
		h = 264,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return pad(horizon.HzFilteredTable {
				columns = COLUMNS,
				rows = RUNS,
				default_filters = {
					{ id = "a", field = "status", op = "is", value = "passing" },
					{ id = "b", field = "owner", op = "contains", value = "Liskov" },
				},
			})
		end,
	},
}
