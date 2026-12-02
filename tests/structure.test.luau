-- The structure components (CONTRACT.md: HzListGroup and HzRow, HzCard,
-- HzSectionLabel, HzTabBar): desktop sizes, hairlines between rows, keyed
-- rows changing in place, actions and tab selection.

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

test("rows are list-row tall, grow for a subtitle, and inset their text", function()
	local app = mount("tests/fixtures/structure.luau")
	expect(app:error()).to_be_nil()
	local b = boxes(app:tree())
	-- size.list_row is 36; a title and subtitle (18 + 16) and 8 above and below make 50.
	expect(b.b.h).to_be(36)
	expect(b.a.h).to_be(50)
	expect(b["lead-row"].h).to_be(36)
	-- The group is a column of rows with no gap.
	expect(b.b.y).to_be(b.a.y + b.a.h)
	expect(b.keyed.h).to_be(50 + 36 + 36)
end)

test("every row after a group's first draws one hairline", function()
	local app = mount("tests/fixtures/structure.luau")
	-- Keyed: b and c; static: the plain row.
	expect(app:count(".hz-row-hairline")).to_be(3)
end)

test("keyed rows keep their element as the list changes", function()
	local app = mount("tests/fixtures/structure.luau")
	local before = boxes(app:tree())
	app:set_state("files", {
		{ id = "b", title = "Beta" },
		{ id = "c", title = "Gamma" },
		{ id = "d", title = "Delta" },
	})
	app:frames(2)
	local after = boxes(app:tree())
	expect(after.a).to_be_nil()
	-- The same nodes, moved up; the new row built.
	expect(after.b.n).to_be(before.b.n)
	expect(after.c.n).to_be(before.c.n)
	expect(after.d).never.to_be_nil()
	expect(after.b.y).to_be(before.a.y)
	-- b is first now: it loses its hairline, d gains one.
	expect(app:count(".hz-row-hairline")).to_be(3)
	-- An edited item updates its own row.
	app:set_state("files", {
		{ id = "b", title = "Beta 2" },
		{ id = "c", title = "Gamma" },
		{ id = "d", title = "Delta" },
	})
	app:frames(2)
	expect(app:has('"Beta 2"')).to_be(true)
	expect(boxes(app:tree()).c.n).to_be(before.c.n)
end)

test("a row with an action is a button that runs it", function()
	local app = mount("tests/fixtures/structure.luau")
	expect(app:has('role:button "Inbox"')).to_be(true)
	app:click("#lead-row")
	expect(app:state("pressed")).to_be(1)
	-- A row without one is not a button.
	expect(app:has('role:button "Version"')).to_be(false)
end)

test("a card pads its content by its padding", function()
	local app = mount("tests/fixtures/structure.luau")
	local tree = app:tree()
	local b = boxes(tree)
	local tx, ty = string.match(tree, 'text "Build" (%-?[%d.]+),(%-?[%d.]+)')
	-- padding md is 16 (space.16).
	expect(tonumber(tx) :: number - b.card.x).to_be(16)
	expect(tonumber(ty) :: number - b.card.y).to_be(16)
end)

test("a section label is a heading in caps", function()
	local app = mount("tests/fixtures/structure.luau")
	expect(app:has('role:heading "Recent"')).to_be(true)
	expect(app:has('"RECENT"')).to_be(true)
end)

test("tabs share the bar, key tall, and choosing one selects it", function()
	local app = mount("tests/fixtures/structure.luau")
	local tree = app:tree()
	local b = boxes(tree)
	-- 40 tabs (size.key) in a tray with 6 of padding (space.6).
	expect(b.tabs.h).to_be(52)
	local w = {}
	for tw, th in string.gmatch(tree, 'tab "%w+" %-?[%d.]+,%-?[%d.]+ ([%d.]+)x([%d.]+)') do
		table.insert(w, tonumber(tw))
		expect(tonumber(th)).to_be(40)
	end
	expect(#w).to_be(3)
	expect(w[1]).to_be(w[3])
	app:click('role:tab "Settings"')
	expect(app:state("tab")).to_be(3)
	expect(app:count(".hz-tab-thumb")).to_be(1)
end)

test("the gallery's structure stories mount", function()
	local app = mount()
	expect(app:error()).to_be_nil()
	for _, id in { "list-group", "card-elevations", "card-footer", "section-label", "large-title", "nav-bar", "tab-bar" } do
		expect(app:has(`~"{id} ·"`)).to_be(true)
	end
end)

test("an interactive card lifts a point on hover and runs its action", function()
	local app = mount("tests/fixtures/structure.luau")
	local y = boxes(app:tree())["live-card"].y
	app:hover("#live-card")
	app:frames(2)
	expect(boxes(app:tree())["live-card"].y).to_be(y - 1)
	app:click("#live-card")
	expect(app:state("opened")).to_be(1)
	expect(app:has('role:button "Open"')).to_be(true)
end)

test("a nav bar is key tall and its back button calls on_back", function()
	local app = mount("tests/fixtures/structure.luau")
	expect(boxes(app:tree()).nav.h).to_be(40)
	app:click('role:button "Back"')
	expect(app:state("backs")).to_be(1)
	expect(app:has('role:heading "Settings"')).to_be(true)
end)
