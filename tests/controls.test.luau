-- The controls: desktop sizes from the tokens, keyboard and pointer
-- behaviour, value-or-state bindings.

local function boxes(tree: string): { [string]: { x: number, y: number, w: number, h: number } }
	local out = {}
	for id, x, y, w, h in string.gmatch(tree, "#([%w-]+) [^\n]-(%-?[%d.]+),(%-?[%d.]+) ([%d.]+)x([%d.]+)") do
		out[id] = { x = tonumber(x) :: number, y = tonumber(y) :: number, w = tonumber(w) :: number, h = tonumber(h) :: number }
	end
	return out
end

local function fixture()
	local app = mount("tests/fixtures/controls.luau")
	app:frames(2)
	expect(app:error()).to_be_nil()
	return app
end

test("controls take the desktop sizes", function()
	local app = fixture()
	local b = boxes(app:tree())
	-- Buttons: control_sm/md/lg 26/30/36; an icon button is square.
	expect(b.go.h).to_be(30)
	expect(b.sm.h).to_be(26)
	expect(b.lg.h).to_be(36)
	-- The id names the focusable button node itself (its tooltip kept).
	expect(string.find(app:tree(), '#icon button "Settings"', 1, true) ~= nil).to_be(true)
	expect(b.icon.w).to_be(30)
	expect(b.icon.h).to_be(30)
	-- Segmented md: 24-point items in a 3-point well.
	expect(b.seg.h).to_be(30)
	-- Switch tracks: md 36×20, sm 28×16.
	expect(b["small-switch"].w).to_be(28)
	expect(b["small-switch"].h).to_be(16)
	-- Chip control_md, tag the Badge's 22, fields 34 and 40.
	expect(b.chip.h).to_be(30)
	expect(b.tag.h).to_be(22)
	expect(b.field.h).to_be(34)
	expect(b.field.w).to_be(240)
	expect(b.pill.h).to_be(40)
end)

test("a button acts on click, Enter and Space; disabled and loading ones don't", function()
	local app = fixture()
	app:click("#go")
	expect(app:state("clicks")).to_be(1)
	app:key("Enter")
	expect(app:state("clicks")).to_be(2)
	app:key("Space")
	app:frames(1)
	expect(app:state("clicks")).to_be(3)
	app:click("#busy")
	expect(app:state("clicks")).to_be(3)
	expect(app:has('role:button "Off"')).to_be(true)
	app:click("#icon")
	expect(app:state("clicks")).to_be(4)
end)

test("the segmented control selects by click and keyboard, 1-based", function()
	local app = fixture()
	expect(app:has('role:radio "Code"')).to_be(true)
	app:click('role:radio "Preview"')
	expect(app:state("view")).to_be(3)
	app:key("ArrowLeft")
	app:key("Enter")
	expect(app:state("view")).to_be(2)
	app:key("ArrowLeft")
	app:key("Space")
	app:frames(1)
	expect(app:state("view")).to_be(1)
end)

test("the switch toggles by click, its title, Space and Enter", function()
	local app = fixture()
	app:click('role:switch "Wrap lines"')
	expect(app:state("wrap")).to_be(true)
	app:click('"Wrap lines"')
	expect(app:state("wrap")).to_be(false)
	app:click('role:switch "Wrap lines"')
	app:key("Space")
	app:frames(1)
	expect(app:state("wrap")).to_be(false)
	app:key("Enter")
	expect(app:state("wrap")).to_be(true)
end)

test("a switch without a state keeps its own", function()
	local app = fixture()
	app:click("#small-switch")
	app:frames(1)
	expect(string.find(app:tree("#small-switch"), " checked", 1, true) ~= nil).to_be(true)
end)

test("the field writes its text and submits on Return", function()
	local app = fixture()
	app:type('role:textbox "Search"', "horizon")
	expect(app:state("query")).to_be("horizon")
	app:key("Enter")
	expect(app:state("submitted")).to_be("horizon")
	-- Without a text binding: the placeholder only, no text box.
	expect(app:has('role:textbox "Find"')).to_be(false)
end)

test("the chip acts and tags are not interactive", function()
	local app = fixture()
	app:click("#chip")
	expect(app:state("clicks")).to_be(1)
	expect(app:has('role:button "Passing"')).to_be(false)
end)
