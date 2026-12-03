-- HorizonUI's display and feedback renderers (horizon/a2ui/render/horizon/display.luau) on an
-- A2UI surface (tests/fixtures/a2ui_display.luau): props mapped as views.tsx maps them, bound
-- props following the data, actions sent by name (none of these carries item metadata).

local FIXTURE = "tests/fixtures/a2ui_display.luau"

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

local function mounted()
	local app = mount(FIXTURE)
	-- Every component in one column, all of it on screen.
	app:resize(1200, 2000)
	app:frames(2)
	expect(app:error()).to_be_nil()
	expect(app:state("errors")).to_be(0)
	return app
end

test("a2ui display: every component draws, nothing unsupported or reported", function()
	local app = mounted()
	expect(shows(app, "Unsupported component")).to_be(false)
	expect(sent_containing(app, '"error"')).to_be_nil()
end)

test("a2ui display: Badge shows its bound label; Tag its label, dot and remove button", function()
	local app = mounted()
	expect(app:has('"Deploying"')).to_be(true)
	expect(app:has('"frontend"')).to_be(true)
	expect(app:has('"backend"')).to_be(true)
	expect(app:has('role:button "Remove frontend"')).to_be(true)
	expect(app:has('role:button "Remove backend"')).to_be(false)
	app:click('role:button "Remove frontend"')
	app:frames(2)
	expect(sent_containing(app, '"name":"untag"') ~= nil).to_be(true)
end)

test("a2ui display: ResourceChip is a button with onClick; disabled sends nothing", function()
	local app = mounted()
	expect(app:has('"HU"')).to_be(true)
	app:click('role:button "horizon-ui"')
	app:frames(2)
	local text = sent_containing(app, '"name":"open_repo"')
	expect(text ~= nil).to_be(true)
	expect(text).never.to_contain("horizonui")
	app:click('role:button "archived-repo"')
	app:frames(2)
	expect(sent_containing(app, '"name":"open_off"')).to_be_nil()
end)

test("a2ui display: Avatar, AvatarStack (max, +N), StatusPill", function()
	local app = mounted()
	expect(app:has('role:img "Katherine Johnson"')).to_be(true)
	expect(app:has('"KJ"')).to_be(true)
	expect(app:has('role:img "Ada Lovelace"')).to_be(true)
	expect(app:has('role:img "Grace Hopper"')).to_be(false)
	expect(app:has('"+1"')).to_be(true)
	expect(app:has('"SYNCED · 2M AGO"')).to_be(true)
end)

test("a2ui display: DeltaPill and Stat take delta in percent", function()
	local app = mounted()
	expect(app:has('"1.2k"')).to_be(true)
	expect(app:has('"12.4%"')).to_be(true)
	expect(app:has('"TOKENS TODAY"')).to_be(true)
	expect(app:has('"184,203"')).to_be(true)
	expect(app:has('"tok"')).to_be(true)
	expect(app:has('"3.5%"')).to_be(true)
	expect(app:has('role:img "Trend"')).to_be(true)
end)

test("a2ui display: ProgressBar shows its label and percent; indeterminate hides the percent", function()
	local app = mounted()
	expect(app:has('"Indexing"')).to_be(true)
	expect(app:has('"30%"')).to_be(true)
	expect(app:has('role:img "Indexing, 30 percent"')).to_be(true)
	expect(app:has('"Waiting"')).to_be(true)
	expect(app:has('role:img "Waiting, in progress"')).to_be(true)
end)

test("a2ui display: bound props follow the data", function()
	local app = mounted()
	app:set_state("push", 1)
	app:frames(3)
	expect(app:has('"Deployed"')).to_be(true)
	expect(app:has('"Deploying"')).to_be(false)
	expect(app:has('"75%"')).to_be(true)
	expect(app:has('"8.0%"') or app:has('"8%"')).to_be(true)
	expect(app:has('role:img "Alan Turing"')).to_be(true)
	expect(app:has('role:img "Ada Lovelace"')).to_be(false)
end)

test("a2ui display: InlineAlert and Banner; dismissing sends onDismiss and closes", function()
	local app = mounted()
	expect(app:has('role:alert')).to_be(true)
	expect(shows(app, "You are over budget.")).to_be(true)
	expect(shows(app, "Maintenance at noon.")).to_be(true)
	app:click('role:button "Details"')
	app:frames(2)
	expect(sent_containing(app, '"name":"details"') ~= nil).to_be(true)
	app:click('role:button "Dismiss"')
	app:frames(30)
	expect(sent_containing(app, '"name":"dismissed"') ~= nil).to_be(true)
	expect(shows(app, "Maintenance at noon.")).to_be(false)
end)

test("a2ui display: EmptyState draws its actions; ErrorCard sends retry and report", function()
	local app = mounted()
	expect(app:has('role:heading "No runs yet"')).to_be(true)
	expect(shows(app, "Start one to see it here.")).to_be(true)
	app:click('role:button "Start run"')
	app:frames(2)
	expect(sent_containing(app, '"name":"start"') ~= nil).to_be(true)
	expect(app:has('"Build failed"')).to_be(true)
	expect(shows(app, "Cannot find RateTable")).to_be(true)
	app:click('role:button "Retry"')
	app:frames(2)
	expect(sent_containing(app, '"name":"retry"') ~= nil).to_be(true)
	app:click('role:button "Report"')
	app:frames(2)
	expect(sent_containing(app, '"name":"report"') ~= nil).to_be(true)
end)
