-- HorizonUI's controls on an A2UI surface (horizon/a2ui/render/horizon/controls.luau): props
-- mapped, two-way write-back, actions and their metadata as the web renderer
-- (packages/a2ui/src/views.tsx) sends them (tests/fixtures/a2ui_controls.luau).

local FIXTURE = "tests/fixtures/a2ui_controls.luau"

local function sent_containing(app, needle: string): string?
	for _, text in app:state("sent") do
		if string.find(text, needle, 1, true) then
			return text
		end
	end
	return nil
end

local function open()
	local app = mount(FIXTURE)
	app:frames(2)
	expect(app:error()).to_be_nil()
	return app
end

test("a2ui controls: every control draws its props, nothing is reported", function()
	local app = open()
	for _, text in {
		"In the tray",
		"Day",
		"Week",
		"Code",
		"Split",
		"Read the docs",
		"Notes",
		"Plain text",
		"Saved as a draft",
		"Merge",
		"Rebase",
		"Linear history",
		"Wrap lines",
		"Select SDK",
		"ui",
		"Drop files",
		"or click to browse",
	} do
		if not app:has(`~"{text}"`) then
			print(`missing: {text}`)
		end
		expect(app:has(`~"{text}"`)).to_be(true)
	end
	expect(app:has('role:spinbutton "Timeout"')).to_be(true)
	expect(sent_containing(app, '"error"')).to_be_nil()
end)

test("a2ui controls: IconButton and ButtonGroup buttons send their actions", function()
	local app = open()
	app:click('role:button "Refresh"')
	app:frames(2)
	expect(sent_containing(app, '"name":"refresh"') ~= nil).to_be(true)
	expect(sent_containing(app, '"sourceComponentId":"refresh"') ~= nil).to_be(true)
	app:click('role:button "Week"')
	app:click('role:button "Italic"')
	app:frames(2)
	expect(sent_containing(app, '"name":"week"') ~= nil).to_be(true)
	expect(sent_containing(app, '"name":"italic"') ~= nil).to_be(true)
end)

test("a2ui controls: SegmentedControl, RadioGroup and Switch write their values", function()
	local app = open()
	app:click('role:radio "Split"')
	app:click('role:radio "Rebase"')
	app:click('role:switch "Wrap lines"')
	app:frames(3)
	local model = app:state("model")
	expect(model.view).to_be("split")
	expect(model.strategy).to_be("rebase")
	expect(model.wrap).to_be(true)
end)

test("a2ui controls: TextArea and NumberField write back; a failed check shows its message", function()
	local app = open()
	app:fill('role:textbox "Notes"', "")
	app:frames(3)
	expect(app:state("model").note).to_be("")
	expect(app:has('~"Notes are required."')).to_be(true)
	app:fill('role:textbox "Notes"', "Ship it")
	app:frames(3)
	expect(app:state("model").note).to_be("Ship it")
	expect(app:has('~"Notes are required."')).to_be(false)
	app:click('role:button "Increase"')
	app:frames(3)
	expect(app:state("model").count).to_be(6)
end)

test("a2ui controls: Select and TagInput write their values", function()
	local app = open()
	app:click('role:combobox "SDK"')
	app:frames(2)
	app:click('role:option "Runtime 17"')
	app:frames(3)
	expect(app:state("model").sdk).to_be("r17")
	app:type('role:textbox "Labels"', "infra")
	app:key("Enter")
	app:frames(3)
	local labels = app:state("model").labels
	expect(#labels).to_be(2)
	expect(labels[2]).to_be("infra")
end)

test("a2ui controls: FileDrop sends the files' names, sizes and types as metadata", function()
	local app = open()
	app:write_file("notes.txt", "hello")
	app:pick({ "notes.txt" })
	app:click('role:button "Drop files"')
	app:frames(5)
	local text = sent_containing(app, '"name":"files"')
	expect(text ~= nil).to_be(true)
	expect(text).to_contain('"horizonui":{"files":[{')
	expect(text).to_contain('"name":"notes.txt"')
end)

test("a2ui controls: SegmentedControl `disabled` takes no choice, for the control or one option", function()
	local app = open()
	expect(app:tree('role:radio "Preview"')).to_contain(" disabled")
	expect(app:tree('role:radio "Code"')).never.to_contain(" disabled")
	app:click('role:radio "Preview"')
	app:frames(2)
	expect(app:state("model").view).to_be("code")
	local mode = app:tree('role:radiogroup "Mode"')
	expect(mode).to_contain('radio "Alpha"')
	expect(select(2, string.gsub(mode, " disabled", ""))).to_be(2)
	app:click('role:radio "Beta"')
	app:frames(2)
	expect(app:state("model").mode).to_be("a")
end)

test("a2ui controls: an IconButton with an unknown icon draws no glyph and still acts", function()
	local app = open()
	local tree = app:tree('role:button "Mystery"')
	expect(tree).never.to_contain("img")
	expect(app:tree('role:button "Refresh"')).to_contain("img")
	app:click('role:button "Mystery"')
	app:frames(2)
	expect(sent_containing(app, '"name":"mystery"') ~= nil).to_be(true)
end)

test("a2ui controls: `required` on Select and TagInput is said, never drawn", function()
	local app = open()
	local marks = app:state("required_marks")
	expect(marks.own).to_be("Required")
	expect(marks.from_field).to_be("Required")
	expect(marks.own_off).to_be("")
	expect(marks.neither).to_be("")
	expect(app:has('~"Required"')).to_be(false)
	expect(app:has('role:combobox "SDK"')).to_be(true)
	expect(app:has('role:textbox "Labels"')).to_be(true)
end)
