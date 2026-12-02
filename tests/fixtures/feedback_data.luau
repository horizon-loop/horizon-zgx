-- The feedback and data components (HzBanner, HzInlineAlert, HzErrorCard,
-- HzPropertyGrid, HzTimeline, HzStatusDot, HzDataGrid, HzResourceTable)
-- with ids on what tests/feedback_data.test.luau drives: a banner counting
-- dismissals, an error card with a stack, a grouped property grid with an
-- editable value (`edits`), a timeline over a list state (`events`), a grid
-- of 2000 rows (`picked`, `sort_text`, `activated`), and HzDataGrid.logic
-- checked here (`logic_failures`, empty when every rule holds).

-- (Each module required on its own: this fixture needs only these.)
local horizon = {
	HzTheme = require("@horizon/theme"),
	HzBanner = require("@horizon/banner"),
	HzInlineAlert = require("@horizon/inline_alert"),
	HzErrorCard = require("@horizon/error_card"),
	HzPropertyGrid = require("@horizon/property_grid"),
	HzTimeline = require("@horizon/timeline"),
	HzDataGrid = require("@horizon/data_grid"),
	HzResourceTable = require("@horizon/resource_table"),
}
horizon.HzTheme.setup()
local HzDataGrid = horizon.HzDataGrid
local logic = HzDataGrid.logic

local dismissed = ui.state("dismissed", 0)
local edits = ui.state("edits", "")
local picked = ui.state("picked", {})
local sort = ui.state("sort", nil)
local activated = ui.state("activated", "")
local sort_text = ui.state("sort_text", "")
ui.effect(function()
	local s = sort:get()
	sort_text:set(if s then `{s.key} {s.direction}` else "none")
end)
local picked_count = ui.state("picked_count", 0)
ui.effect(function()
	picked_count:set(#picked:get())
end)
local events = ui.state("events", {
	{ id = "build", title = "Build", time = "12:01:19", status = "done" },
	{ id = "deploy", title = "Deploy", status = "active" },
})

-- HzDataGridLogic, as horizon-native's tests have it.
local failures: { string } = {}
local function check(name: string, ok: boolean)
	if not ok then
		table.insert(failures, name)
	end
end
local s1 = logic.next_sort(nil, "a")
local s2 = logic.next_sort(s1, "a")
check("next_sort asc", s1 ~= nil and s1.direction == "asc")
check("next_sort desc", s2 ~= nil and s2.direction == "desc")
check("next_sort off", logic.next_sort(s2, "a") == nil)
check("next_sort other", (logic.next_sort(s2, "b") :: any).direction == "asc")
check("numeric-aware", logic.compare("Test2", "Test10") < 0)
check("numbers", logic.compare(9, 10) < 0 and logic.compare(10, 9) > 0)
check("case", logic.compare("alpha", "Beta") < 0)
local rows = { { id = "a", v = 2 }, { id = "b", v = 1 }, { id = "c", v = 2 } }
local function v(r: any): number
	return r.v
end
local desc = logic.sorted(rows, { key = "v", direction = "desc" }, v)
check("stable desc", desc[1].id == "a" and desc[2].id == "c" and desc[3].id == "b")
check("unsorted", logic.sorted(rows, nil, v) == rows)
check("select none", logic.select_all_state({ "a", "b" }, {}) == "unchecked")
check("select some", logic.select_all_state({ "a", "b" }, { "a" }) == "indeterminate")
check("select all", logic.select_all_state({ "a", "b" }, { "b", "a" }) == "checked")
check("toggle all", #logic.toggled_all({ "a", "b" }, { "a" }) == 2 and #logic.toggled_all({ "a", "b" }, { "a", "b" }) == 0)
check("toggle", #logic.toggled("a", { "a" }) == 0 and logic.toggled("b", { "a" })[2] == "b")
-- Two flexible columns (minimums 60 and 200) and a fixed 100 in 400: the
-- second keeps its 200, the first takes the 100 left.
local w = logic.column_widths({ {}, { min_width = 200 }, { width = 100 } }, 400)
check("widths", w[1] == 100 and w[2] == 200 and w[3] == 100)
local even = logic.column_widths({ {}, {} }, 300)
check("widths even", even[1] == 150 and even[2] == 150)
check("minimum width", logic.minimum_width({ {}, { min_width = 200 }, { width = 100 } }, true) == 400)
check("resized floor", logic.resized(100, -80, nil) == 60 and logic.resized(100, -80, 90) == 90)
local first, last = logic.visible_rows(50, 100, 36, 10)
check("visible rows", first == 2 and last == 5)
local none_first, none_last = logic.visible_rows(0, 0, 36, 10)
check("visible none", none_first == 1 and none_last == 0)
check("page size", logic.page_size(100, 36) == 2 and logic.page_size(10, 36) == 1)
ui.state("logic_failures", table.concat(failures, ", "))

local runs = {}
for i = 1, 2000 do
	table.insert(runs, { id = `r{i}`, name = `Test{i}`, ms = (i * 37) % 1000 })
end

return ui.column {
	w = 760,
	gap = "$horizon.space.12",
	ui.column {
		id = "banner",
		w_full = true,
		horizon.HzBanner {
			tone = "warning",
			title = "Sync paused",
			text = "Updating dependencies.",
			on_dismiss = function()
				dismissed:set(dismissed:peek() + 1)
			end,
		},
	},
	ui.column { id = "alert", w_full = true, horizon.HzInlineAlert { tone = "danger", title = "Failed", text = "It broke." } },
	ui.column {
		id = "error",
		w_full = true,
		horizon.HzErrorCard { title = "Build failed", message = "Cannot find RateTable", stack = "RateTable.kt:42\n  at price" },
	},
	ui.column {
		id = "props",
		w_full = true,
		horizon.HzPropertyGrid {
			collapsible_groups = true,
			on_value_change = function(key: string, value: string)
				edits:set(`{key}={value}`)
			end,
			rows = {
				{ key = "Name", value = "billing", group = "General", editable = true },
				{ key = "Heap", value = "2.4 GB", mono = true, group = "Runtime" },
			},
		},
	},
	ui.column { id = "timeline", w_full = true, horizon.HzTimeline { items = events } },
	ui.column {
		id = "grid",
		w_full = true,
		shrink = 0,
		HzDataGrid {
			label = "Runs",
			selectable = true,
			selection = picked,
			sort = sort,
			resizable_columns = true,
			max_height = 300,
			on_row_activate = function(row)
				activated:set(row.id)
			end,
			columns = {
				{ key = "name", header = "Test", sortable = true, mono = true, min_width = 180 },
				{ key = "ms", header = "Duration", sortable = true, align = "right", width = 120 },
			},
			rows = runs,
		},
	},
	ui.column {
		id = "resources",
		w_full = true,
		shrink = 0,
		horizon.HzResourceTable {
			rows = {
				{ id = "a", name = "billing-api", type = "service", status = "ok", updated = "3 min ago" },
				{ id = "b", name = "ledger-db", type = "database", status = "syncing", updated = "just now", size = "4.8 GB" },
			},
		},
	},
	ui.column { id = "empty", w_full = true, shrink = 0, HzDataGrid { columns = { { key = "name", header = "Name" } }, rows = {} } },
}
