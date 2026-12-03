-- The web inputs with states a test reads and writes: what
-- tests/web_inputs.test.luau measures and drives.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local branch = ui.state("branch", "main")
local name = ui.state("name", "feature/rate-table")
local keys = ui.state("keys", {})
local colour = ui.state("colour", "cat_1")
local page = ui.state("page", 2)
local accepted = ui.state("accepted", 0)
local nexts = ui.state("nexts", 0)

-- The pure helpers, as states the test reads.
local options = horizon.HzCombobox.normalise({ "main", "Feature/Rate", "release" })
ui.state("filtered", horizon.HzCombobox.filter(options, "RAT")[1].value)
ui.state("unfiltered", #horizon.HzCombobox.filter(options, ""))
local label = horizon.HzShortcutInput.key_label
ui.state("labels", table.concat({ label("π", "KeyP"), label("ArrowUp", nil), label(",", "Comma"), label("!", "Digit1") }, " "))
local function entries(page_: number, count: number): string
	return table.concat(horizon.HzPagination.entries(page_, count, 1) :: { any }, ",")
end
ui.state("entries", `{entries(6, 12)} {entries(3, 12)} {entries(2, 5)}`)

local function column(children: { Node }): Node
	local c: { [any]: any } = { w = 260, gap = "$horizon.space.8", items = "start" }
	for _, child in children do
		table.insert(c, child)
	end
	return ui.column(c)
end

return ui.row {
	p = "$horizon.space.8",
	gap = "$horizon.space.8",
	items = "start",
	column {
		ui.column {
			w = 240,
			horizon.HzCombobox {
				id = "branch",
				label = "Branch",
				options = { "main", "develop", { value = "frozen", label = "frozen", disabled = true }, "release/2.4" },
				selection = branch,
			},
		},
		horizon.HzInlineEdit { id = "name", text = name, label = "Name" },
		horizon.HzShortcutInput { id = "keys", keys = keys },
	},
	column {
		horizon.HzColorSwatchPicker { selection = colour, label = "Colour" },
		horizon.HzPagination { page = page, page_count = 3 },
		horizon.HzCounter { count = 120 },
	},
	column {
		horizon.HzInlineSuggestion {
			id = "suggestion",
			before = "val a = 1",
			suggestion = "val b = 2",
			total = 2,
			on_accept = function()
				accepted:set(accepted:peek() + 1)
			end,
			on_next = function()
				nexts:set(nexts:peek() + 1)
			end,
		},
	},
}
