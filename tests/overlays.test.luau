-- The overlays (HzMenu, HzDropdownMenu, hzContextMenu, HzDialog,
-- HzCommandPalette, HzSelect, HzModelPicker, HzSplitButton, HzButtonGroup /
-- HzToggleButton, HzKey, HzFuzzy): the menus' keys (arrows over enabled
-- rows, typeahead, Return, Right into a submenu, Escape), focus back on the
-- trigger, the dialog's dismissal, the palette's filtering, keys and
-- hotkey, the select's and the model picker's lists.

local FIXTURE = "tests/fixtures/overlays.luau"

-- Whether `text` shows: a closed overlay keeps its content, hidden.
local function shows(app: any, text: string): boolean
	for line in string.gmatch(app:tree(), "[^\n]+") do
		if string.find(line, `"{text}"`, 1, true) and not string.find(line, " hidden", 1, true) then
			return true
		end
	end
	return false
end

test("the fuzzy matcher keeps to word starts across words", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	expect(app:state("fuzzy")).to_be("1-4 none 1-1,6-6  none")
end)

test("a menu opened by a click: the arrows skip disabled rows, Return runs one and closes", function()
	local app = mount(FIXTURE)
	app:click("#menu-trigger")
	expect(app:state("menu_open")).to_be(true)
	expect(shows(app, "Copy path")).to_be(true)
	app:key("ArrowDown")
	app:key("ArrowDown")
	app:key("Enter")
	expect(app:state("ran")).to_be("clone")
	app:frames(10)
	expect(app:state("menu_open")).to_be(false)
end)

test("Escape closes the menu and focus goes back to its trigger, which opens it from the keyboard", function()
	local app = mount(FIXTURE)
	app:click("#menu-trigger")
	app:key("Escape")
	app:frames(10)
	expect(app:state("menu_open")).to_be(false)
	-- Return on the trigger: the first row highlighted, so Return runs it.
	app:key("Enter")
	expect(app:state("menu_open")).to_be(true)
	app:key("Enter")
	expect(app:state("ran")).to_be("copy")
end)

test("typing jumps to the row it starts", function()
	local app = mount(FIXTURE)
	app:click("#menu-trigger")
	app:key("d")
	app:key("Enter")
	expect(app:state("ran")).to_be("delete")
end)

test("a checkbox row toggles, a radio row sets its group", function()
	local app = mount(FIXTURE)
	app:click("#menu-trigger")
	app:click('"Wrap lines"')
	expect(app:state("wrap")).to_be(true)
	app:frames(10)
	app:click("#menu-trigger")
	app:click('"Compact"')
	expect(app:state("density")).to_be("compact")
end)

test("Right opens a submenu with its first row highlighted", function()
	local app = mount(FIXTURE)
	app:click("#menu-trigger")
	app:key("e")
	app:key("ArrowRight")
	app:frames(5)
	expect(shows(app, "Duplicate")).to_be(true)
	-- Left closes it alone; Right opens it again.
	app:key("ArrowLeft")
	app:frames(5)
	expect(shows(app, "Duplicate")).to_be(false)
	expect(app:state("menu_open")).to_be(true)
	app:key("ArrowRight")
	app:frames(5)
	app:key("Enter")
	expect(app:state("ran")).to_be("rename")
	app:frames(10)
	expect(app:state("menu_open")).to_be(false)
end)

test("a context menu opens on a secondary click", function()
	local app = mount(FIXTURE)
	app:right_click("#context-target")
	expect(app:state("context_open")).to_be(true)
	app:click('"Inspect"')
	expect(app:state("ran")).to_be("inspect")
end)

test("a dialog closes on Escape; one that must be answered doesn't", function()
	local app = mount(FIXTURE)
	app:click("#open-dialog")
	expect(shows(app, "Body of the dialog")).to_be(true)
	app:key("Escape")
	app:frames(10)
	expect(app:state("dialog_open")).to_be(false)
	app:click("#open-locked")
	app:key("Escape")
	app:frames(10)
	expect(app:state("locked_open")).to_be(true)
	app:click("#locked-ok")
	expect(app:state("locked_open")).to_be(false)
end)

test("the palette filters as it is typed in, the arrows move, Return runs and closes", function()
	local app = mount(FIXTURE)
	app:click("#open-palette")
	app:type("#palette-input", "rate")
	expect(shows(app, "ledger.ts")).to_be(false)
	app:key("ArrowDown")
	app:key("Enter")
	expect(app:state("ran")).to_be("s1")
	app:frames(10)
	expect(app:state("palette_open")).to_be(false)
	-- The query is kept.
	expect(app:state("query")).to_be("rate")
end)

test("Tab cycles the palette's tabs; Escape closes it; its ⌘K command toggles it", function()
	local app = mount(FIXTURE)
	-- (⌘K is the command's key: the menu bar's, which a headless app runs by id.)
	expect(app:command("horizon.command_palette")).to_be(true)
	expect(app:state("palette_open")).to_be(true)
	app:key("Tab")
	-- Files: the symbol and the action go.
	expect(shows(app, "computeRate")).to_be(false)
	expect(shows(app, "ledger.ts")).to_be(true)
	app:key("Escape")
	app:frames(10)
	expect(app:state("palette_open")).to_be(false)
end)

test("a select opens from its trigger; the arrows and Return choose; typeahead on the trigger picks", function()
	local app = mount(FIXTURE)
	app:click('role:combobox "SDK"')
	app:key("ArrowDown")
	app:key("Enter")
	expect(app:state("sdk")).to_be("runtime-17")
	app:frames(10)
	-- Focus is back on the trigger: typing picks by label.
	app:key("n")
	expect(app:state("sdk")).to_be("native")
end)

test("the model picker's list: the arrows wrap, Return chooses", function()
	local app = mount(FIXTURE)
	app:click('role:button "Apollo Deep"')
	app:key("ArrowUp")
	app:key("Enter")
	expect(app:state("model")).to_be("apollo-fast")
end)

test("the split button's halves: the action, and the menu behind the chevron", function()
	local app = mount(FIXTURE)
	app:click('role:button "Run tests"')
	expect(app:state("split")).to_be(1)
	app:click('role:button "More options"')
	app:click('"Debug"')
	expect(app:state("ran")).to_be("debug")
end)

test("toggles: a toggle button and a key", function()
	local app = mount(FIXTURE)
	app:click("#bold")
	expect(app:state("bold")).to_be(true)
	app:click("#key")
	expect(app:state("selected_key")).to_be(true)
end)
