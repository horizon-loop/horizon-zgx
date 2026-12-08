-- OpenUI messages drawn with HorizonUI's library (tests/fixtures/openui_render.luau,
-- horizon-gpui `tests/render.rs`' program): components inside list items
-- are child instances and draw (thesysdev/openui #1883: Tabs and Accordion
-- items and Blueprint flows), two-way props write the state and validate,
-- actions reach the app, and a streamed message draws as it arrives.

local FIXTURE = "tests/fixtures/openui_render.luau"

test("openui #1883: list item components are child instances and draw", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	local f = app:state("facts")
	expect(f.tabs_type).to_be("Tabs")
	expect(f.panels).to_equal({ "root/children.0/tabs.0.child Text", "root/children.0/tabs.1.child Column" })
	expect(f.tab_child).to_be("root/children.0/tabs.1.child")
	expect(f.second_text).to_be("second")
	expect(f.accordion_contents).to_equal({
		"root/children.1/items.0.content Text inside a",
		"root/children.1/items.1.content Text inside b",
	})
	expect(f.accordion_content).to_be("root/children.1/items.1.content")
	-- A flow keeps its id and label beside its steps.
	expect(f.flows).to_be('[{"id":"f","label":"F","steps":[{"from":"x","to":"y","text":"go"}]}]')

	-- They draw: the first tab's panel, the second's once picked, an accordion
	-- item's content once opened, the Blueprint's flow and its step.
	expect(app:has('role:tabpanel >> "first"')).to_be(true)
	app:click('role:tab "Two"')
	expect(app:wait('"second"', { timeout_ms = 1000 })).to_be(true)
	expect(app:has('"inside b"')).to_be(false)
	app:click('role:button "B"')
	expect(app:wait('"inside b"', { timeout_ms = 1000 })).to_be(true)
	expect(app:has('role:button "Flow: F"')).to_be(true)
	expect(app:has('"go"')).to_be(true)
end)

test("openui: two-way props write the state and validate", function()
	local app = mount(FIXTURE)
	local f = app:state("facts")
	expect(f.field_bound).to_be(true)
	expect(f.field_value).to_be("Ada")
	expect(f.field_valid).to_be(true)
	app:fill('role:textbox "Name"', "Al")
	app:frames(2)
	f = app:state("facts")
	expect(f.name).to_be("Al")
	expect(f.field_value).to_be("Al")
	-- The touched field shows its first failing rule.
	expect(f.field_valid).to_be(false)
	expect(f.field_messages).to_equal({ "Must be at least 3 characters" })
	expect(app:wait('"Must be at least 3 characters"', { timeout_ms = 1000 })).to_be(true)
end)

test("openui: actions reach the app", function()
	local app = mount(FIXTURE)
	expect(app:state("facts").go_action).to_be(true)
	app:click('role:button "Go"')
	-- A plain list of actions is data the Button receives: a press sends its
	-- label, as the web's trigger does.
	app:click('role:button "List"')
	app:frames(2)
	expect(app:state("events")).to_equal({
		{ type = "continue_conversation", message = "Hi" },
		{ type = "continue_conversation", message = "Button.action" },
	})
end)

test("openui: a streamed message draws as it arrives", function()
	local app = mount(FIXTURE)
	app:set_state("stream", 'root = Column([a, b])\na = Text("one")\nb = Text("tw')
	app:frames(2)
	expect(app:wait('"tw"', { timeout_ms = 1000 })).to_be(true)
	expect(app:has('"one"')).to_be(true)
	app:set_state("stream", 'root = Column([a, b])\na = Text("one")\nb = Text("two")\nc = Text("three')
	app:frames(2)
	expect(app:wait('"two"', { timeout_ms = 1000 })).to_be(true)
	expect(app:has('"tw"')).to_be(false)
end)
