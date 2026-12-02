-- The composite components (CONTRACT.md: HzSheet, HzToast, HzComposer,
-- HzActionBar, HzCodeBlock): toast timers on the test's clock (frames are
-- 1/60 s), the composer's send key, the sheet's dismissal, Copy, the action
-- bar's equal buttons and the tokenizer. Idle frames once the toast stack
-- empties: harness/tests/composite.rs.

local function boxes(tree: string): { [string]: { x: number, y: number, w: number, h: number } }
	local out = {}
	for id, x, y, w, h in string.gmatch(tree, "#([%w-]+) [^\n]-(%-?[%d.]+),(%-?[%d.]+) ([%d.]+)x([%d.]+)") do
		out[id] = { x = tonumber(x) :: number, y = tonumber(y) :: number, w = tonumber(w) :: number, h = tonumber(h) :: number }
	end
	return out
end

local FIXTURE = "tests/fixtures/composite.luau"

-- Whether `text` shows: a closed modal keeps its content, hidden.
local function shows(app: any, text: string): boolean
	for line in string.gmatch(app:tree(), "[^\n]+") do
		if string.find(line, `"{text}"`, 1, true) and not string.find(line, " hidden", 1, true) then
			return true
		end
	end
	return false
end
local SECOND = 60 -- frames

test("a toast goes when its time is up, not before", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	app:click("#show-fast >> role:button")
	expect(app:has('"Saved"')).to_be(true)
	app:frames(SECOND * 0.9)
	expect(app:has('"Saved"')).to_be(true)
	-- 1 s, then its 120 ms fade.
	app:frames(SECOND * 0.4)
	expect(app:has('"Saved"')).to_be(false)
end)

test("the default duration is horizon.toast.duration (5 s)", function()
	local app = mount(FIXTURE)
	app:click("#show-default >> role:button")
	app:frames(SECOND * 4.8)
	expect(app:has('"Pushed 3 commits"')).to_be(true)
	app:frames(SECOND * 0.5)
	expect(app:has('"Pushed 3 commits"')).to_be(false)
end)

test("a toast under the pointer waits, and goes once it leaves", function()
	local app = mount(FIXTURE)
	app:click("#show-fast >> role:button")
	app:frames(SECOND * 0.5)
	app:hover('"Saved"')
	app:frames(SECOND * 3)
	expect(app:has('"Saved"')).to_be(true)
	app:hover("#composer")
	-- What it had left (at most its second), then the fade.
	app:frames(SECOND * 1.3)
	expect(app:has('"Saved"')).to_be(false)
end)

test("showing a toast again under its id starts its clock again", function()
	local app = mount(FIXTURE)
	app:click("#show-fast >> role:button")
	app:frames(SECOND * 0.8)
	app:click("#show-fast >> role:button")
	app:frames(SECOND * 0.8)
	expect(app:has('"Saved"')).to_be(true)
	expect(app:count('"Saved"')).to_be(1)
	app:frames(SECOND * 0.5)
	expect(app:has('"Saved"')).to_be(false)
end)

test("a kept toast stays until dismissed; its action runs and dismisses it", function()
	local app = mount(FIXTURE)
	app:click("#show-stay >> role:button")
	app:frames(SECOND * 10)
	expect(app:has('"Build failed"')).to_be(true)
	app:click('role:button "Open log"')
	expect(app:state("acted")).to_be(1)
	app:frames(SECOND * 0.3)
	expect(app:has('"Build failed"')).to_be(false)
	app:click("#show-stay >> role:button")
	app:frames(SECOND * 0.5) -- (it rises in over horizon.duration.3)
	app:click('role:button "Dismiss notification"')
	app:frames(SECOND * 0.3)
	expect(app:has('"Build failed"')).to_be(false)
end)

test("Return sends and empties the text, Shift-Return starts a line, nothing sends nothing", function()
	local app = mount(FIXTURE)
	app:key("Enter")
	app:click('role:textbox "Message"')
	app:key("Enter")
	expect(app:state("sends")).to_be(0)
	app:type('role:textbox "Message"', "Fix the build")
	app:key("shift+Enter")
	expect(app:state("draft")).to_be("Fix the build\n")
	app:type('role:textbox "Message"', "now")
	app:key("Enter")
	expect(app:state("sends")).to_be(1)
	expect(app:state("draft")).to_be("")
end)

