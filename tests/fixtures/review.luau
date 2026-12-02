-- The review components with ids on what tests/review.test.luau drives: a
-- diff review over a `files` state (its decisions written back, counted in
-- `decisions`), one over a plain list keeping its own, a workflow graph
-- counting clicks (`clicked`), and an insight carousel over a `page` state.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local function kt(text: string): any
	return { text = text }
end
local function add(text: string): any
	return { text = text, diff = "add" }
end
local function del(text: string): any
	return { text = text, diff = "remove" }
end

local function diff(): { any }
	return {
		{
			path = "billing/InvoiceService.kt",
			hunks = {
				{
					id = "h1",
					header = "@@ -10,3 +10,2 @@ class InvoiceService",
					lines = { kt("class InvoiceService("), del("    private val rates: Rates,"), add("    private val table: RateTable,") },
				},
				{
					id = "h2",
					header = "@@ -41,2 +40,3 @@ fun post",
					lines = { kt("    fun post() {"), del("        old()"), add("        new()"), add("        more()") },
				},
			},
		},
		{
			path = "billing/RateTable.kt",
			hunks = {
				{ id = "h3", header = "@@ -4,1 +4,2 @@", lines = { kt("    val cache = 1"), add("    val ttl = 5") } },
			},
		},
	}
end

local files = ui.state("files", diff())
local decisions = ui.state("decisions", {} :: { string })
local view = ui.state("view", "unified")
local own_decisions = ui.state("own_decisions", 0)

local flow = {
	nodes = {
		{ id = "pr", label = "PR opened", kind = "trigger", status = "done" },
		{ id = "review", label = "Review agent", kind = "agent", status = "running" },
		{ id = "tests", label = "Tests pass?", kind = "condition" },
		{ id = "merge", label = "Merge", kind = "output" },
		{ id = "changes", label = "Request changes", kind = "output" },
	},
	edges = {
		{ from = "pr", to = "review" },
		{ from = "review", to = "tests" },
		{ from = "tests", to = "merge", label = "yes" },
		{ from = "tests", to = "changes", label = "no" },
	},
}
local clicked = ui.state("clicked", "")

local insights = {}
for i = 1, 7 do
	table.insert(insights, { id = `i{i}`, title = `Metric {i}`, value = tostring(i) })
end
local page = ui.state("page", 1)

return ui.column {
	w = 900,
	p = "$horizon.space.16",
	gap = "$horizon.space.16",
	ui.column {
		id = "bound",
		horizon.HzDiffReview {
			files = files,
			view = view,
			on_hunk_decision = function(file: number, hunk: string, decision: string)
				decisions:push(`{file}:{hunk}:{decision}`)
			end,
		},
	},
	ui.column {
		id = "plain",
		horizon.HzDiffReview {
			files = diff(),
			on_hunk_decision = function()
				own_decisions:set(own_decisions:peek() + 1)
			end,
		},
	},
	ui.column {
		id = "graph",
		horizon.HzWorkflowGraph {
			nodes = flow.nodes,
			edges = flow.edges,
			on_node_click = function(id: string)
				clicked:set(id)
			end,
		},
	},
	ui.column {
		id = "carousel",
		horizon.HzInsightCarousel { insights = insights, page = page },
	},
}
