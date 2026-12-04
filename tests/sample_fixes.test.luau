-- The library changes the IDE sample (samples/ide) brought: HzDockPanel
-- `scrolls = false`, HzTerminal `follow`, HzEditorTabs `on_reorder`,
-- HzSheet `width`, and A2UI's basic TextField named by its FormField
-- (tests/fixtures/sample_fixes.luau).

local FIXTURE = "tests/fixtures/sample_fixes.luau"

local function box(app, target: string): { x: number, y: number, w: number, h: number }
	local line = app:tree(target)
	local x, y, w, h = string.match(line, "(%-?%d+),(%-?%d+) (%d+)x(%d+)")
	return { x = tonumber(x) :: number, y = tonumber(y) :: number, w = tonumber(w) :: number, h = tonumber(h) :: number }
end

test("dock panel: with scrolls = false its child fills the body", function()
	local app = mount(FIXTURE)
	app:frames(2)
	local panel = box(app, "#panel")
	local filler = box(app, "#filler")
	-- The body is what the header leaves: far more than a 0-tall scroll content.
	expect(filler.h > panel.h / 2).to_be(true)
	expect(filler.y + filler.h <= panel.y + panel.h).to_be(true)
end)

test("terminal: follow keeps the newest line in view", function()
	local app = mount(FIXTURE)
	app:frames(2)
	app:set_state("lines", (function()
		local out = {}
		for i = 1, 41 do
			table.insert(out, { text = `line {i}` })
		end
		return out
	end)())
	app:frames(4)
	local console = box(app, "#console")
	local last = box(app, '#console >> "line 41"')
	expect(last.y + last.h <= console.y + console.h + 1).to_be(true)
end)

test("editor tabs: on_reorder moves a dragged tab", function()
	local app = mount(FIXTURE)
	app:frames(2)
	app:drag('role:tab "A.kt"', 'role:tab "C.kt"')
	app:frames(2)
	expect(app:state("tabs")[1].id).never.to_be("a")
end)

test("sheet: width sets a right sheet's width", function()
	local app = mount(FIXTURE)
	app:set_state("sheet_open", true)
	app:frames(30)
	expect(box(app, "#sheet-body").w > 560).to_be(true)
end)

test("a2ui: a TextField in a FormField is named by the form field's label", function()
	local app = mount(FIXTURE)
	app:frames(2)
	expect(app:has('#form >> role:textbox "Branch"')).to_be(true)
end)