test("Send is off while there is nothing to send", function()
	local app = mount(FIXTURE)
	app:click('role:button "Send"')
	expect(app:state("sends")).to_be(0)
	app:type('role:textbox "Message"', "hi")
	app:click('role:button "Send"')
	expect(app:state("sends")).to_be(1)
end)

test("a sheet opens on its modal, and Escape and Close dismiss it", function()
	local app = mount(FIXTURE)
	expect(shows(app, "Sheet body")).to_be(false)
	app:click("#open-sheet >> role:button")
	app:frames(SECOND * 0.5)
	expect(shows(app, "Sheet body")).to_be(true)
	-- Against the window's right edge, full height, horizon.sheet.width wide.
	local panel = string.match(app:tree(), '\n%s*@%d+ dialog "Settings" ([%d.]+,[%d.]+ [%d.]+x[%d.]+)\n%s*@%d+ dialog')
	expect(panel).to_be("780,0 420x900")
	app:key("Escape")
	app:frames(SECOND * 0.5)
	expect(shows(app, "Sheet body")).to_be(false)
	expect(app:state("sheet_open")).to_be(false)
	expect(app:state("dismissals")).to_be(1)
	app:click("#open-sheet >> role:button")
	app:frames(SECOND * 0.5)
	app:click('role:button "Close"')
	app:frames(SECOND * 0.5)
	expect(shows(app, "Sheet body")).to_be(false)
	expect(app:state("dismissals")).to_be(2)
end)

test("a sheet that isn't dismissible stays on Escape", function()
	local app = mount(FIXTURE)
	app:click("#open-locked >> role:button")
	app:frames(SECOND * 0.5)
	app:key("Escape")
	app:frames(SECOND * 0.5)
	expect(shows(app, "Locked body")).to_be(true)
	expect(shows(app, "Close")).to_be(false)
end)

test("Copy writes the code and reads Copied for a while", function()
	local app = mount(FIXTURE)
	app:click('#code >> role:button "Copy code"')
	expect(app:clipboard()).to_be("val a = 1")
	expect(app:has('#code >> "Copied"')).to_be(true)
	app:frames(SECOND * 1.6)
	expect(app:has('#code >> "Copied"')).to_be(false)
	expect(app:has('#code >> "Copy"')).to_be(true)
end)

test("a code block's long line scrolls sideways, its rows a line each", function()
	local app = mount(FIXTURE)
	local tree = app:tree("#code-diff")
	local block = boxes(app:tree())["code-diff"]
	local sx, sw, sh = string.match(tree, "scroll (%-?[%d.]+),[%-%d.]+ ([%d.]+)x([%d.]+)")
	expect(tonumber(sx)).to_be(block.x)
	expect(tonumber(sw)).to_be(block.w)
	-- A hunk header (a line and 6 above and below), then two lines.
	expect(tonumber(sh)).to_be(32 + 20 + 20)
	local lx, lw = string.match(tree, 'text "val a = listOf[^"]*" (%-?[%d.]+),[%-%d.]+ ([%d.]+)x')
	expect(tonumber(lx) + tonumber(lw) > block.x + block.w).to_be(true)
	expect(app:error()).to_be_nil()
end)

test("the action bar's two buttons share its width", function()
	local app = mount(FIXTURE)
	local tree = app:tree("#action-bar")
	local widths = {}
	for w, h in string.gmatch(tree, 'button "[^"]*" [%-%d.]+,[%-%d.]+ ([%d.]+)x([%d.]+)') do
		table.insert(widths, { w = tonumber(w), h = tonumber(h) })
	end
	expect(#widths).to_be(2)
	expect(widths[1].w).to_be(widths[2].w)
	-- Large buttons (size.control_lg) in a tray 8 in: 36 + 16.
	expect(widths[1].h).to_be(36)
	expect(boxes(app:tree())["action-bar"].h).to_be(52)
end)

test("the tokenizer round-trips every language and classifies Kotlin", function()
	local app = mount(FIXTURE)
	expect(app:state("syntax_ok")).to_be(true)
	expect(app:state("kotlin_kinds")).to_be("val:keyword =:operator 42:number // x:comment")
end)
