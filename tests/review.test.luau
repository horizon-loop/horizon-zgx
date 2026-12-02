-- The review components (HzDiffReview, HzWorkflowGraph, HzInsightCarousel):
-- hunk decisions written back and shown as receipts, the bulk buttons, the
-- unified / split switch; the graph's layout, arrow-key focus and clicks;
-- the carousel's paging and its bounds.

local FIXTURE = "tests/fixtures/review.luau"

-- Whether the node `target` names is focused (the tree marks it).
local function focused(app: any, target: string): boolean
	local line = string.match(app:tree(target), "^[^\n]+") or ""
	return string.find(line, " focused", 1, true) ~= nil
end

local function disabled(app: any, target: string): boolean
	local line = string.match(app:tree(target), "^[^\n]+") or ""
	return string.find(line, " disabled", 1, true) ~= nil
end

local H1 = '"@@ -10,3 +10,2 @@ class InvoiceService"'

test("accepting a hunk writes its status into the files state and shows its receipt", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	expect(app:has('#bound >> "Accepted"')).to_be(false)
	-- The buttons show on hover (web group-hover).
	app:hover(`#bound >> {H1}`)
	app:click('#bound >> role:button "Accept hunk"')
	local files = app:state("files")
	expect(files[1].hunks[1].status).to_be("accepted")
	expect(files[1].hunks[2].status).to_be_nil()
	expect(app:state("decisions")).to_equal({ "1:h1:accepted" })
	-- The hunk is now its receipt; its rows are gone.
	expect(app:has('#bound >> "Accepted"')).to_be(true)
	expect(app:has('#bound >> "Changes in billing/InvoiceService.kt, @@ -10,3 +10,2 @@ class InvoiceService"')).to_be(false)
end)

test("a plain list keeps its decisions itself", function()
	local app = mount(FIXTURE)
	app:hover(`#plain >> {H1}`)
	app:click('#plain >> role:button "Reject hunk"')
	expect(app:state("own_decisions")).to_be(1)
	expect(app:has('#plain >> "Rejected"')).to_be(true)
	expect(app:has('#bound >> "Rejected"')).to_be(false)
end)

test("accept all decides every pending hunk, then turns the bulk buttons off", function()
	local app = mount(FIXTURE)
	expect(disabled(app, '#bound >> role:button "Accept all"')).to_be(false)
	app:hover(`#bound >> {H1}`)
	app:click('#bound >> role:button "Reject hunk"')
	app:click('#bound >> role:button "Accept all"')
	local files = app:state("files")
	expect(files[1].hunks[1].status).to_be("rejected")
	expect(files[1].hunks[2].status).to_be("accepted")
	expect(files[2].hunks[1].status).to_be("accepted")
	expect(#app:state("decisions")).to_be(3)
	expect(app:count('#bound >> "Accepted"')).to_be(2)
	expect(disabled(app, '#bound >> role:button "Accept all"')).to_be(true)
	expect(disabled(app, '#bound >> role:button "Reject all"')).to_be(true)
end)

test("the view switch lays the hunks out split, and back", function()
	local app = mount(FIXTURE)
	local region = '#bound >> "Changes in billing/InvoiceService.kt, @@ -10,3 +10,2 @@ class InvoiceService"'
	expect(app:has(region)).to_be(true)
	app:click('#bound >> role:radio "Split"')
	expect(app:state("view")).to_be("split")
	expect(app:has(region)).to_be(false)
	-- Split: the removal and the addition share a row, side by side.
	local tree = app:tree("#bound")
	local rx, ry = string.match(tree, '"    private val rates: Rates," (%d+),(%d+)')
	local tx, ty = string.match(tree, '"    private val table: RateTable," (%d+),(%d+)')
	expect(rx).never.to_be_nil()
	expect(tx).never.to_be_nil()
	expect(ry).to_be(ty)
	expect(tonumber(tx) > tonumber(rx)).to_be(true)
	app:set_state("view", "unified")
	app:frames(1)
	expect(app:has(region)).to_be(true)
end)

test("the graph ranks nodes by the longest path and centres each rank", function()
	local app = mount(FIXTURE)
	local tree = app:tree("#graph")
	local function at(id: string): (number, number)
		local x, y = string.match(tree, `#flow%-node%-{id} [^\n]- (%-?%d+),(%-?%d+) 212x64`)
		return tonumber(x) :: number, tonumber(y) :: number
	end
	local px, py = at("pr")
	local rx, ry = at("review")
	local tx, ty = at("tests")
	local mx, my = at("merge")
	local cx, cy = at("changes")
	-- Ranks 64 + 60 apart; a single node centred over the pair below.
	expect(ry - py).to_be(124)
	expect(ty - ry).to_be(124)
	expect(my).to_be(cy)
	expect(my - ty).to_be(124)
	expect(px).to_be(rx)
	expect(rx).to_be(tx)
	expect(cx - mx).to_be(240)
	expect(tx - mx).to_be(120)
end)

test("arrow keys move focus along the graph; Return and clicks run on_node_click", function()
	local app = mount(FIXTURE)
	app:click("#flow-node-pr")
	expect(app:state("clicked")).to_be("pr")
	expect(focused(app, "#flow-node-pr")).to_be(true)
	app:key("ArrowDown")
	expect(focused(app, "#flow-node-review")).to_be(true)
	app:key("ArrowDown")
	expect(focused(app, "#flow-node-tests")).to_be(true)
	-- Ahead from a branch: its first follower, the leftmost.
	app:key("ArrowDown")
	expect(focused(app, "#flow-node-merge")).to_be(true)
	app:key("ArrowRight")
	expect(focused(app, "#flow-node-changes")).to_be(true)
	-- Nothing further across: focus stays.
	app:key("ArrowRight")
	expect(focused(app, "#flow-node-changes")).to_be(true)
	app:key("ArrowUp")
	expect(focused(app, "#flow-node-tests")).to_be(true)
	app:key("Enter")
	expect(app:state("clicked")).to_be("tests")
	app:click("#flow-node-changes")
	expect(app:state("clicked")).to_be("changes")
end)

test("the carousel pages forward and back within its bounds", function()
	local app = mount(FIXTURE)
	expect(app:has('#carousel >> "Page 1 of 3"')).to_be(true)
	expect(disabled(app, '#carousel >> role:button "Previous page"')).to_be(true)
	expect(app:has('#carousel >> "METRIC 1"')).to_be(true)
	app:click('#carousel >> role:button "Next page"')
	expect(app:state("page")).to_be(2)
	app:frames(30)
	expect(app:has('#carousel >> "METRIC 4"')).to_be(true)
	expect(app:has('#carousel >> "METRIC 1"')).to_be(false)
	app:click('#carousel >> role:button "Next page"')
	app:frames(30)
	expect(app:state("page")).to_be(3)
	expect(app:has('#carousel >> "Page 3 of 3"')).to_be(true)
	-- The last page holds the one card left; Next is off there.
	expect(app:has('#carousel >> "METRIC 7"')).to_be(true)
	expect(disabled(app, '#carousel >> role:button "Next page"')).to_be(true)
	-- Pressed into its end, focus moved to the current dot.
	expect(focused(app, '#carousel >> role:button "Go to page 3"')).to_be(true)
	app:click('#carousel >> role:button "Previous page"')
	expect(app:state("page")).to_be(2)
	app:click('#carousel >> role:button "Go to page 1"')
	expect(app:state("page")).to_be(1)
	-- A page past the end shows the last.
	app:set_state("page", 9)
	app:frames(30)
	expect(app:has('#carousel >> "Page 3 of 3"')).to_be(true)
end)
