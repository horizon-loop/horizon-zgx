-- The feedback and data components: HzBanner, HzInlineAlert, HzErrorCard,
-- HzPropertyGrid, HzTimeline, HzStatusDot, HzDataGrid, HzResourceTable.
-- Web references: tools/references/stories.tsx (Feedback/Data block), the
-- web components' own demo data.

local horizon = require("@horizon")
local HzButton = horizon.HzButton

local STACK = table.concat({
	"InvoiceService.kt:42 — cannot find RateTable",
	"    at com.example.billing.InvoiceService.price(InvoiceService.kt:42)",
	"    at com.example.billing.InvoiceService.total(InvoiceService.kt:31)",
	"    at com.example.billing.CheckoutController.submit(CheckoutController.kt:88)",
	"    at com.example.http.Router.dispatch(Router.kt:57)",
	"    at com.example.http.Server.handle(Server.kt:120)",
}, "\n")

local function duration(ms: number): string
	-- hz-literal: web lib/formatDuration (ms under a second, else seconds to one place).
	return if ms < 1000 then `{math.round(ms)}ms` else string.format("%.1fs", ms / 1000)
end

local STATUS_TONE = { passing = "success", failing = "danger", running = "accent", flaky = "warning" }

local RUNS = {
	{ id = "r1", name = "InvoiceServiceTest", status = "passing", ms = 1240, owner = "Ada Lovelace", updated = "2 min ago" },
	{ id = "r2", name = "PaymentGatewayTest", status = "failing", ms = 3870, owner = "Grace Hopper", updated = "4 min ago" },
	{ id = "r3", name = "LedgerMigrationTest", status = "running", ms = 920, owner = "Alan Turing", updated = "just now" },
	{ id = "r4", name = "AuthTokenRefreshTest", status = "passing", ms = 410, owner = "Edsger Dijkstra", updated = "11 min ago" },
	{ id = "r5", name = "WebhookRetryTest", status = "flaky", ms = 2210, owner = "Barbara Liskov", updated = "18 min ago" },
	{ id = "r6", name = "CurrencyRoundingTest", status = "passing", ms = 160, owner = "Donald Knuth", updated = "26 min ago" },
}

local function pad(gap: string?, ...: Node): Node
	return ui.column { w_full = true, p = "$horizon.space.16", gap = gap or "$horizon.space.8", ... }
end

