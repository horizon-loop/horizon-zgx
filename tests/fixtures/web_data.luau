-- The web data components (HzChangeTable, HzFilteredTable, HzMinimap,
-- HzAgentLiveView) and the layout primitives (HzStack, HzInline, HzDivider,
-- HzScrollArea), with ids on what tests/web_data.test.luau measures and
-- drives: a change table whose unchanged rows a state hides (`unchanged`),
-- a filtered table over a chip state (`chips`, `shown_names`), a minimap
-- whose viewport a state moves (`view`), a live view over a log state
-- (`log`, `paused`), and the rules checked here (`logic_failures`, empty
-- when every one holds).

local horizon = {
	HzTheme = require("@horizon/theme"),
	HzChangeTable = require("@horizon/change_table"),
	HzFilteredTable = require("@horizon/filtered_table"),
	HzMinimap = require("@horizon/minimap"),
	HzAgentLiveView = require("@horizon/agent_live_view"),
	stack = require("@horizon/stack"),
	HzDivider = require("@horizon/divider"),
	HzScrollArea = require("@horizon/scroll_area"),
	control = require("@horizon/control"),
}
horizon.HzTheme.setup()
local HzStack, HzInline = horizon.stack.HzStack, horizon.stack.HzInline

local failures: { string } = {}
local function check(ok: boolean, what: string)
	if not ok then
		table.insert(failures, what)
	end
end
check(horizon.stack.gap(nil) == "$horizon.space.8", "gap defaults to step 2")
check(horizon.stack.gap(3) == "$horizon.space.12", "gap 3 is 12")
check(horizon.stack.gap(8) == "$horizon.space.32", "gap 8 is 32")
check(horizon.stack.gap("$horizon.space.6") == "$horizon.space.6", "a token passes through")
local keys = horizon.HzAgentLiveView.entry_keys({
	{ time = "1", text = "a" },
	{ time = "1", text = "a" },
	{ time = "2", text = "b" },
})
check(keys[1] == "1|a" and keys[2] == "1|a#1" and keys[3] == "2|b", "repeated entries get a counter")
local columns = { { key = "name", header = "Name" }, { key = "n", header = "N", text = function(r)
	return `#{r.n}`
end } }
local matches = horizon.HzFilteredTable.matches
check(matches(columns, { name = "Grace Hopper", n = 1 }, { { id = "a", field = "name", op = "contains", value = "hop" } }), "case-insensitive substring")
check(not matches(columns, { name = "Ada", n = 1 }, { { id = "a", field = "name", op = "contains", value = "hop" } }), "a miss filters out")
check(matches(columns, { name = "Ada", n = 12 }, { { id = "a", field = "n", op = "is", value = "#1" } }), "matches the text a column shows")
check(matches(columns, { name = "Ada", n = 1 }, { { id = "a", field = "name", op = "is", value = "" } }), "an empty value narrows nothing")
check(matches(columns, { name = "Ada", n = 1 }, { { id = "a", field = "nope", op = "is", value = "x" } }), "an unknown field narrows nothing")
check(matches(columns, { name = "a.b", n = 1 }, { { id = "a", field = "name", op = "is", value = "." } }), "the value is plain text, not a pattern")
ui.state("logic_failures", table.concat(failures, "; "))

local unchanged = ui.state("unchanged", true)
local chips = ui.state("chips", { { id = "f1", field = "owner", op = "contains", value = "grace" } })
local view = ui.state("view", { from = 1, to = 4 })
local log = ui.state("log", {
	{ time = "10:42:07", text = "Opened Billing" },
	{ time = "10:42:11", text = "Read the plan table" },
})
local paused = ui.state("paused", 0)

local RUNS = {
	{ id = "r1", name = "InvoiceServiceTest", owner = "Ada Lovelace" },
	{ id = "r2", name = "PaymentGatewayTest", owner = "Grace Hopper" },
	{ id = "r3", name = "LedgerMigrationTest", owner = "Alan Turing" },
	{ id = "r4", name = "RateTableTest", owner = "Grace Hopper" },
}

local function text(s: string): Node
	return horizon.control.text { s, literal = true, font = "$horizon.font.sans", text_size = "$horizon.text.sm.size", line_height = "$horizon.text.sm.line" }
end

local function lines(n: number): Node
	local out: { [any]: any } = { w_full = true }
	for i = 1, n do
		table.insert(out, text(`line {i}`))
	end
	return ui.column(out)
end

return ui.row {
	p = 16,
	gap = 24,
	items = "start",
	ui.column {
		w = 560,
		gap = 24,
		HzStack {
			id = "stack",
			gap = 3,
			ui.div { id = "stack-a", h = 10 },
			ui.div { id = "stack-b", h = 10 },
		},
		HzInline {
			id = "inline",
			w = 400,
			justify = "between",
			ui.div { id = "inline-a", w = 20, h = 10 },
			ui.div { id = "inline-b", w = 20, h = 10 },
		},
		ui.column {
			id = "dividers",
			w = 300,
			gap = 8,
			ui.column { id = "rule", w_full = true, horizon.HzDivider {} },
			horizon.HzDivider { label = "Today" },
			ui.row { id = "split", h = 24, gap = 12, text("Files"), horizon.HzDivider { orientation = "vertical" }, text("Symbols") },
		},
		horizon.HzScrollArea { id = "scroller", w = 300, max_height = 60, lines(20) },
		horizon.HzChangeTable {
			id = "changes",
			show_unchanged = unchanged,
			rows = {
				{ id = "1", field = "replicas", before = "2", after = "4", change = "modified" },
				{ id = "2", field = "retry", before = "-", after = "exp", change = "added" },
				{ id = "3", field = "region", before = "eu", after = "eu", change = "unchanged" },
			},
		},
		ui.column {
			id = "filtered",
			w_full = true,
			horizon.HzFilteredTable {
				label = "Runs",
				filters = chips,
				columns = {
					{ key = "name", header = "Test" },
					{ key = "owner", header = "Owner" },
				},
				rows = RUNS,
			},
		},
		ui.row {
			id = "minimap",
			horizon.HzMinimap { code = "local a = 1\nlocal b = 2\n\nreturn a + b\n-- end\n", language = "plain", viewport = view },
		},
	},
	ui.column {
		w = 560,
		gap = 24,
		ui.column {
			id = "live",
			w_full = true,
			horizon.HzAgentLiveView {
				agent_name = "Apollo",
				task = "Updating billing",
				state = "acting",
				frame = horizon.HzAgentLiveView.MockBrowser { cursor = false },
				log = log,
				progress = 45,
				on_pause = function()
					paused:add()
				end,
			},
		},
		ui.column {
			id = "done",
			w_full = true,
			horizon.HzAgentLiveView { agent_name = "Apollo", state = "done", log = {}, progress = 100 },
		},
	},
}
