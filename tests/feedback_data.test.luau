-- The feedback and data components (HzBanner, HzInlineAlert, HzErrorCard,
-- HzPropertyGrid, HzTimeline, HzStatusDot, HzDataGrid, HzResourceTable):
-- HzDataGridLogic's rules, sorting, selection, keyboard, resizing and
-- virtualised rows, the banner's dismissal, the error card's trace and
-- Copy, the property grid's groups and editing, the timeline's live list.

local FIXTURE = "tests/fixtures/feedback_data.luau"
local SECOND = 60 -- frames

local function boxes(tree: string): { [string]: { x: number, y: number, w: number, h: number } }
	local out = {}
	for id, x, y, w, h in string.gmatch(tree, "#([%w-]+) [^\n]-(%-?[%d.]+),(%-?[%d.]+) ([%d.]+)x([%d.]+)") do
		out[id] = { x = tonumber(x) :: number, y = tonumber(y) :: number, w = tonumber(w) :: number, h = tonumber(h) :: number }
	end
	return out
end

-- The first data row's text, as the grid shows it now.
local function first_row(app: any, grid: string): string?
	local inside = false
	for line in string.gmatch(app:tree(), "[^\n]+") do
		if string.find(line, `#{grid} `, 1, true) then
			inside = true
		elseif inside then
			local text = string.match(line, '^%s*@%d+ option "([^"]+)"')
			if text then
				return text
			end
		end
	end
	return nil
end

-- A node's box by its accessible name and role ("columnheader", "Duration").
local function box(app: any, role: string, name: string): { x: number, w: number }?
	for line in string.gmatch(app:tree(), "[^\n]+") do
		local x, w = string.match(line, `{role} "{name}" (%-?[%d.]+),%-?[%d.]+ ([%d.]+)x`)
		if x then
			return { x = tonumber(x) :: number, w = tonumber(w) :: number }
		end
	end
	return nil
end

test("HzDataGridLogic: sort cycle, ordering, selection, widths, viewport", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	expect(app:state("logic_failures")).to_be("")
end)

test("a grid of 2000 rows builds only those in view", function()
	local app = mount(FIXTURE)
	app:frames(10)
	local built = app:count("#grid >> .hz-grid-row")
	expect(built > 0).to_be(true)
	expect(built < 40).to_be(true)
	expect(first_row(app, "grid")).to_be("Test1 37")
end)

test("a sortable header cycles ascending, descending, unsorted", function()
	local app = mount(FIXTURE)
	app:click('#grid >> role:button "Duration"')
	expect(app:state("sort_text")).to_be("ms asc")
	expect(first_row(app, "grid")).to_be("Test1000 0")
	app:click('#grid >> role:button "Duration"')
	expect(app:state("sort_text")).to_be("ms desc")
	-- 999 ms: rows 27, 1027 (i * 37 % 1000); stable, the first of them first.
	expect(first_row(app, "grid")).to_be("Test27 999")
	app:click('#grid >> role:button "Duration"')
	expect(app:state("sort_text")).to_be("none")
	expect(first_row(app, "grid")).to_be("Test1 37")
	app:click('#grid >> role:button "Test"')
	app:click('#grid >> role:button "Test"')
	-- Descending, numeric-aware: Test2000 first (as text, Test999 would be).
	expect(first_row(app, "grid")).to_be("Test2000 0")
end)

test("select all, one row's box, and Space on the focused row", function()
	local app = mount(FIXTURE)
	app:click('#grid >> role:checkbox "Select all rows"')
	expect(app:state("picked_count")).to_be(2000)
	app:click('#grid >> role:checkbox "Select Test2"')
	expect(app:state("picked_count")).to_be(1999)
	app:click('#grid >> role:checkbox "Select all rows"')
	expect(app:state("picked_count")).to_be(2000)
	app:click('#grid >> role:checkbox "Select all rows"')
	expect(app:state("picked_count")).to_be(0)
	app:click('#grid >> role:option "Test3 111"')
	app:key(" ")
	expect(app:state("picked_count")).to_be(1)
	expect(app:state("picked")[1]).to_be("r3")
end)

