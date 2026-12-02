-- The overlays with ids on what tests/overlays.test.luau drives: a dropdown
-- menu (counting runs, a checkbox, a radio group, a submenu), a context
-- menu, a dialog and a locked one, a command palette, a select, a model
-- picker, a split button, an attached button group with toggles, a key and
-- the fuzzy matcher's answers (`fuzzy`).

local horizon = require("@horizon")
horizon.HzTheme.setup()

local HzMenu = horizon.HzMenu
local HzButton = horizon.HzButton

local menu_open = ui.state("menu_open", false)
local ran = ui.state("ran", "")
local wrap = ui.state("wrap", false)
local density = ui.state("density", "cozy")
local context_open = ui.state("context_open", false)
local dialog_open = ui.state("dialog_open", false)
local locked_open = ui.state("locked_open", false)
local palette_open = ui.state("palette_open", false)
-- ⌘K toggles the palette (a command, declared at the top level).
horizon.HzCommandPalette.hotkey(palette_open)
local query = ui.state("query", "")
local sdk = ui.state("sdk", "runtime-21")
local model = ui.state("model", "apollo-deep")
local split = ui.state("split", 0)
local bold = ui.state("bold", false)
local selected_key = ui.state("selected_key", false)

local function run(name: string): () -> ()
	return function()
		ran:set(name)
	end
end

local ITEMS = {
	HzMenu.item("copy", "Copy path", { icon = "copy", shortcut = "⌘⇧C", action = run("copy") }),
	HzMenu.item("cut", "Cut", { disabled = true, action = run("cut") }),
	HzMenu.item("clone", "Clone", { action = run("clone") }),
	HzMenu.submenu("edit", "Edit", {
		HzMenu.item("rename", "Rename", { action = run("rename") }),
		HzMenu.item("duplicate", "Duplicate", { action = run("duplicate") }),
	}),
	HzMenu.separator("sep"),
	HzMenu.checkbox("wrap", "Wrap lines", wrap),
	HzMenu.radio("density", density, { { value = "cozy", label = "Cozy" }, { value = "compact", label = "Compact" } }),
	HzMenu.label("danger", "Danger zone"),
	HzMenu.item("delete", "Delete", { icon = "trash", danger = true, action = run("delete") }),
}

-- The fuzzy matcher, as the web's tests have it.
local fuzzy = horizon.HzFuzzy
local function spans(q: string, text: string): string
	local m = fuzzy.match(q, text)
	if not m then
		return "none"
	end
	local out = {}
	for _, r in m.ranges do
		table.insert(out, `{r[1]}-{r[2]}`)
	end
	return table.concat(out, ",")
end
ui.state("fuzzy", table.concat({
	spans("rate", "RateTable.kt"),
	spans("rate", "Reformat Code"),
	spans("ct", "computeRate"),
	spans("", "x"),
	spans("zz", "RateTable"),
}, " "))

return ui.column {
	gap = "$horizon.space.16",
	p = "$horizon.space.20",
	ui.row {
		gap = "$horizon.space.16",
		horizon.HzDropdownMenu {
			items = ITEMS,
			is_presented = menu_open,
			trigger = function(toggle)
				return HzButton { id = "menu-trigger", title = "Options", action = toggle }
			end,
		},
		horizon.hzContextMenu(
			ui.div {
				id = "context-target",
				w = 120,
				h = 60,
				ui.text { "Right-click here" },
			},
			{ HzMenu.item("inspect", "Inspect", { action = run("inspect") }) },
			{ is_presented = context_open }
		),
		HzButton { id = "open-dialog", title = "Open dialog", action = function()
			dialog_open:set(true)
		end },
		HzButton { id = "open-locked", title = "Locked", action = function()
			locked_open:set(true)
		end },
		HzButton { id = "open-palette", title = "Palette", action = function()
			palette_open:set(true)
		end },
	},
	horizon.HzDialog {
		is_presented = dialog_open,
		title = "Rename file",
		footer = {
			HzButton { id = "dialog-cancel", title = "Cancel", variant = "ghost", action = function()
				dialog_open:set(false)
			end },
		},
		ui.text { "Body of the dialog" },
	},
	horizon.HzDialog {
		is_presented = locked_open,
		title = "Answer this",
		is_dismissible = false,
		footer = {
			HzButton { id = "locked-ok", title = "OK", action = function()
				locked_open:set(false)
			end },
		},
		ui.text { "A dialog that must be answered" },
	},
	horizon.HzCommandPalette {
		is_presented = palette_open,
		query = query,
		hotkey = true,
		items = {
			{ id = "f1", label = "RateTable.kt", group = "Files", kind = "kotlin", on_select = run("f1") },
			{ id = "f2", label = "ledger.ts", group = "Files", kind = "ts", on_select = run("f2") },
			{ id = "s1", label = "computeRate", group = "Symbols", icon = "hash", on_select = run("s1") },
			{ id = "a1", label = "New file", group = "Actions", icon = "plus", on_select = run("a1") },
		},
	},
	ui.row {
		gap = "$horizon.space.16",
		ui.column {
			id = "sdk",
			w = 220,
			horizon.HzSelect {
				options = {
					{ value = "runtime-21", label = "Runtime 21" },
					{ value = "runtime-17", label = "Runtime 17" },
					{ value = "native", label = "Native image" },
					{ value = "preview", label = "Native preview", disabled = true },
				},
				selection = sdk,
				label = "SDK",
			},
		},
		ui.column { id = "model", horizon.HzModelPicker { selection = model } },
		horizon.HzSplitButton {
			title = "Run tests",
			action = function()
				split:set(split:peek() + 1)
			end,
			menu = { HzMenu.item("debug", "Debug", { action = run("debug") }) },
		},
	},
	ui.row {
		id = "group",
		horizon.HzButtonGroup {
			attached = true,
			horizon.HzToggleButton { id = "bold", title = "Bold", is_on = bold },
			HzButton { id = "week", title = "Week" },
			HzButton { id = "month", title = "Month" },
		},
	},
	ui.row {
		gap = "$horizon.space.8",
		horizon.HzKey { id = "key", icon = "grid", label = "Grid", is_on = selected_key },
		horizon.HzKbd { keys = { "⌘", "K" } },
		horizon.HzTooltip { text = "Run tests", shortcut = { "⌘", "R" }, ui.text { id = "tip-target", "Hover me" } },
	},
}
