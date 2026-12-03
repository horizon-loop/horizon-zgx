-- The web data components and the layout primitives: the gap scale,
-- dividers, the scroll area's cap, the change table hiding unchanged rows,
-- the filtered table's chips (typing, removing, adding from the menu),
-- the minimap's rows and viewport, and the live view's log and controls.

local FIXTURE = "tests/fixtures/web_data.luau"

local function boxes(tree: string): { [string]: { x: number, y: number, w: number, h: number } }
	local out = {}
	for id, x, y, w, h in string.gmatch(tree, "#([%w-]+) [^\n]-(%-?[%d.]+),(%-?[%d.]+) ([%d.]+)x([%d.]+)") do
		out[id] = { x = tonumber(x) :: number, y = tonumber(y) :: number, w = tonumber(w) :: number, h = tonumber(h) :: number }
	end
	return out
end

-- The tree's line for the first node matching `text`.
local function line(app: any, text: string): string
	for l in string.gmatch(app:tree(), "[^\n]+") do
		if string.find(l, text, 1, true) then
			return l
		end
	end
	return ""
end

-- The names in the filtered grid's rows, in order.
local function shown(app: any): string
	local out = {}
	for l in string.gmatch(app:tree("#filtered"), "[^\n]+") do
		local name = string.match(l, '^%s*@%d+ option "(%a+Test)')
		if name then
			table.insert(out, name)
		end
	end
	return table.concat(out, ",")
end

test("rules: gap steps, entry keys, chip matching", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	expect(app:state("logic_failures")).to_be("")
end)

test("HzStack spaces by its step, HzInline justifies", function()
	local app = mount(FIXTURE)
	local b = boxes(app:tree())
	expect(b["stack-b"].y - (b["stack-a"].y + b["stack-a"].h)).to_be(12)
	expect(b["inline-b"].x + b["inline-b"].w - b["inline-a"].x).to_be(400)
end)

test("dividers are hairlines; the scroll area caps its height", function()
	local app = mount(FIXTURE)
	local b = boxes(app:tree())
	expect(b["rule"].h).to_be(1)
	expect(b["split"].h).to_be(24)
	expect(app:has('#dividers >> "TODAY"')).to_be(true)
	expect(b["scroller"].h).to_be(60)
end)

test("the change table hides unchanged rows when told", function()
	local app = mount(FIXTURE)
	expect(app:count("#changes >> .hz-change-row")).to_be(3)
	expect(app:has('#changes >> "region"')).to_be(true)
	app:set_state("unchanged", false)
	app:frames(2)
	expect(app:count("#changes >> .hz-change-row")).to_be(2)
	expect(app:has('#changes >> "region"')).to_be(false)
end)

test("filter chips narrow the grid; typing, removing and adding from the menu", function()
	local app = mount(FIXTURE)
	expect(shown(app)).to_be("PaymentGatewayTest,RateTableTest")
	app:fill('#filtered >> role:textbox "Owner filter value"', "ada")
	app:frames(2)
	expect(shown(app)).to_be("InvoiceServiceTest")
	expect(app:state("chips")[1].value).to_be("ada")
	app:click('#filtered >> role:button "Remove filter Owner"')
	app:frames(2)
	expect(#app:state("chips")).to_be(0)
	expect(shown(app)).to_be("InvoiceServiceTest,PaymentGatewayTest,LedgerMigrationTest,RateTableTest")
	-- "+ Filter", then a column: a "contains" chip for it.
	app:click('#filtered >> role:button "Filter"')
	app:frames(10)
	app:click('role:menuitem "Test"')
	app:frames(20)
	app:frames(10)
	local chips = app:state("chips")
	expect(#chips).to_be(1)
	expect(chips[1].field).to_be("name")
	expect(chips[1].op).to_be("contains")
	app:type('#filtered >> role:textbox "Test filter value"', "Le")
	app:frames(2)
	expect(app:state("chips")[1].value).to_be("Le")
	expect(shown(app)).to_be("LedgerMigrationTest,RateTableTest") -- "Le" in "Ledger" and "Table"
end)

test("no match shows the grid's empty state", function()
	local app = mount(FIXTURE)
	app:set_state("chips", { { id = "x", field = "name", op = "contains", value = "zzz" } })
	app:frames(2)
	expect(app:has('#filtered >> "No rows match these filters"')).to_be(true)
end)

test("the minimap draws a row a line, and its viewport while it has one", function()
	local app = mount(FIXTURE)
	-- Five lines and the empty one after the last newline.
	expect(app:count("#minimap >> .hz-minimap-row")).to_be(6)
	expect(app:count("#minimap >> .hz-minimap-viewport")).to_be(1)
	-- The box is 8 in, the bars 3 a line (a 2-point bar and its gap).
	local map = boxes(app:tree())["minimap"]
	expect(map.h).to_be(8 + 6 * 3 + 8)
	app:set_state("view", nil)
	app:frames(2)
	expect(app:count("#minimap >> .hz-minimap-viewport")).to_be(0)
end)

test("the live view logs, announces, and gates its controls by state", function()
	local app = mount(FIXTURE)
	expect(app:has('#live >> "LIVE"')).to_be(true)
	expect(app:has('#live >> "45%"')).to_be(true)
	app:click('#live >> role:button "Pause"')
	expect(app:state("paused")).to_be(1)
	expect(string.find(line(app, 'button "Take over"'), "disabled", 1, true) == nil).to_be(true)
	local log = table.clone(app:state("log"))
	table.insert(log, { time = "10:42:19", text = "Selected the Pro row" })
	app:set_state("log", log)
	app:frames(30)
	expect(app:has('#live >> "Selected the Pro row"')).to_be(true)
	-- Done: no LIVE badge; Pause, Take over and Stop disabled.
	expect(app:has('#done >> "LIVE"')).to_be(false)
	local done = app:tree("#done")
	for _, name in { "Pause", "Take over", "Stop" } do
		local l = string.match(done, `[^\n]*button "{name}"[^\n]*`) or ""
		expect(string.find(l, "disabled", 1, true) ~= nil).to_be(true)
	end
end)
