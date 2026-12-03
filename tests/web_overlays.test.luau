-- The web overlays (HzConfirmPopover, HzHoverCard, HzSelectionToolbar,
-- HzContextTray, HzCollapsible, HzSkeleton, HzLoader): the confirm
-- popover's buttons, the hover card on hover, the toolbar's actions and its
-- shortcut keys, the tray's remove and pin in place, the collapsible's
-- toggle, the skeleton's rows and the loader's status.

local FIXTURE = "tests/fixtures/web_overlays.luau"

-- Whether `text` shows: a closed overlay keeps its content, hidden.
local function shows(app: any, text: string): boolean
	for line in string.gmatch(app:tree(), "[^\n]+") do
		if string.find(line, `"{text}"`, 1, true) and not string.find(line, " hidden", 1, true) then
			return true
		end
	end
	return false
end

test("the confirm popover: Cancel closes it untouched, the confirm button closes it and confirms", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	expect(shows(app, "This can't be undone.")).to_be(false)
	app:click("#confirm-trigger")
	expect(app:state("confirm_open")).to_be(true)
	expect(shows(app, "This can't be undone.")).to_be(true)
	app:click('role:button "Cancel"')
	app:frames(10)
	expect(app:state("confirm_open")).to_be(false)
	expect(app:state("confirmed")).to_be(0)
	app:click("#confirm-trigger")
	app:click('role:button "Delete"')
	app:frames(10)
	expect(app:state("confirm_open")).to_be(false)
	expect(app:state("confirmed")).to_be(1)
end)

test("Escape closes the confirm popover without confirming", function()
	local app = mount(FIXTURE)
	app:click("#confirm-trigger")
	app:key("Escape")
	app:frames(10)
	expect(app:state("confirm_open")).to_be(false)
	expect(app:state("confirmed")).to_be(0)
end)

test("the hover card shows once the pointer rests on its trigger", function()
	local app = mount(FIXTURE)
	expect(app:has("#card-body")).to_be(false)
	app:hover("#card-trigger")
	-- (zgx shows a tooltip at once within a second of another closing, on
	-- the same thread: the delay itself isn't asserted.)
	expect(app:wait("#card-body", { timeout_ms = 1000 })).to_be(true)
end)

test("the selection toolbar hands each action its id and the text", function()
	local app = mount(FIXTURE)
	app:click('#toolbar >> role:button "Describe edits"')
	expect(app:state("heard")).to_be("describe:rates.lookup")
	app:click('#toolbar >> role:button "Ask"')
	expect(app:state("heard")).to_be("ask:rates.lookup")
	-- Leading modifiers are keys of their own, the rest one key.
	expect(app:has('#toolbar >> "⇧"')).to_be(true)
	expect(app:has('#toolbar >> "L"')).to_be(true)
	expect(app:has('#toolbar >> role:toolbar "Selection actions"')).to_be(true)
end)

test("the context tray reveals a card's actions on hover, and removes and pins through its host, in place", function()
	local app = mount(FIXTURE)
	expect(app:has('#tray >> "RateTable.lookup"')).to_be(true)
	expect(app:has('#tray >> "1.2k"')).to_be(true)
	-- Hidden at rest; a pinned card's pin shows.
	expect(shows(app, "Remove RateTable.lookup")).to_be(false)
	expect(shows(app, "Pin RateTable.kt")).to_be(true)
	app:hover('#tray >> "RateTable.lookup"')
	expect(shows(app, "Remove RateTable.lookup")).to_be(true)
	app:click('#tray >> role:button "Remove RateTable.lookup"')
	expect(app:has('#tray >> "RateTable.lookup"')).to_be(false)
	expect(#app:state("context")).to_be(2)
	app:hover('#tray >> "Rate table notes"')
	app:click('#tray >> role:button "Pin Rate table notes"')
	expect(app:state("context")[2].pinned).to_be(true)
	app:click('#tray >> role:button "Pin RateTable.kt"')
	expect(app:state("context")[1].pinned).to_be(false)
end)

test("a collapsible toggles its content and its state", function()
	local app = mount(FIXTURE)
	expect(shows(app, "Timeout 30 s")).to_be(false)
	expect(app:has('#advanced >> "3"')).to_be(true)
	app:click('#advanced >> role:button "Advanced options"')
	app:frames(30)
	expect(app:state("details")).to_be(true)
	expect(shows(app, "Timeout 30 s")).to_be(true)
	app:click('#advanced >> role:button "Advanced options"')
	app:frames(30)
	expect(app:state("details")).to_be(false)
	expect(shows(app, "Timeout 30 s")).to_be(false)
	-- One of its own: closed at first, opened by its header.
	app:click('#closed >> role:button "Request headers"')
	app:frames(30)
	expect(shows(app, "Accept: */*")).to_be(true)
end)

-- `@<n> #id x,y wxh` lines of `app:tree()`, by id.
local function boxes(tree: string): { [string]: { x: number, y: number, w: number, h: number } }
	local out = {}
	for id, x, y, w, h in string.gmatch(tree, "#([%w-]+) (%-?[%d.]+),(%-?[%d.]+) ([%d.]+)x([%d.]+)") do
		out[id] = { x = tonumber(x) :: number, y = tonumber(y) :: number, w = tonumber(w) :: number, h = tonumber(h) :: number }
	end
	return out
end

test("a skeleton is three 10-point rows 8 apart by default, one row once sized", function()
	local app = mount(FIXTURE)
	local b = boxes(app:tree())
	-- 3 × 10 + 2 × 8.
	expect(b["skeleton-3"].h).to_be(46)
	expect(b["skeleton-1"].h).to_be(10)
end)

test("the loader is a status named by its label", function()
	local app = mount(FIXTURE)
	expect(app:has('#loader >> role:status "Loading workspace"')).to_be(true)
end)
