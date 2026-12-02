-- HzToolbar (one Tab stop, arrows rove between keys, a toggle key, the
-- search opener) and HzSidebar (selection, keyboard focus, opening rows
-- with children, collapsing to the rail, the hover highlight).

type Box = { w: number, h: number }
local function box(tree: string, id: string): Box?
	local w, h = string.match(tree, `#{id} [^\n]-%-?[%d.]+,%-?[%d.]+ ([%d.]+)x([%d.]+)`)
	if not w then
		return nil
	end
	return { w = tonumber(w) :: number, h = tonumber(h) :: number }
end

local FIXTURE = "tests/fixtures/navigation_bars.luau"

test("toolbar arrows rove between its keys; Enter presses the focused one", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	app:click('role:button "Select"')
	expect(app:state("picks")).to_be("a")
	app:key("ArrowRight")
	app:key("Enter")
	expect(app:state("picks")).to_be("ab")
	app:key("ArrowRight")
	app:key("Enter")
	expect(app:state("picks")).to_be("abc")
	app:key("ArrowLeft")
	app:key("ArrowLeft")
	app:key("Enter")
	expect(app:state("picks")).to_be("abca")
	-- End reaches the search pill; Enter opens it.
	app:key("End")
	app:key("Enter")
	expect(app:state("opens")).to_be(1)
end)

test("a toggle key flips its binding", function()
	local app = mount(FIXTURE)
	app:click('role:button "Note"')
	expect(app:state("note")).to_be(true)
	app:click('role:button "Note"')
	expect(app:state("note")).to_be(false)
end)

test("toolbar search opens on a click; md toolbar keys are key tall", function()
	local app = mount(FIXTURE)
	app:click("#search")
	expect(app:state("opens")).to_be(1)
	local b = box(app:tree(), "search")
	expect(b and b.h).to_be(40)
	expect(b and b.w).to_be(230)
end)

test("sidebar rows select on click and are list-row tall", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	app:click('role:button "Runs"')
	expect(app:state("page")).to_be("runs")
	local b = box(app:tree(), "sidebar")
	expect(b and b.w).to_be(240)
end)

test("sidebar keyboard: arrows, Home/End, Return selects, Right/Left open and close", function()
	local app = mount(FIXTURE)
	app:click('role:button "Agents"')
	app:key("ArrowDown") -- Evals
	app:key("ArrowRight")
	expect(app:has('role:button "Smoke"')).to_be(true)
	app:key("ArrowDown") -- Smoke
	app:key("Enter")
	expect(app:state("page")).to_be("smoke")
	-- Left on a child goes to its parent; Left again closes it.
	app:key("ArrowLeft")
	app:key("ArrowLeft")
	expect(app:has('role:button "Smoke"')).to_be(false)
	-- Return on a row with children opens it, rather than selecting it.
	app:key("Enter")
	expect(app:has('role:button "Smoke"')).to_be(true)
	expect(app:state("page")).to_be("smoke")
	app:key("End")
	app:key(" ")
	expect(app:state("page")).to_be("chat")
	app:key("Home")
	app:key("Enter")
	expect(app:state("page")).to_be("agents")
end)

test("collapsing makes a 48 wide rail of the rows with icons", function()
	local app = mount(FIXTURE)
	app:click('role:button "Evals"')
	expect(app:has('role:button "Smoke"')).to_be(true)
	app:click('role:button "Collapse sidebar"')
	expect(app:state("rail")).to_be(true)
	app:frames(2)
	local b = box(app:tree(), "sidebar")
	expect(b and b.w).to_be(48)
	expect(app:has('role:button "A chat"')).to_be(false)
	expect(app:has('role:button "Smoke"')).to_be(false)
	expect(app:has('role:button "Runs"')).to_be(true)
	app:click('role:button "Expand sidebar"')
	expect(app:state("rail")).to_be(false)
	expect(app:has('role:button "A chat"')).to_be(true)
end)

test("the raised highlight sits under the hovered row, not the active one", function()
	local app = mount(FIXTURE)
	expect(app:count(".hz-sidebar-highlight")).to_be(0)
	app:hover('role:button "Runs"')
	expect(app:count(".hz-sidebar-highlight")).to_be(1)
	app:hover('role:button "Agents"')
	expect(app:count(".hz-sidebar-highlight")).to_be(0)
end)
