-- HzCodeEditor (breakpoints toggled by a click and from the keyboard, the
-- caret row) and HzTerminal (a prompt line's cwd, long lines wrapping).

local FIXTURE = "tests/fixtures/shell_editor.luau"

-- The box of the first node whose tree line holds `needle`.
local function box_of(tree: string, needle: string): { x: number, y: number, w: number, h: number }?
	for line in string.gmatch(tree, "[^\n]+") do
		if string.find(line, needle, 1, true) then
			local x, y, w, h = string.match(line, "(%-?[%d.]+),(%-?[%d.]+) ([%d.]+)x([%d.]+)")
			if x then
				return { x = tonumber(x) :: number, y = tonumber(y) :: number, w = tonumber(w) :: number, h = tonumber(h) :: number }
			end
		end
	end
	return nil
end

test("a click on the gutter toggles a line's breakpoint", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	expect(app:state("bp_text")).to_be("2")
	app:click('role:button "Toggle breakpoint on line 4"')
	expect(app:state("bp_text")).to_be("2,4")
	app:click('role:button "Toggle breakpoint on line 2"')
	expect(app:state("bp_text")).to_be("4")
end)

test("the gutter is one Tab stop: arrows move, Return and Space toggle", function()
	local app = mount(FIXTURE)
	app:click('role:button "Toggle breakpoint on line 1"')
	expect(app:state("bp_text")).to_be("1,2")
	app:key("ArrowDown")
	app:key("Enter")
	expect(app:state("bp_text")).to_be("1")
	app:key("End")
	app:key(" ")
	expect(app:state("bp_text")).to_be("1,4")
	app:key("Home")
	app:key(" ")
	expect(app:state("bp_text")).to_be("4")
end)

test("the caret row is filled and holds the caret, on line 3", function()
	local app = mount(FIXTURE)
	expect(app:count(".hz-editor-caret-row")).to_be(1)
	expect(app:count(".hz-editor-caret")).to_be(1)
	-- Each line is a row of the base line (21), in the order of the code.
	local line2, line3 = box_of(app:tree(), '"Line 2"'), box_of(app:tree(), '"Line 3"')
	expect(line3 and line3.h).to_be(21)
	expect(line2 and line3 and line3.y - line2.y).to_be(21)
end)

test("a prompt line shows the prompt and the cwd", function()
	local app = mount(FIXTURE)
	expect(app:has('"~/kotlin-service"')).to_be(true)
	expect(app:has('"❯"')).to_be(true)
	local prompt = box_of(app:tree(), '"❯"')
	local cwd = box_of(app:tree(), '"~/kotlin-service"')
	expect(prompt and cwd and prompt.y == cwd.y and cwd.x > prompt.x).to_be(true)
end)

test("a long terminal line wraps to lines of 20", function()
	local app = mount(FIXTURE)
	local text = box_of(app:tree(), '"a long line of terminal output')
	expect(text ~= nil).to_be(true)
	expect(text and text.w <= 176).to_be(true)
	expect(text and text.h >= 40 and text.h % 20 == 0).to_be(true)
end)
