-- HzAccordion, HzStepper and HzProgressSteps (CONTRACT.md, Navigation):
-- toggling single and multiple accordions by pointer and keyboard, the
-- stepper's Next, Back, done-step buttons and Finish, and progress steps
-- keyed by id, restyled in place.

local FIXTURE = "tests/fixtures/navigation_steps.luau"

local function fixture()
	local app = mount(FIXTURE)
	app:frames(2)
	expect(app:error()).to_be_nil()
	return app
end

-- The open values, in order, as one string.
local function open(app: any, key: string): string
	return table.concat(app:state(key), ",")
end

-- The element number of the first node whose line has `text`.
local function element(app: any, text: string): string?
	for line in string.gmatch(app:tree(), "[^\n]+") do
		if string.find(line, text, 1, true) then
			return string.match(line, "@(%d+)")
		end
	end
	return nil
end

-- The tree's line for the first node whose line has `text`.
local function line(app: any, text: string): string
	for l in string.gmatch(app:tree(), "[^\n]+") do
		if string.find(l, text, 1, true) then
			return l
		end
	end
	return ""
end

-- Long enough for an open or a shut to ease out (horizon.duration.3).
local SETTLE = 30

test("a multiple accordion opens and shuts each item on its own", function()
	local app = fixture()
	expect(app:has('"Alpha body"')).to_be(true)
	expect(app:has('"Beta body"')).to_be(false)
	app:click('role:button "Beta"')
	app:frames(SETTLE)
	expect(open(app, "open_multi")).to_be("a,b")
	expect(app:has('"Beta body"')).to_be(true)
	app:click('role:button "Alpha"')
	app:frames(SETTLE)
	expect(open(app, "open_multi")).to_be("b")
	expect(app:has('"Alpha body"')).to_be(false)
	expect(app:has('"Beta body"')).to_be(true)
end)

test("a single accordion keeps at most one open, and the open one shuts again", function()
	local app = fixture()
	app:click('role:button "Yankee"')
	app:frames(SETTLE)
	expect(open(app, "open_single")).to_be("y")
	expect(app:has('"Xray body"')).to_be(false)
	expect(app:has('"Yankee body"')).to_be(true)
	app:click('role:button "Yankee"')
	app:frames(SETTLE)
	expect(open(app, "open_single")).to_be("")
	expect(app:has('"Yankee body"')).to_be(false)
end)

test("accordion headers toggle with Enter and Space; arrows move between them, round the ends", function()
	local app = fixture()
	-- (A click focuses Alpha, and shuts it.)
	app:click('role:button "Alpha"')
	expect(open(app, "open_multi")).to_be("")
	app:key("ArrowDown")
	app:key("Enter")
	expect(open(app, "open_multi")).to_be("b")
	app:key("ArrowDown")
	app:key("Space")
	app:frames(1)
	expect(open(app, "open_multi")).to_be("b,c")
	-- Round the end to Alpha; Home and End.
	app:key("ArrowDown")
	app:key("Enter")
	expect(open(app, "open_multi")).to_be("b,c,a")
	app:key("End")
	app:key("Enter")
	expect(open(app, "open_multi")).to_be("b,a")
	app:key("ArrowUp")
	app:key("Enter")
	expect(open(app, "open_multi")).to_be("a")
	app:key("Home")
	app:key("Enter")
	expect(open(app, "open_multi")).to_be("")
end)

test("the stepper goes Next and Back, back to a done step, never ahead, and finishes", function()
	local app = fixture()
	expect(app:has('"Body one"')).to_be(true)
	expect(string.find(line(app, 'button "Back"'), "disabled", 1, true) ~= nil).to_be(true)
	app:click('role:button "Next"')
	app:frames(SETTLE)
	expect(app:state("step")).to_be(2)
	expect(app:has('"Body two"')).to_be(true)
	expect(app:has('"Body one"')).to_be(false)
	-- A step ahead is not a button to it.
	app:click('role:button "Three"')
	expect(app:state("step")).to_be(2)
	app:click('role:button "Next"')
	app:frames(SETTLE)
	expect(app:state("step")).to_be(3)
	-- No child for the third: its description, else "Step 3 of 3".
	expect(app:has('"Step 3 of 3"')).to_be(true)
	expect(app:has('role:button "Next"')).to_be(false)
	app:click('role:button "Finish"')
	expect(app:state("finished")).to_be(1)
	expect(app:state("step")).to_be(3)
	app:click('role:button "Back"')
	expect(app:state("step")).to_be(2)
	-- The done step's node goes back to it.
	app:click('role:button "One, Completed"')
	expect(app:state("step")).to_be(1)
end)

test("progress steps are keyed by id: a step written in place keeps its row", function()
	local app = fixture()
	expect(app:has('role:listitem "Compile (In progress)"')).to_be(true)
	local compile = element(app, 'listitem "Compile')
	local deps = element(app, 'listitem "Resolve dependencies')
	expect(compile ~= nil).to_be(true)
	app:set_state("build", {
		{ id = "deps", label = "Resolve dependencies", status = "done" },
		{ id = "compile", label = "Compile", status = "done" },
		{ id = "test", label = "Run tests", status = "error" },
		{ id = "package", label = "Package", status = "pending" },
	})
	app:frames(SETTLE)
	expect(app:has('role:listitem "Compile (Completed)"')).to_be(true)
	expect(app:has('role:listitem "Run tests (Failed)"')).to_be(true)
	expect(app:has('role:listitem "Package (Pending)"')).to_be(true)
	expect(element(app, 'listitem "Compile')).to_be(compile)
	expect(element(app, 'listitem "Resolve dependencies')).to_be(deps)
	-- The new last step numbers itself 4.
	expect(app:has('"4"')).to_be(true)
end)
