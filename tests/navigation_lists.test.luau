-- The navigation lists (CONTRACT.md: HzTree, HzTrackList, HzSessionList):
-- desktop sizes, the tree's keyboard (moves, Right and Left, Return,
-- typeahead and its 0.7 s window), keyed rows keeping their element as
-- groups open and close, the roving lists' keys, selection and activation,
-- and the one highlight under the hovered row.

-- `@<n> <role> "<name>" x,y wxh` lines of `app:tree()`, by name.
type Box = { n: number, x: number, y: number, w: number, h: number }
local function rows(tree: string, role: string): { [string]: Box }
	local out = {}
	for n, name, x, y, w, h in string.gmatch(tree, `@(%d+) {role} "([^"]*)" (%-?[%d.]+),(%-?[%d.]+) ([%d.]+)x([%d.]+)`) do
		out[name] = {
			n = tonumber(n) :: number,
			x = tonumber(x) :: number,
			y = tonumber(y) :: number,
			w = tonumber(w) :: number,
			h = tonumber(h) :: number,
		}
	end
	return out
end

local FIXTURE = "tests/fixtures/navigation_lists.luau"

test("tree rows are row tall, indented 12 + 16 a level, with guides under open groups", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	local tree = app:tree()
	local r = rows(tree, "treeitem")
	-- size.row is 26; rows inside a group meet, top-level entries are a point apart.
	expect(r["src"].h).to_be(26)
	expect(r["App.kt"].y).to_be(r["src"].y + 26)
	expect(r["build"].y).to_be(r["lib"].y + 26 + 1)
	-- The chevrons start 12 in at depth 0 and 28 at depth 1.
	local chevrons = {}
	for x in string.gmatch(tree, "\n    @%d+ button (%-?[%d.]+),") do
		table.insert(chevrons, tonumber(x))
	end
	expect(chevrons[1] - r["src"].x).to_be(12)
	expect(chevrons[2] - r["src"].x).to_be(28)
	-- One guide segment per row inside the open `src`.
	expect(app:count(".hz-tree-guide")).to_be(4)
	-- Statuses are named; the selection is marked.
	expect(app:has('role:treeitem "Api.kt (modified)"')).to_be(true)
	expect(app:has('role:treeitem "Old.kt (deleted)"')).to_be(true)
	-- (One selection fill in each of the fixture's three selecting lists.)
	expect(app:count(".hz-row-selected")).to_be(3)
end)

test("tree keys: moves, Right enters, Left goes to the parent, Return activates", function()
	local app = mount(FIXTURE)
	app:click('role:treeitem "App.kt"')
	expect(app:state("tree_sel")).to_be("app")
	app:key("ArrowDown")
	expect(app:state("tree_sel")).to_be("api")
	app:key("ArrowDown")
	app:key("ArrowDown")
	expect(app:state("tree_sel")).to_be("lib")
	-- Right opens a closed group, then enters it.
	app:key("ArrowRight")
	expect((app:state("tree_open") :: any).lib).to_be(true)
	app:key("ArrowRight")
	expect(app:state("tree_sel")).to_be("util")
	-- Left goes to the parent, then closes it, then goes up again.
	app:key("ArrowLeft")
	expect(app:state("tree_sel")).to_be("lib")
	app:key("ArrowLeft")
	expect((app:state("tree_open") :: any).lib).to_be_nil()
	app:key("ArrowLeft")
	expect(app:state("tree_sel")).to_be("src")
	-- End and Up skip the disabled `build`.
	app:key("End")
	expect(app:state("tree_sel")).to_be("rules")
	app:key("ArrowUp")
	app:key("ArrowUp")
	expect(app:state("tree_sel")).to_be("lib")
	app:key("Home")
	expect(app:state("tree_sel")).to_be("src")
	app:key("Enter")
	expect(app:state("activated")).to_be("tree:src")
	-- The keyboard's row draws the focus ring; a click takes it away.
	expect(app:count(".hz-row-ring")).to_be(1)
	app:click('role:treeitem "README.md"')
	expect(app:count(".hz-row-ring")).to_be(0)
	-- A disabled row takes no click.
	app:click('role:treeitem "build"')
	expect(app:state("tree_sel")).to_be("readme")
end)

test("tree typeahead builds a word for 0.7 s, then starts again", function()
	local app = mount(FIXTURE)
	app:click('role:treeitem "README.md"')
	-- A first letter searches after the current row.
	app:key("r")
	expect(app:state("tree_sel")).to_be("rules")
	-- A second within the window builds "re", searched from the current row.
	app:key("e")
	expect(app:state("tree_sel")).to_be("readme")
	-- "rer" matches nothing: the selection stays.
	app:key("r")
	expect(app:state("tree_sel")).to_be("readme")
	-- Past 0.7 s the word is gone: "r" is a first letter again.
	app:frames(45)
	app:key("r")
	expect(app:state("tree_sel")).to_be("rules")
	app:frames(45)
	app:key("r")
	expect(app:state("tree_sel")).to_be("readme")
end)

test("opening and closing a group inserts and removes rows in place", function()
	local app = mount(FIXTURE)
	local before = rows(app:tree(), "treeitem")
	expect(before["Util.kt"]).to_be_nil()
	app:double_click('role:treeitem "lib"')
	expect(app:state("activated")).to_be("tree:lib")
	expect((app:state("tree_open") :: any).lib).to_be(true)
	app:frames(2)
	local opened = rows(app:tree(), "treeitem")
	expect(opened["Util.kt"]).never.to_be_nil()
	-- Every other row keeps its element; the rows below move down a row.
	for _, name in { "src", "App.kt", "Api.kt (modified)", "lib", "build", "README.md", "rules.md" } do
		expect(opened[name].n).to_be(before[name].n)
	end
	expect(opened["README.md"].y).to_be(before["README.md"].y + 26)
	expect(app:count(".hz-tree-guide")).to_be(4 + 2)
	-- Closing `src` removes its five rows; the rest stay.
	app:set_state("tree_open", { lib = true })
	app:frames(2)
	local closed = rows(app:tree(), "treeitem")
	expect(closed["App.kt"]).to_be_nil()
	expect(closed["Util.kt"]).to_be_nil()
	expect(closed["README.md"].n).to_be(before["README.md"].n)
	expect(closed["build"].y).to_be(closed["src"].y + 26 + 1)
	expect(app:count(".hz-tree-guide")).to_be(0)
end)

test("one raised highlight follows the hovered row", function()
	local app = mount(FIXTURE)
	expect(app:count(".hz-glide")).to_be(0)
	app:hover('role:treeitem "App.kt"')
	expect(app:count(".hz-glide")).to_be(1)
	app:hover('role:option "beta, ~/beta"')
	app:frames(20)
	-- The tree's left with the pointer; the track list's row has it.
	expect(app:count(".hz-glide")).to_be(1)
	app:hover('role:option "alpha, ~/alpha"')
	app:frames(20)
	expect(app:count(".hz-glide")).to_be(1)
	-- A disabled row takes none.
	app:hover('role:option "gamma"')
	app:frames(20)
	local g = app:tree()
	expect(app:count(".hz-glide")).to_be(1)
	expect(g).never.to_be_nil()
end)

test("track list rows are list-row tall (dense: row) and rove over the enabled rows", function()
	local app = mount(FIXTURE)
	local r = rows(app:tree(), "option")
	expect(r["alpha, ~/alpha"].h).to_be(36)
	expect(r["One"].h).to_be(26)
	app:click('role:option "alpha, ~/alpha"')
	expect(app:state("track_sel")).to_be("alpha")
	-- Arrows move the focus, not the selection; gamma is skipped; the ends clamp.
	app:key("ArrowDown")
	app:key("ArrowDown")
	expect(app:state("track_sel")).to_be("alpha")
	app:key("ArrowDown")
	app:key(" ")
	expect(app:state("track_sel")).to_be("delta")
	expect(app:count(".hz-row-ring")).to_be(1)
	app:key("Home")
	app:key("Enter")
	expect(app:state("track_sel")).to_be("alpha")
	expect(app:state("activated")).to_be("track:alpha")
	-- A double click activates.
	app:double_click('role:option "beta, ~/beta"')
	expect(app:state("activated")).to_be("track:beta")
	expect(app:state("track_sel")).to_be("beta")
	-- A disabled row neither selects nor activates.
	app:click('role:option "gamma"')
	expect(app:state("track_sel")).to_be("beta")
end)

test("session rows: dot, title, waiting badge, branch and counts; keys and clicks select", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	expect(app:has('role:heading "Sessions"')).to_be(true)
	expect(app:count(".hz-session-waiting")).to_be(1)
	expect(app:count(".hz-session-branch")).to_be(1)
	expect(app:has('"+4"')).to_be(true)
	expect(app:has('"−1"')).to_be(true)
	local r = rows(app:tree(), "option")
	-- 8 above and below, an 18 title line, 4 between, an 18 meta line.
	expect(r["Refactor rates, Done, rates, now"].h).to_be(56)
	expect(r["Approve export, Waiting for you, Unread, 2m"].h).to_be(34)
	-- A click selects.
	app:click('role:option "Fix test, Error, 1h"')
	expect(app:state("session_sel")).to_be("s3")
	-- Up moves the focus without selecting; Return selects it; no wrap.
	app:key("ArrowUp")
	expect(app:state("session_sel")).to_be("s3")
	app:key("Enter")
	expect(app:state("session_sel")).to_be("s2")
	app:key("Home")
	app:key("ArrowUp")
	app:key(" ")
	expect(app:state("session_sel")).to_be("s1")
	app:key("End")
	app:key("ArrowDown")
	app:key("Enter")
	expect(app:state("session_sel")).to_be("s3")
	app:click('role:button "New session"')
	expect(app:state("news")).to_be(1)
end)

test("the gallery's navigation list stories mount", function()
	local app = mount()
	expect(app:error()).to_be_nil()
	for _, id in { "tree", "tree-flat", "track-list", "track-list-dense", "session-list" } do
		expect(app:has(`~"{id} ·"`)).to_be(true)
	end
end)
