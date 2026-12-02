-- HzBlueprint (CONTRACT.md, Agent components): the layout equals the
-- web algorithm's (blueprintLayout.ts) for the demo diagram, step
-- navigation, opening and closing levels, zoom buttons.

-- What blueprintLayout.ts gives for the same diagrams (horizon-ui's
-- DEMO_BLUEPRINT and gpui's release diagram), written out as the fixture
-- writes its own: run with node/tsx at horizon-ui 2026-12.
local WEB = {
	wide = {
		size = "794x362",
		nodes = "n:model 28,50 124x52; n:sdk 28,146 124x52; n:tools 206,50 138x52; n:stream 210,146 130x52; n:processor 458,146 124x52; n:registry 630,146 124x52; n:data 455,254 130x52; n:views 630,254 124x52",
		groups = "g:host 16,16 148x194 1 2 2 false; g:client 434,78 344x240 1 5 4 false; g:renderer 446,112 320x98 2 2 2 false",
		ports = "",
		edges = "n:model>n:sdk|M90 102 L90 146|90,124 emit()|data; n:sdk>n:stream|M152 172 L210 172|181,172 JSONL|data; n:model>n:tools|M152 76 L206 76|179,76 call|async; n:stream>n:processor|M340 172 L458 172|399,172 createSurface|data; n:processor>n:registry|M582 172 L630 172|606,172 type|data; n:registry>n:views|M692 198 L692 254|692,226 Question|dependency; n:processor>n:data|M520 198 L520 254|520,226 update|data; n:data>n:stream|M455 280 L283 280 Q275 280 275 272 L275 198|365,280 userAction|async",
		outline = "16,16 148x194; 206,50 138x52; 210,146 130x52; 434,78 344x240",
	},
	client = {
		size = "772x254",
		nodes = "n:processor 246,50 124x52; n:registry 246,146 124x52; n:data 442,50 130x52; n:views 445,146 124x52",
		groups = "g:renderer 234,16 148x194 2 2 2 false",
		ports = "p:in:stream 16,63 128x26 in from SSE stream; p:out:stream 656,63 100x26 out to SSE stream",
		edges = "p:in:stream>n:processor|M144 76 L246 76|195,76 createSurface|data; n:processor>n:registry|M308 102 L308 146|308,124 type|data; n:registry>n:views|M370 172 L445 172|407.5,172 Question|dependency; n:processor>n:data|M370 76 L442 76|406,76 update|data; n:data>p:out:stream|M572 76 L656 76|614,76 userAction|async",
		outline = "16,63 128x26; 234,16 148x194; 442,50 130x52; 445,146 124x52; 656,63 100x26",
	},
	renderer = {
		size = "736x158",
		nodes = "n:processor 246,16 124x52; n:registry 430,16 124x52",
		groups = "",
		ports = "p:in:stream 16,29 128x26 in from SSE stream; p:out:data 442,88 100x26 out to Data model; p:out:views 626,29 94x26 out to HorizonUI",
		edges = "p:in:stream>n:processor|M144 42 L246 42|195,42 createSurface|data; n:processor>n:registry|M370 42 L430 42|400,42 type|data; n:registry>p:out:views|M554 42 L626 42|590,42 Question|dependency; n:processor>p:out:data|M370 42 L398 42 Q406 42 406 50 L406 93 Q406 101 414 101 L442 101|406,71.5 update|data",
		outline = "16,29 128x26; 246,16 124x52; 430,16 124x52; 442,88 100x26; 626,29 94x26",
	},
	narrow = {
		size = "316x330",
		nodes = "n:tools 14,110 138x52; n:stream 172,110 130x52",
		groups = "g:host 21,14 124x52 1 2 2 true; g:client 175,234 124x52 1 5 4 true",
		ports = "",
		edges = "g:host>n:stream|M83 66 L83 80 Q83 88 91 88 L229 88 Q237 88 237 96 L237 110|160,88 JSONL|data; g:host>n:tools|M83 66 L83 110|83,88 call|async; n:stream>g:client|M247 162 L247 234|247,183.6 createSurface|data; g:client>n:stream|M227 234 L227 162|227,212.4 userAction|async",
		outline = "21,14 124x52; 14,110 138x52; 172,110 130x52; 175,234 124x52",
	},
	narrowClient = {
		size = "348x392",
		nodes = "n:processor 26,118 124x52; n:registry 198,118 124x52; n:data 23,226 130x52; n:views 198,226 124x52",
		groups = "g:renderer 14,84 320x98 2 2 2 false",
		ports = "p:in:stream 24,14 128x26 in from SSE stream; p:out:stream 38,322 100x26 out to SSE stream",
		edges = "p:in:stream>n:processor|M88 40 L88 118|88,79 createSurface|data; n:processor>n:registry|M150 144 L198 144|174,144 type|data; n:registry>n:views|M260 170 L260 226|260,198 Question|dependency; n:processor>n:data|M88 170 L88 226|88,198 update|data; n:data>p:out:stream|M88 278 L88 322|88,300 userAction|async",
		outline = "24,14 128x26; 14,84 320x98; 23,226 130x52; 198,226 124x52; 38,322 100x26",
	},
	release = {
		size = "595x350",
		nodes = "n:push 16,50 124x52; n:agent 206,50 150x52; n:tests 212.5,146 137x52; n:queue 422,146 145x52; n:db 432.5,242 124x52",
		groups = "g:ci 194,16 174x194 1 2 2 false; g:cloud 410,112 169x194 1 2 2 false",
		ports = "",
		edges = "n:push>n:agent|M140 76 L206 76|173,76 webhook|async; n:agent>n:tests|M281 102 L281 146|281,124 run|data; n:tests>n:queue|M349.5 172 L422 172|385.75,172 enqueue|data; n:queue>n:db|M495 198 L495 242|495,220 record|dependency",
		outline = "16,50 124x52; 194,16 174x194; 410,112 169x194",
	},
	releaseNarrow = {
		size = "152x302",
		nodes = "n:push 14,14 124x52",
		groups = "g:ci 14,110 124x52 1 2 2 true; g:cloud 14,206 124x52 1 2 2 true",
		ports = "",
		edges = "n:push>g:ci|M76 66 L76 110|76,88 webhook|async; g:ci>g:cloud|M76 162 L76 206|76,184 enqueue|data",
		outline = "14,14 124x52; 14,110 124x52; 14,206 124x52",
	},
}

test("the layout is the web's for the demo diagram, at every level and width", function()
	local app = mount("tests/fixtures/blueprint_layout.luau")
	expect(app:error()).to_be_nil()
	for name, want in WEB do
		for field, text in want do
			expect(`{name}.{field}: {app:state(`{name}.{field}`)}`).to_be(`{name}.{field}: {text}`)
		end
	end
end)

local FIXTURE = "tests/fixtures/blueprint.luau"

test("Next and Back walk the flow's steps, and stop at its ends", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	expect(app:has('"Step 3 of 5"')).to_be(true)
	expect(app:has('"The processor takes the stream\'s message and opens a surface."')).to_be(true)
	app:click('role:button "Next step"')
	expect(app:state("step")).to_be(4)
	expect(app:has('"Step 4 of 5"')).to_be(true)
	app:click('role:button "Next step"')
	app:click('role:button "Next step"')
	expect(app:state("step")).to_be(5)
	app:set_state("step", 1)
	app:frames(1)
	app:click('role:button "Previous step"')
	expect(app:state("step")).to_be(1)
	expect(app:has('"Step 1 of 5"')).to_be(true)
end)

test("a group's label opens it, the breadcrumb and Escape go back up", function()
	local app = mount(FIXTURE)
	app:click('role:button "Open Client app, 4 nodes"')
	expect(app:state("level")).to_be("client")
	expect(app:has('"Client app"')).to_be(true)
	expect(app:has('"from SSE stream"')).to_be(true)
	app:click('role:button "Open Renderer, 2 nodes"')
	expect(app:state("level")).to_be("renderer")
	-- Up one level: the renderer's parent.
	app:click('role:button "Up one level"')
	expect(app:state("level")).to_be("client")
	-- Escape from a focused node goes up again, to the overview.
	app:click('role:button "Function: Processor"')
	expect(app:state("clicked")).to_be("processor")
	app:key("Escape")
	expect(app:state("level")).to_be("")
	expect(app:has('"3 groups · 8 nodes · drag to pan · ⌘ scroll to zoom · double-click a group to open it"')).to_be(true)
end)

test("double-clicking a group opens it; Overview goes back", function()
	local app = mount(FIXTURE)
	app:double_click('role:button "Open Agent host, 2 nodes"')
	expect(app:state("level")).to_be("host")
	app:click('role:button "Overview"')
	expect(app:state("level")).to_be("")
end)

test("the zoom buttons step by 1.2 from the fit, and fit goes back", function()
	local app = mount(FIXTURE)
	-- 784 wide over the overview's 794: fitted at 98.7%.
	expect(app:has('"99%"')).to_be(true)
	app:click('role:button "Zoom in"')
	expect(app:has('"118%"')).to_be(true)
	app:click('role:button "Zoom in"')
	expect(app:has('"142%"')).to_be(true)
	app:click('role:button "Fit to view"')
	expect(app:has('"99%"')).to_be(true)
	app:click('role:button "Zoom out"')
	expect(app:has('"82%"')).to_be(true)
	for _ = 1, 6 do
		app:click('role:button "Zoom out"')
	end
	-- Held at 0.4.
	expect(app:has('"40%"')).to_be(true)
end)

test("keys: + and - zoom, 0 fits, arrows move between nodes", function()
	local app = mount(FIXTURE)
	app:click('role:button "Agent: Model"')
	expect(app:state("clicked")).to_be("model")
	app:key("=")
	expect(app:has('"118%"')).to_be(true)
	app:key("0")
	expect(app:has('"99%"')).to_be(true)
	-- Right of the model is the tool server; Enter clicks it.
	app:key("ArrowRight")
	app:key("Enter")
	expect(app:state("clicked")).to_be("tools")
	app:key("ArrowDown")
	app:key("Enter")
	expect(app:state("clicked")).to_be("stream")
end)

test("a drag pans and its release clicks no node", function()
	local app = mount(FIXTURE)
	app:drag('role:button "Agent: Model"', 'role:button "Store: Data model"')
	expect(app:state("clicked")).to_be("")
	app:click('role:button "Agent: Model"')
	expect(app:state("clicked")).to_be("model")
end)

test("narrow: the overview's groups closed, Back and Next under the step", function()
	local app = mount("tests/fixtures/blueprint_narrow.luau")
	expect(app:error()).to_be_nil()
	expect(app:has('role:button "Back"')).to_be(true)
	expect(app:has('role:button "Next"')).to_be(true)
	expect(app:has('role:button "Zoom in"')).to_be(false)
	app:click('role:button "Open Client app, 4 nodes"')
	expect(app:state("level")).to_be("client")
	app:click('role:button "Next"')
	expect(app:state("step")).to_be(4)
end)

test("the flow menu picks a flow and starts it at its first step", function()
	local app = mount(FIXTURE)
	app:click('role:button "Flow: Render a reply"')
	app:click('"Send an answer"')
	expect(app:state("flow")).to_be("answer")
	expect(app:state("step")).to_be(1)
	expect(app:has('"Step 1 of 2"')).to_be(true)
	expect(app:has('role:button "Flow: Send an answer"')).to_be(true)
end)
