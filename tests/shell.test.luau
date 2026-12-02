-- The shell components (CONTRACT.md, Shell): split pane sizes, dragging and
-- keys; dock bars, editor tabs, status and title bars, the app frame's tool
-- windows. Fixture: tests/fixtures/shell.luau.

-- `@<n> #id x,y wxh` lines of `app:tree()`, by id, with the node number.
type Box = { n: number, x: number, y: number, w: number, h: number }
local function boxes(tree: string): { [string]: Box }
	local out = {}
	for n, id, x, y, w, h in string.gmatch(tree, "@(%d+) #([%w-]+) [^\n]-(%-?[%d.]+),(%-?[%d.]+) ([%d.]+)x([%d.]+)") do
		out[id] = {
			n = tonumber(n) :: number,
			x = tonumber(x) :: number,
			y = tonumber(y) :: number,
			w = tonumber(w) :: number,
			h = tonumber(h) :: number,
		}
	end
	return out
end

local FIXTURE = "tests/fixtures/shell.luau"

test("shell stories: every story mounts at its size", function()
	local app = mount("tests/fixtures/shell_stories.luau")
	expect(app:error()).to_be_nil()
	-- (One subtree each: the whole tree's listing stops short of the last.)
	local function box(id: string): Box
		return boxes(app:tree(`#{id}`))[id]
	end
	expect(box("app-frame").w).to_be(1000)
	expect(box("title-bar").h).to_be(44)
	expect(box("status-bar").h).to_be(30)
	expect(box("path-bar").h).to_be(28)
end)

test("split pane: the fixed pane takes its size, the other the rest", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	local b = boxes(app:tree())
	-- Padded 12 a side: 200 wide gives 176 of content.
	expect(b["split-first"].w).to_be(200 - 24)
	-- 800 less 200 and the 1-point divider, padded.
	expect(b["split-second"].w).to_be(800 - 200 - 1 - 24)
	-- Fixed second, bare (no padding), 6-point gap.
	expect(b["split2-second"].w).to_be(100)
	expect(b["split2-first"].w).to_be(800 - 100 - 6)
end)

test("split pane: arrow keys step the divider 16, Home and End jump to min and max", function()
	local app = mount(FIXTURE)
	app:key("Tab")
	app:key("ArrowRight")
	expect(app:state("split")).to_be(216)
	app:key("ArrowLeft")
	app:key("ArrowLeft")
	expect(app:state("split")).to_be(184)
	app:key("End")
	expect(app:state("split")).to_be(320)
	app:key("Home")
	expect(app:state("split")).to_be(120)
	-- Fixed second: the right arrow shrinks the sized pane.
	app:key("Tab")
	app:key("ArrowRight")
	expect(app:state("split2")).to_be(84)
end)

test("split pane: dragging the divider resizes within min and max", function()
	local app = mount(FIXTURE)
	-- Onto the far right: past max.
	app:drag('role:slider "Resize sidebar"', "#split2-second")
	expect(app:state("split")).to_be(320)
	-- Back onto the first pane's middle (about 160 from the left): the
	-- pointer's travel, unclamped.
	app:drag('role:slider "Resize sidebar"', "#split-first")
	local s = app:state("split") :: number
	expect(s > 150 and s < 170).to_be(true)
end)

test("split pane: a collapsed pane hides with its divider and comes back", function()
	local app = mount(FIXTURE)
	app:set_state("folded", true)
	app:frames(30)
	local b = boxes(app:tree())
	expect(app:has('role:slider "Resize folded"')).to_be(false)
	expect(b["folded-second"].w).to_be(800)
	app:set_state("folded", false)
	app:frames(30)
	b = boxes(app:tree())
	expect(b["folded-first"].w).to_be(160)
end)

test("editor tabs: a click selects, the close button closes, a pinned tab can't", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	app:click('role:tab "B.kt, unsaved changes"')
	expect(app:state("active")).to_be("b")
	-- The selected clean tab shows its close button at rest; a dirty one its dot.
	app:click('role:tab "A.kt"')
	expect(app:has('role:button "Close A.kt"')).to_be(true)
	app:click('role:button "Close A.kt"')
	expect(app:state("closed")).to_be("a")
	expect(app:has('role:tab "A.kt"')).to_be(false)
	expect(app:has('role:button "Close C.md"')).to_be(false)
end)

test("editor tabs: Delete closes the focused tab and focus moves to its neighbour", function()
	local app = mount(FIXTURE)
	app:click('role:tab "A.kt"')
	app:key("Delete")
	expect(app:state("closed")).to_be("a")
	-- Focus went to B: Delete closes it too.
	app:key("Delete")
	expect(app:state("closed")).to_be("b")
	-- C is pinned: it stays.
	app:key("Delete")
	expect(app:has('role:tab "C.md"')).to_be(true)
end)

test("dock bar: one active item; clicking it again closes it", function()
	local app = mount(FIXTURE)
	app:click('#dock >> role:button "Files"')
	expect(app:state("presses")).to_be("files:false")
	app:click('#dock >> role:button "Issues, 3"')
	expect(app:state("presses")).to_be("issues:true")
	app:click('#dock >> role:button "Files"')
	expect(app:state("presses")).to_be("files:true")
end)

test("run control: the chip's menu picks a configuration", function()
	local app = mount(FIXTURE)
	app:click('#run >> role:button "InvoiceServiceTest, configuration"')
	app:click('"RateTableTest"')
	expect(app:state("config")).to_be("RateTableTest")
end)

test("app frame: stripes toggle the panels, the bottom tool switches, Hide collapses", function()
	local app = mount(FIXTURE)
	expect(app:has('#frame >> role:heading "Console"')).to_be(true)
	-- Issues while the console shows: the tool switches, the panel stays.
	app:click('#frame >> role:button "Issues"')
	local tools = app:state("tools") :: any
	expect(tools.bottom_open).to_be(true)
	expect(tools.bottom_tool).to_be("issues")
	expect(app:has('#frame >> role:heading "Issues"')).to_be(true)
	-- Pressing it again closes the panel.
	app:click('#frame >> role:button "Issues"')
	expect((app:state("tools") :: any).bottom_open).to_be(false)
	-- The left panel's Hide button calls on_hide and collapses the slot.
	app:click('#frame >> role:button "Hide"')
	expect(app:state("hides")).to_be(1)
	expect((app:state("tools") :: any).left_open).to_be(false)
	app:frames(30)
	expect(app:has('#frame >> role:heading "Project"')).to_be(false)
	-- Files opens it again.
	app:click('#frame >> role:button "Files"')
	expect((app:state("tools") :: any).left_open).to_be(true)
end)

test("app frame: F6 moves focus region to region", function()
	local app = mount(FIXTURE)
	app:click('#frame >> role:button "Project kotlin-service"')
	app:key("F6")
	-- The left stripe: its first button takes focus; Return presses it.
	app:key("Enter")
	expect((app:state("tools") :: any).left_open).to_be(false)
end)

test("status bar: the demo bar's path and items", function()
	local app = mount(FIXTURE)
	expect(app:has('#frame >> "42:18"')).to_be(true)
	expect(app:has('#frame >> "UTF-8"')).to_be(true)
	expect(app:has('#frame >> "feature/rate-table"')).to_be(true)
	expect(app:has('#frame >> "InvoiceService.kt"')).to_be(true)
end)
