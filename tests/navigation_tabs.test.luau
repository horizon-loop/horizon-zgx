-- Navigation (ZgxNavigation.NavTabs): HzTabs and HzBreadcrumbs, their
-- desktop sizes, keyboard, closing and folding.

local function boxes(tree: string): { [string]: { x: number, y: number, w: number, h: number } }
	local out = {}
	for line in string.gmatch(tree, "[^\n]+") do
		local name = string.match(line, "#([%w-]+) ") or string.match(line, '"([^"]+)"')
		local x, y, w, h = string.match(line, "(%-?[%d.]+),(%-?[%d.]+) ([%d.]+)x([%d.]+)%s*$")
		if name and x and out[name] == nil then
			out[name] = { x = tonumber(x) :: number, y = tonumber(y) :: number, w = tonumber(w) :: number, h = tonumber(h) :: number }
		end
	end
	return out
end

local function fixture(name: string)
	local app = mount(`tests/fixtures/{name}.luau`)
	app:frames(2)
	expect(app:error()).to_be_nil()
	return app
end

test("tabs take the desktop sizes", function()
	local app = fixture("navigation_tabs")
	local b = boxes(app:tree())
	-- Pill md: 28-point tabs in a 3-point well; the panels 12 apart below
	-- it, a hidden one (Overview) keeping its gap as the web's does.
	expect(b.Run.h).to_be(34)
	expect(b["Changes, 12"].h).to_be(28)
	expect(b["Changes panel"].y).to_be(b.Run.y + b.Run.h + 24)
	-- The close button, 16 square, tucked 4 into the tab's trailing padding.
	expect(b["Close Files"].w).to_be(16)
	expect(b["Close Files"].x).to_be(b.Files.x + b.Files.w - 4)
	-- Underline sm: 32 tall.
	expect(b.Alpha.h).to_be(32)
end)

test("the selected tab's panel shows alone", function()
	local app = fixture("navigation_tabs")
	expect(app:has('"Changes panel"')).to_be(true)
	expect(app:has('"Overview panel"')).to_be(false)
	app:click('role:tab "Overview"')
	app:frames(1)
	expect(app:state("tab")).to_be("overview")
	expect(app:has('"Overview panel"')).to_be(true)
	expect(app:has('"Changes panel"')).to_be(false)
end)

test("a disabled tab can't be chosen", function()
	local app = fixture("navigation_tabs")
	app:click('role:tab "Checks"')
	app:frames(1)
	expect(app:state("tab")).to_be("changes")
end)

test("arrows loop over the enabled tabs; Home and End go to the ends", function()
	local app = fixture("navigation_tabs")
	app:click('role:tab "Changes, 12"')
	app:key("ArrowRight")
	expect(app:state("tab")).to_be("files")
	app:key("ArrowRight")
	expect(app:state("tab")).to_be("overview")
	app:key("ArrowLeft")
	expect(app:state("tab")).to_be("files")
	app:key("ArrowLeft")
	expect(app:state("tab")).to_be("changes")
	app:key("Home")
	expect(app:state("tab")).to_be("overview")
	app:key("End")
	expect(app:state("tab")).to_be("files")
	-- Focus follows: the next arrow starts from the tab chosen.
	app:key("ArrowLeft")
	expect(app:state("tab")).to_be("changes")
end)

test("Delete, Backspace and the close button close a closable tab", function()
	local app = fixture("navigation_tabs")
	app:click('role:tab "Changes, 12"')
	app:key("Delete")
	expect(app:state("closed")).to_be("")
	app:key("End")
	app:key("Backspace")
	expect(app:state("closed")).to_be("files")
	app:set_state("closed", "")
	app:key("Delete")
	expect(app:state("closed")).to_be("files")
	app:set_state("closed", "")
	app:click('role:button "Close Files"')
	expect(app:state("closed")).to_be("files")
end)

test("breadcrumbs take the desktop sizes and truncate at 192", function()
	local app = fixture("navigation_breadcrumbs")
	local b = boxes(app:tree())
	expect(b["kotlin-service"].h).to_be(24)
	expect(b.kotlin.h).to_be(24)
	expect(b["a-directory-name-far-too-long-to-show-whole-in-a-crumb"].w).to_be(192)
	-- Not folded under max_items: every crumb shows.
	expect(app:has('"InvoiceService.kt, current page"')).to_be(true)
end)

test("a long path folds its middle into a menu", function()
	local app = fixture("navigation_breadcrumbs")
	-- max_items 4: the first crumb, the fold, the last two.
	expect(app:has('role:button "src"')).to_be(false)
	expect(app:has('role:button "main"')).to_be(false)
	expect(app:has('role:button "kotlin"')).to_be(true)
	app:click('role:button "More path segments"')
	app:frames(2)
	expect(app:has('role:menuitem "src"')).to_be(true)
	expect(app:has('role:menuitem "main"')).to_be(true)
	app:click('role:menuitem "main"')
	app:frames(2)
	expect(app:state("opened")).to_be("main")
end)

test("a crumb with an action runs it by click and keyboard; the current one is no button", function()
	local app = fixture("navigation_breadcrumbs")
	app:click('role:button "kotlin"')
	expect(app:state("opened")).to_be("kotlin")
	app:set_state("opened", "")
	app:key("Enter")
	expect(app:state("opened")).to_be("kotlin")
	expect(app:has('role:button "InvoiceService.kt, current page"')).to_be(false)
end)
