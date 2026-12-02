-- Shell pages (ZgxShell.ShellPages): HzProblemsList's summary, groups,
-- keyboard and quick fix; HzSettingsLayout's breadcrumb, search filter and
-- footer. Names start "shell pages:" (`zgx test . "shell pages"`).

local FIXTURE = "tests/fixtures/shell_pages.luau"

local function fixture()
	local app = mount(FIXTURE)
	app:frames(2)
	expect(app:error()).to_be_nil()
	return app
end

local P1 = 'role:treeitem "Error: Cannot find \'lookup\' in RateTable"'
local P2 = 'role:treeitem "Error: Type mismatch: expected Money, found Long"'
local P5 = 'role:treeitem "Info: Unexpected token in JSON at line 14"'

test("shell pages: the summary counts each severity; the pure rules hold", function()
	local app = fixture()
	expect(app:has('"2 errors · 1 warning · 1 info · 1 hint"')).to_be(true)
	-- The summary, keyboard table, breadcrumb path and fuzzy match (the fixture checks them).
	expect(app:state("logic")).to_be("")
end)

test("shell pages: a file row's click closes and opens its group", function()
	local app = fixture()
	expect(app:has(P1)).to_be(true)
	app:click('role:treeitem "InvoiceService.kt"')
	app:frames(1)
	expect(app:has(P1)).to_be(false)
	expect(app:has(P2)).to_be(false)
	expect(app:has(P5)).to_be(true)
	app:click('role:treeitem "InvoiceService.kt"')
	app:frames(1)
	expect(app:has(P1)).to_be(true)
end)

test("shell pages: Left and Right close, open and step into a group; Enter opens a problem", function()
	local app = fixture()
	-- A click on the problem opens it and puts the keyboard there.
	app:click(P5)
	expect(app:state("opened")).to_be("p5")
	app:key("ArrowLeft") -- to its file
	app:key("ArrowLeft") -- closes it
	app:frames(1)
	expect(app:has(P5)).to_be(false)
	app:key("ArrowRight") -- opens it
	app:frames(1)
	expect(app:has(P5)).to_be(true)
	app:key("ArrowRight") -- into it
	app:set_state("opened", "")
	app:key("Enter")
	expect(app:state("opened")).to_be("p5")
	-- Space on a file toggles it.
	app:key("ArrowUp")
	app:key(" ")
	app:frames(1)
	expect(app:has(P5)).to_be(false)
	-- Home and End reach the ends; Down from the first file goes to its first problem.
	app:key("Home")
	app:key("ArrowDown")
	app:set_state("opened", "")
	app:key("Enter")
	expect(app:state("opened")).to_be("p1")
	app:key("End")
	app:key("Enter")
	expect(app:state("opened")).to_be("p7")
end)

test("shell pages: Right on a problem with a fix reaches its lightbulb; Enter applies it", function()
	local app = fixture()
	app:click(P1)
	expect(app:has('role:button "Quick fix: Import RateTable.lookup"')).to_be(true)
	app:key("ArrowRight")
	app:set_state("opened", "")
	app:key("Enter")
	expect(app:state("fixed")).to_be("p1")
	expect(app:state("opened")).to_be("")
	-- Escape comes back to the row: Enter opens it again.
	app:key("Escape")
	app:key("Enter")
	expect(app:state("opened")).to_be("p1")
	-- A problem with no fix keeps focus on its row.
	app:key("ArrowDown")
	app:key("ArrowRight")
	app:set_state("fixed", "")
	app:key("Enter")
	expect(app:state("fixed")).to_be("")
	expect(app:state("opened")).to_be("p2")
end)
test("shell pages: the settings title is the selected page's breadcrumb", function()
	local app = fixture()
	expect(app:has('role:heading "Apollo › Models"')).to_be(true)
	expect(app:text("#page-body")).to_be("Page apollo-models")
	app:click('role:treeitem "Font"')
	app:frames(1)
	expect(app:state("page")).to_be("editor-font")
	expect(app:has('role:heading "Editor › Font"')).to_be(true)
	expect(app:text("#page-body")).to_be("Page editor-font")
end)

test("shell pages: search filters the tree, opens its groups and says when nothing matches", function()
	local app = fixture()
	-- A closed group, so the search's open groups show.
	app:click('role:treeitem "Editor" >> role:button')
	app:frames(1)
	expect(app:has('role:treeitem "Font"')).to_be(false)
	app:type('role:textbox "Search settings"', "font")
	app:frames(1)
	expect(app:state("query")).to_be("font")
	expect(app:has('role:treeitem "Editor"')).to_be(true)
	expect(app:has('role:treeitem "Font"')).to_be(true)
	expect(app:has('role:treeitem "General"')).to_be(false)
	expect(app:has('role:treeitem "Apollo"')).to_be(false)
	-- Toggles are ignored while searching.
	app:click('role:treeitem "Editor" >> role:button')
	app:frames(1)
	expect(app:has('role:treeitem "Font"')).to_be(true)
	app:fill('role:textbox "Search settings"', "zzz")
	app:frames(1)
	expect(app:has('"No settings match “zzz”"')).to_be(true)
	expect(app:has('role:tree "Settings pages"')).to_be(false)
	-- Cleared, the user's closed group is closed again.
	app:fill('role:textbox "Search settings"', "")
	app:frames(1)
	expect(app:has('role:treeitem "Font"')).to_be(false)
	expect(app:has('role:treeitem "Context"')).to_be(true)
end)

test("shell pages: Down in the search field moves into the tree", function()
	local app = fixture()
	app:type('role:textbox "Search settings"', "con")
	app:frames(1)
	-- Focus to the tree ("Apollo", then its "Context"), whose arrows then select.
	app:key("ArrowDown")
	expect(app:state("page")).to_be("apollo-models")
	app:key("ArrowDown")
	app:key("ArrowDown")
	app:frames(1)
	expect(app:state("page")).to_be("apollo-context")
end)

-- Whether the button named `name` reads as disabled.
local function disabled(app: any, name: string): boolean
	for line in string.gmatch(app:tree(), "[^\n]+") do
		if string.find(line, `button "{name}"`, 1, true) then
			return string.find(line, " disabled", 1, true) ~= nil
		end
	end
	return false
end

test("shell pages: Apply is disabled until the page is modified", function()
	local app = fixture()
	expect(disabled(app, "Apply")).to_be(true)
	expect(disabled(app, "OK")).to_be(false)
	expect(app:has('"Modified"')).to_be(false)
	app:set_state("modified", true)
	app:frames(1)
	expect(disabled(app, "Apply")).to_be(false)
	expect(app:has('"Modified"')).to_be(true)
	app:click('role:button "Apply"')
	expect(app:state("applied")).to_be(1)
end)