test("a click or Return activates a row; the arrows move along them", function()
	local app = mount(FIXTURE)
	app:click('#grid >> role:option "Test1 37"')
	expect(app:state("activated")).to_be("r1")
	app:key("ArrowDown")
	app:key("ArrowDown")
	app:key("Enter")
	expect(app:state("activated")).to_be("r3")
	app:key("End")
	app:frames(5)
	app:key("Enter")
	expect(app:state("activated")).to_be("r2000")
end)

test("a resize handle steps its column with the arrows", function()
	local app = mount(FIXTURE)
	local before = box(app, "columnheader", "Duration")
	expect(before ~= nil).to_be(true)
	app:click('#grid >> "Resize Duration"')
	app:key("ArrowRight")
	app:key("ArrowRight")
	app:frames(2)
	local after = box(app, "columnheader", "Duration") :: any
	expect(after.w).to_be((before :: any).w + 16)
	for _ = 1, 20 do
		app:key("ArrowLeft")
	end
	app:frames(2)
	expect((box(app, "columnheader", "Duration") :: any).w).to_be(60)
end)

test("an empty grid says so", function()
	local app = mount(FIXTURE)
	expect(app:has('#empty >> "No results"')).to_be(true)
end)

test("the resource table shows each status's label", function()
	local app = mount(FIXTURE)
	expect(app:has('#resources >> "Healthy"')).to_be(true)
	expect(app:has('#resources >> "Syncing"')).to_be(true)
	expect(first_row(app, "resources")).to_be("billing-api service Healthy 3 min ago -")
end)

test("dismissing the banner calls on_dismiss and collapses it away", function()
	local app = mount(FIXTURE)
	expect(app:has('#banner >> role:status')).to_be(true)
	app:click('#banner >> role:button "Dismiss"')
	expect(app:state("dismissed")).to_be(1)
	app:frames(SECOND)
	expect(app:has('#banner >> role:status')).to_be(false)
	expect(boxes(app:tree()).banner.h).to_be(0)
end)

test("a danger alert is announced as an alert", function()
	local app = mount(FIXTURE)
	expect(app:has('#alert >> role:alert')).to_be(true)
end)

test("the error card's trace opens and Copy reads Copied a while", function()
	local app = mount(FIXTURE)
	expect(app:has('#error >> "  at price"')).to_be(false)
	app:click('#error >> role:button "Stack trace"')
	expect(app:has('#error >> "  at price"')).to_be(true)
	app:click('#error >> role:button "Copy"')
	expect(app:clipboard()).to_be("RateTable.kt:42\n  at price")
	expect(app:has('#error >> "Copied"')).to_be(true)
	app:frames(SECOND * 1.6)
	expect(app:has('#error >> "Copied"')).to_be(false)
end)

test("a property group folds; an editable value commits on Return", function()
	local app = mount(FIXTURE)
	expect(app:has('#props >> "2.4 GB"')).to_be(true)
	app:click('#props >> role:button "Runtime"')
	expect(app:has('#props >> "2.4 GB"')).to_be(false)
	app:click('#props >> role:button "Runtime"')
	expect(app:has('#props >> "2.4 GB"')).to_be(true)
	app:click('#props >> role:button "Name"')
	app:fill('#props >> role:textbox "Name"', "ledger")
	app:key("Enter")
	expect(app:state("edits")).to_be("Name=ledger")
	expect(app:has('#props >> "ledger"')).to_be(true)
end)

test("a timeline over a list state takes events in place", function()
	local app = mount(FIXTURE)
	expect(app:count("#timeline >> .hz-timeline-event")).to_be(2)
	app:set_state("events", {
		{ id = "build", title = "Build", time = "12:01:19", status = "done" },
		{ id = "deploy", title = "Deploy", status = "done" },
		{ id = "smoke", title = "Smoke test", status = "pending" },
	})
	app:frames(SECOND)
	expect(app:count("#timeline >> .hz-timeline-event")).to_be(3)
	expect(app:has('#timeline >> role:listitem "Pending: Smoke test"')).to_be(true)
	expect(app:has('#timeline >> role:listitem "Completed: Deploy"')).to_be(true)
end)