return {
	{
		id = "banner",
		component = "HzBanner",
		w = 640,
		h = 224,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return pad(
				nil,
				horizon.HzBanner { tone = "info", title = "Sync paused", text = "Updating project dependencies." },
				horizon.HzBanner {
					tone = "warning",
					text = "Your trial ends in 3 days.",
					action = HzButton { title = "Upgrade", size = "sm" },
				},
				horizon.HzBanner { tone = "danger", title = "Deploy failed", text = "3 regions rolled back." },
				horizon.HzBanner { tone = "ai", title = "Agent working", text = "Indexing 214 modules." }
			)
		end,
	},
	{
		id = "inline-alert",
		component = "HzInlineAlert",
		w = 480,
		h = 222,
		bg = "$horizon.color.surface",
		build = function(): Node
			return pad(
				"$horizon.space.12",
				horizon.HzInlineAlert { tone = "warning", title = "Unsaved changes", text = "3 files have changes that aren't committed." },
				horizon.HzInlineAlert { tone = "danger", title = "Request failed", text = "The gateway timed out after 30 s." },
				horizon.HzInlineAlert { tone = "info", text = "Builds on main run the full test suite." }
			)
		end,
	},
	{
		id = "error-card",
		component = "HzErrorCard",
		w = 560,
		h = 314,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return pad(nil, horizon.HzErrorCard { title = "Build failed", message = "Cannot find RateTable", stack = STACK, open = true })
		end,
	},
	{
		id = "property-grid",
		component = "HzPropertyGrid",
		w = 400,
		h = 240,
		bg = "$horizon.color.surface",
		build = function(): Node
			return pad(
				nil,
				horizon.HzPropertyGrid {
					collapsible_groups = true,
					rows = {
						{ key = "Name", value = "billing-service", group = "General", editable = true },
						{ key = "Type", value = "Web service", group = "General" },
						{ key = "Visibility", value = "Internal", group = "General" },
						{ key = "Heap", value = "2.4 GB", mono = true, group = "Runtime" },
						{ key = "Threads", value = "128", mono = true, group = "Runtime" },
						{ key = "GC", value = "Concurrent", group = "Runtime" },
					},
				}
			)
		end,
	},
	{
		id = "timeline",
		component = "HzTimeline",
		w = 400,
		h = 292,
		bg = "$horizon.color.surface",
		build = function(): Node
			return pad(
				nil,
				horizon.HzTimeline {
					items = {
						{ id = "checkout", title = "Checkout", time = "12:01:04", description = "Cloned main at 9f3c2a1", status = "done" },
						{ id = "build", title = "Build", time = "12:01:19", description = "Compiled 214 modules", status = "done" },
						{ id = "test", title = "Test", time = "12:02:41", description = "1,284 tests passed", status = "done" },
						{ id = "deploy", title = "Deploy", time = "12:03:05", description = "Rolling out to 3 of 8 regions", status = "active" },
						{ id = "smoke", title = "Smoke test", description = "Waiting for deploy", status = "pending" },
					},
				}
			)
		end,
	},
	{
		id = "status-dot",
		component = "HzStatusDot",
		w = 560,
		h = 48,
		bg = "$horizon.color.surface",
		build = function(): Node
			local row = {}
			for _, s in { "idle", "running", "success", "warning", "error", "ai", "syncing" } do
				table.insert(row, horizon.HzStatusDot { status = s :: any, label = s })
			end
			return ui.row { p = "$horizon.space.16", gap = "$horizon.space.16", items = "center", table.unpack(row) }
		end,
	},
	{
		id = "data-grid",
		component = "HzDataGrid",
		w = 720,
		h = 282,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return pad(
				nil,
				horizon.HzDataGrid {
					label = "Test runs",
					selectable = true,
					default_selection = { "r2", "r5" },
					default_sort = { key = "name", direction = "asc" },
					-- hz-literal: the web demo's column widths (DataGrid.tsx DEFAULT_COLUMNS).
					columns = {
						{ key = "name", header = "Test", sortable = true, mono = true, min_width = 180 },
						{
							key = "status",
							header = "Status",
							sortable = true,
							width = 110,
							cell = function(r): Node
								return horizon.HzBadge { text = r.status, tone = STATUS_TONE[r.status] }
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
								return duration(r.ms)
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
									horizon.HzAvatar { name = r.owner, size = 20 }, -- hz-literal: the web's `size={20}`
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
					},
					rows = RUNS,
				}
			)
		end,
	},
	{
		id = "resource-table",
		component = "HzResourceTable",
		w = 640,
		h = 248,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return pad(
				nil,
				horizon.HzResourceTable {
					rows = {
						{ id = "a", name = "billing-api", type = "service", status = "ok", updated = "3 min ago", size = "212 MB" },
						{ id = "b", name = "ledger-db", type = "database", status = "syncing", updated = "just now", size = "4.8 GB" },
						{ id = "c", name = "invoice-worker", type = "worker", status = "warning", updated = "12 min ago", size = "96 MB" },
						{ id = "d", name = "payment-gateway", type = "service", status = "error", updated = "27 min ago", size = "140 MB" },
						{ id = "e", name = "report-exports", type = "bucket", status = "ok", updated = "1 h ago", size = "18.2 GB" },
						{ id = "f", name = "audit-stream", type = "queue", status = "syncing", updated = "just now" },
						{ id = "g", name = "web-console", type = "static site", status = "ok", updated = "2 h ago", size = "8 MB" },
					},
				}
			)
		end,
	},
}
