--!nonstrict
-- An OpenUI message drawn by HzOpenUISurface with HorizonUI's library, for
-- tests/openui_render.test.luau (horizon-gpui `tests/render.rs`' program):
-- Tabs and Accordion items and a Blueprint flow (components and data inside
-- list items), a two-way TextField with a rule, a Button with an action and
-- one with a plain list of actions. The session's events go to the `events`
-- state, its snapshot's facts to `facts`; `stream` (a state the test sets)
-- replaces the message with another text still streaming.

local horizon = require("@horizon")
horizon.HzTheme.setup()
local openui = horizon.openui
local J = horizon.a2ui.json

local PROGRAM = [[root = Column([tabs, acc, bp, name, go, list])
tabs = Tabs([{title: "One", child: Text("first")}, {title: "Two", child: Column([Text("second")])}])
acc = Accordion([{value: "a", title: "A", content: Text("inside a")}, {value: "b", title: "B", content: Text("inside b")}], "single")
bp = Blueprint("Flow", [{id: "x", label: "X"}, {id: "y", label: "Y"}], [{from: "x", to: "y"}], null, [{id: "f", label: "F", steps: [{from: "x", to: "y", text: "go"}]}])
name = TextField($name, "Name", null, null, null, null, null, null, null, {minLength: 3})
go = Button(@ToAssistant("Hi"), null, null, "Go")
list = Button([@Set($name, "Grace"), @ToAssistant("Set")], null, null, "List")
$name = "Ada"]]

local events = ui.state("events", {})
local session = openui.session {
	on_action = function(event)
		events:push({ type = event.type, message = event.humanFriendlyMessage })
	end,
}
session:update(PROGRAM, false)

-- What the snapshot holds, as plain facts the test compares.
local function facts(): any
	local snap = session:snapshot()
	local nodes = snap.nodes
	-- Another message (`stream`): nothing to say about it.
	if nodes.root == nil or #(nodes.root.lists.children or {}) ~= 6 then
		return { other = true }
	end
	local function child(key, i)
		return nodes[nodes[key].lists.children[i]]
	end
	local tabs = child("root", 1)
	local acc = child("root", 2)
	local bp = child("root", 3)
	local field = child("root", 4)
	local panels = {}
	for _, key in tabs.lists.tabs do
		table.insert(panels, `{key} {nodes[key].type}`)
	end
	local contents = {}
	for _, key in acc.lists.items do
		table.insert(contents, `{key} {nodes[key].type} {nodes[key].props.text or ""}`)
	end
	local state = session:state()
	return {
		tabs_type = tabs.type,
		panels = panels,
		tab_child = tabs.props.tabs[2].child,
		second_text = nodes[nodes[tabs.lists.tabs[2]].lists.children[1]].props.text,
		accordion_contents = contents,
		accordion_content = acc.props.items[2].content,
		flows = J.encode(J.from_plain(bp.props.flows, nil, bp.orders, "/flows")),
		field_value = field.props.value,
		field_bound = field.paths.value ~= nil,
		field_valid = field.valid,
		field_messages = field.messages,
		go_action = type(child("root", 5).props.action) == "table",
		name = state["$name"],
	}
end

local snapshot_facts = ui.state("facts", facts())
session:subscribe(function()
	snapshot_facts:set(facts())
end)

-- The test sets `stream` to a text: the message replaced by it, still streaming.
local stream = ui.state("stream", "")
ui.effect(function()
	local text = stream:get()
	if text ~= "" then
		session:update(text, true)
	end
end)

return ui.column {
	w = 760, -- hz-literal: the fixtures' column
	openui.HzOpenUISurface { session = session, w_full = true },
}
