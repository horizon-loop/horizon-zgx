-- The A2UI render layer (horizon/a2ui/render): surfaces drawn from a
-- session, two-way bindings written back to the data model, actions sent to
-- the agent with their context, checks shown and blocking, templates keyed
-- by item, media without a network (tests/fixtures/a2ui_render.luau).

local FIXTURE = "tests/fixtures/a2ui_render.luau"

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

test("a2ui: basic-catalog-all draws every component it holds", function()
	local app = mount(FIXTURE)
	app:frames(2)
	expect(app:has("#all")).to_be(true)
	for _, text in {
		"Book a table",
		"Osteria Nord",
		"Booking for Ana, 2 guests",
		"Name",
		"Notes",
		"Date",
		"Guests",
		"Terrace",
		"Birthday cake",
		"Remind me an hour before",
		"Menu",
		"Directions",
		"19:00 · 4 tables free",
		"Details",
		"Book table",
	} do
		if not shows(app, text) then
			print(`missing: {text}`)
		end
		expect(shows(app, text)).to_be(true)
	end
	-- Nothing failed to resolve, nothing was reported.
	expect(sent_containing(app, '"error"')).to_be_nil()
end)

test("a2ui: the contact form and a template list render", function()
	local app = mount(FIXTURE)
	app:set_state("view", "list")
	app:frames(2)
	expect(shows(app, "Alpha")).to_be(true)
	expect(shows(app, "Beta")).to_be(true)
	app:set_state("view", "contact_form_1")
	app:frames(2)
	expect(app:has("#contact")).to_be(true)
	expect(shows(app, "Send Message")).to_be(true)
end)

test("a2ui: a button sends its action with the resolved context", function()
	local app = mount(FIXTURE)
	app:frames(2)
	app:click('role:button "Book table"')
	app:frames(2)
	local text = sent_containing(app, '"name":"book"')
	expect(text ~= nil).to_be(true)
	expect(text).to_contain('"context":{"name":"Ana Pop"}')
end)

test("a2ui: a template row's action carries its item's data", function()
	local app = mount(FIXTURE)
	app:set_state("view", "list")
	app:frames(2)
	app:click('role:button "Pick"[1]')
	app:frames(2)
	local text = sent_containing(app, '"name":"pick"')
	expect(text ~= nil).to_be(true)
	expect(text).to_contain('"sourceComponentId":"item_pick"')
	expect(text).to_contain('"context":{"name":"Alpha"}')
end)

test("a2ui: typing writes the bound data path", function()
	local app = mount(FIXTURE)
	app:frames(2)
	app:fill('role:textbox "Name"', "Ana Popescu")
	app:frames(3)
	expect(app:state("models")["basic-catalog-all"].booking.name).to_be("Ana Popescu")
end)

test("a2ui: toggling a checkbox and a chip writes the data model", function()
	local app = mount(FIXTURE)
	app:frames(2)
	app:click('role:checkbox "Remind me an hour before"')
	app:click('role:button "Inside"')
	app:frames(3)
	local booking = app:state("models")["basic-catalog-all"].booking
	expect(booking.reminder).to_be(false)
	expect(booking.seating[1]).to_be("inside")
	expect(#booking.seating).to_be(1)
end)

test("a2ui: media draws without the network", function()
	local app = mount(FIXTURE)
	app:set_state("view", "media")
	app:frames(2)
	expect(shows(app, "Video · example.com")).to_be(true)
	expect(shows(app, "The talk")).to_be(true)
end)

test("a2ui: a failed field check shows its message", function()
	local app = mount(FIXTURE)
	app:set_state("view", "contact_form_1")
	app:frames(2)
	expect(shows(app, "Email is required.")).to_be(false)
	app:fill('role:textbox "Email"', "")
	app:frames(3)
	expect(shows(app, "Email is required.")).to_be(true)
	expect(app:state("models").contact_form_1.contact.email).to_be("")
	app:fill('role:textbox "Email"', "ana@example.com")
	app:frames(3)
	expect(shows(app, "Email is required.")).to_be(false)
end)

test("a2ui: a button's failed check blocks it", function()
	local app = mount(FIXTURE)
	app:set_state("view", "gate")
	app:frames(2)
	app:click('role:button "Save"')
	app:frames(2)
	expect(sent_containing(app, '"name":"save"')).to_be_nil()
	app:fill('role:textbox "Title"', "Q3 plan")
	app:frames(3)
	app:click('role:button "Save"')
	app:frames(2)
	expect(sent_containing(app, '"name":"save"') ~= nil).to_be(true)
end)
