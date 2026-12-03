-- HorizonUI's structure components on an A2UI surface (horizon/a2ui/render/horizon/structure.luau),
-- as views.tsx maps them: props drawn, two-way props written back (Tree `selected`, DataGrid
-- `selected`, Stepper `current`), item actions with their metadata (`nodeId`, `rowId`), data
-- changes followed (tests/fixtures/a2ui_structure.luau).

local FIXTURE = "tests/fixtures/a2ui_structure.luau"

local function sent_containing(app, needle: string): string?
	for _, text in app:state("sent") do
		if string.find(text, needle, 1, true) then
			return text
		end
	end
	return nil
end

local function shows(app, text: string): boolean
	return app:has(`~"{text}"`)
end

test("a2ui structure: every component draws its props", function()
	local app = mount(FIXTURE)
	app:frames(2)
	expect(app:state("errors")).to_be(0)
	for _, text in {
		-- PropertyGrid: rows, a group header.
		"Region",
		"eu-west-1",
		"Owner",
		-- Timeline
		"Deployed",
		"12:00",
		"Verifying",
		-- Tree: `expanded` opens src at first.
		"main.rs",
		"README.md",
		-- ResourceTable
		"api-gateway",
		"Healthy",
		"12 MB",
		-- DataGrid
		"Alpha",
		"Beta",
		"Runs",
		-- ProgressSteps
		"Build",
		"Test",
		-- Accordion: `value` opens Logs at first.
		"Logs",
		"Environment",
		"Log body",
		-- Stepper: step 0's child.
		"Plan",
		"Apply",
		"Plan body",
	} do
		if not shows(app, text) then
			print(`missing: {text}`)
		end
		expect(shows(app, text)).to_be(true)
	end
	expect(shows(app, "Env body")).to_be(false)
	expect(shows(app, "Apply body")).to_be(false)
	expect(sent_containing(app, '"error"')).to_be_nil()
end)

test("a2ui structure: Tree writes the selection back and activates with nodeId", function()
	local app = mount(FIXTURE)
	app:frames(2)
	app:click('role:treeitem "README.md"')
	app:frames(2)
	expect((app:state("model") :: any).sel).to_be("readme")
	app:key("Enter")
	app:frames(2)
	local text = sent_containing(app, '"name":"open"')
	expect(text ~= nil).to_be(true)
	expect(text).to_contain('"nodeId":"readme"')
end)

test("a2ui structure: DataGrid writes selected ids back and activates with rowId", function()
	local app = mount(FIXTURE)
	app:frames(2)
	app:click('role:checkbox "Select all rows"')
	app:frames(2)
	local picked = (app:state("model") :: any).picked
	expect(#picked).to_be(2)
	app:click('role:option "Beta 7"')
	app:frames(2)
	local text = sent_containing(app, '"name":"row"')
	expect(text ~= nil).to_be(true)
	expect(text).to_contain('"rowId":"x2"')
end)

test("a2ui structure: Stepper writes current (0-based) and finishes", function()
	local app = mount(FIXTURE)
	app:frames(2)
	app:click('role:button "Next"')
	app:frames(2)
	expect((app:state("model") :: any).step).to_be(1)
	expect(shows(app, "Apply body")).to_be(true)
	app:click('role:button "Finish"')
	app:frames(2)
	expect(sent_containing(app, '"name":"finish"') ~= nil).to_be(true)
end)

test("a2ui structure: Accordion is single; ProgressSteps follow the data", function()
	local app = mount(FIXTURE)
	app:frames(2)
	app:click('role:button "Environment"')
	app:frames(30)
	expect(shows(app, "Env body")).to_be(true)
	expect(shows(app, "Log body")).to_be(false)
	app:set_state("push", 1)
	app:frames(2)
	expect(shows(app, "Deploy")).to_be(true)
end)
