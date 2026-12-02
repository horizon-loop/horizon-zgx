-- HzProblemsList and HzSettingsLayout with states a test reads and writes:
-- what tests/shell_pages.test.luau drives. `opened` and `fixed` are the
-- last problem opened and quick-fixed; `page`, `query` and `modified` the
-- settings layout's selection, search and modified flag; `applied` counts
-- Apply. `logic` names each pure-rule check that failed (the summary, the
-- keyboard table, the breadcrumb path, the fuzzy match), "" when none.

local horizon = require("@horizon")
horizon.HzTheme.setup()
local HzProblemsList = require("@horizon/problems_list")
local HzSettingsLayout = require("@horizon/settings_layout")

local opened = ui.state("opened", "")
local fixed = ui.state("fixed", "")
local page = ui.state("page", "apollo-models")
local query = ui.state("query", "")
local modified = ui.state("modified", false)
local applied = ui.state("applied", 0)

-- The pure rules, checked here (a test file can't require the library).
local failed: { string } = {}
local function check(name: string, got: any, want: any)
	local a, b = got, want
	if type(a) == "table" and type(b) == "table" then
		local function show(v: any): string
			if type(v) ~= "table" then
				return tostring(v)
			end
			local keys = {}
			for k in v do
				table.insert(keys, k)
			end
			table.sort(keys, function(x, y)
				return tostring(x) < tostring(y)
			end)
			local parts = {}
			for _, k in keys do
				table.insert(parts, `{k}={show(v[k])}`)
			end
			return "{" .. table.concat(parts, ",") .. "}"
		end
		a, b = show(a), show(b)
	end
	if a ~= b then
		table.insert(failed, `{name}: {a} ~= {b}`)
	end
end

local logic = HzProblemsList.Logic
check("summary empty", logic.summary({}), "No problems")
check(
	"summary mixed",
	logic.summary({
		{ id = "a", severity = "warning", message = "m", file = "f", line = 1 },
		{ id = "b", severity = "warning", message = "m", file = "f", line = 2 },
		{ id = "c", severity = "info", message = "m", file = "f", line = 3 },
	}),
	"2 warnings · 1 info"
)
local KEYED = {
	{ id = "a", severity = "error", message = "m", file = "A.kt", line = 1, quick_fix = "Fix" },
	{ id = "b", severity = "error", message = "m", file = "B.kt", line = 1 },
}
local function key(k: any, node: string, grouped: boolean, closed: { [string]: boolean }, on_fix: boolean?): any
	return logic.handle(k, node, KEYED, grouped, closed, on_fix)
end
check("down", key("down", "f:A.kt", true, {}), { kind = "focus", node = "p:a" })
check("up at top", key("up", "f:A.kt", true, {}), { kind = "none" })
check("end", key("end", "f:A.kt", true, {}), { kind = "focus", node = "p:b" })
check("home", key("home", "p:b", true, {}), { kind = "focus", node = "f:A.kt" })
check("right opens", key("right", "f:A.kt", true, { ["A.kt"] = true }), { kind = "set_open", file = "A.kt", open = true })
check("right enters", key("right", "f:A.kt", true, {}), { kind = "focus", node = "p:a" })
check("right to fix", key("right", "p:a", true, {}), { kind = "focus_fix", on = true })
check("right no fix", key("right", "p:b", true, {}), { kind = "none" })
check("left closes", key("left", "f:B.kt", true, {}), { kind = "set_open", file = "B.kt", open = false })
check("left closed", key("left", "f:B.kt", true, { ["B.kt"] = true }), { kind = "none" })
check("left to file", key("left", "p:b", true, {}), { kind = "focus", node = "f:B.kt" })
check("left flat", key("left", "p:b", false, {}), { kind = "none" })
check("fix back", key("left", "p:a", true, {}, true), { kind = "focus_fix", on = false })
check("fix escape", key("escape", "p:a", true, {}, true), { kind = "focus_fix", on = false })
check("fix other", key("down", "p:a", true, {}, true), { kind = "none" })
check("enter file", key("enter", "f:A.kt", true, {}), { kind = "set_open", file = "A.kt", open = false })
check("space problem", key("space", "p:b", true, {}), { kind = "open", problem = "b" })
check("lost row", key("down", "gone", true, {}), { kind = "focus", node = "f:A.kt" })

local PROBLEMS = {
	{ id = "p1", severity = "error", message = "Cannot find 'lookup' in RateTable", file = "InvoiceService.kt", line = 9, column = 26, source = "compiler", quick_fix = "Import RateTable.lookup" },
	{ id = "p2", severity = "error", message = "Type mismatch: expected Money, found Long", file = "InvoiceService.kt", line = 11, column = 17, source = "compiler" },
	{ id = "p3", severity = "warning", message = "Variable 'amount' is used only once", file = "InvoiceService.kt", line = 11, source = "lint" },
	{ id = "p5", severity = "info", message = "Unexpected token in JSON at line 14", file = "rates.json", line = 14, column = 5 },
	{ id = "p7", severity = "hint", message = "Function 'refresh' is too long", file = "RateTable.kt", line = 31, column = 5, source = "lint" },
}

local TREE = {
	{
		id = "editor",
		label = "Editor",
		children = {
			{ id = "editor-general", label = "General" },
			{ id = "editor-font", label = "Font" },
		},
	},
	{ id = "extensions", label = "Extensions", badge = "12" },
	{
		id = "apollo",
		label = "Apollo",
		children = {
			{ id = "apollo-models", label = "Models" },
			{ id = "apollo-context", label = "Context" },
		},
	},
}

local tree = HzSettingsLayout.Tree
check("path", tree.path("apollo-context", TREE), { "Apollo", "Context" })
check("path missing", tree.path("nope", TREE), nil)
check("groups", tree.group_ids(TREE), { "editor", "apollo" })
-- "fon": Font under Editor (kept, open, its matches marked), nothing else.
check("filter", tree.filter(TREE, "fon"), {
	{
		id = "editor",
		label = "Editor",
		children = { { id = "editor-font", label = "Font", label_matches = { { 1, 3 } } } },
	},
})
check("filter under a match", #(tree.filter(TREE, "apollo")[1].children or {}), 2)
check("filter none", #tree.filter(TREE, "xyz"), 0)
check("filter all", #tree.filter(TREE, ""), 3)
check("filter non-ASCII", tree.filter({ { id = "c", label = "Café bar" } }, "éb")[1].label_matches, { { 4, 5 }, { 7, 7 } })
ui.state("logic", table.concat(failed, "; "))

return ui.column {
	p = "$horizon.space.20",
	gap = "$horizon.space.20",
	items = "start",
	ui.column {
		id = "problems",
		w = 560,
		h = 300,
		HzProblemsList {
			problems = PROBLEMS,
			on_open = function(p)
				opened:set(p.id)
			end,
			on_quick_fix = function(p)
				fixed:set(p.id)
			end,
		},
	},
	ui.column {
		id = "settings",
		w = 760,
		h = 460,
		HzSettingsLayout {
			tree = TREE,
			selected = page,
			search = query,
			is_modified = modified,
			on_apply = function()
				applied:set(applied:peek() + 1)
			end,
			content = function(id: string): Node
				return ui.text { `Page {id}`, id = "page-body" }
			end,
		},
	},
}
