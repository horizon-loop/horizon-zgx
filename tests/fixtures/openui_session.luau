--!nonstrict
-- OpenUI sessions without a view, for tests/openui_session.test.luau: edits
-- kept across a reload (a session with an `id` and a record store), errors
-- reported once, queries and mutations through the app's tools. Each check's
-- outcome (true, or what went wrong) goes to the `results` state by name.

local horizon = require("@horizon")
local openui = horizon.openui

local results = {}

local function check(name: string, f: () -> ())
	local ok, err = pcall(f)
	results[name] = if ok then true else tostring(err)
end

local function eq(got: any, want: any, what: string)
	if got ~= want then
		error(`{what}: expected {tostring(want)}, got {tostring(got)}`, 0)
	end
end

-- A record store in a table (what a reload keeps; `ui.state` in an app).
local function memory_store(): any
	local data = {}
	return {
		data = data,
		get = function(key: string)
			return data[key]
		end,
		set = function(key: string, record: any)
			data[key] = record
		end,
	}
end

local FORM = 'root = Column([name, note])\nname = TextField($name, "Name")\nnote = TextField("draft", "Note")\n$name = "Ada"'

-- The text field nodes' values.
local function values(session: any): (any, any)
	local nodes = session:snapshot().nodes
	local children = nodes.root.lists.children
	return nodes[children[1]].props.value, nodes[children[2]].props.value
end

check("edits survive a reload", function()
	local store = memory_store()
	local first = openui.session { id = "m1", store = store }
	first:update(FORM, false)
	local nodes = first:snapshot().nodes
	local children = nodes.root.lists.children
	first:write("openui", nodes[children[1]].paths.value, "Grace")
	first:write("openui", nodes[children[2]].paths.value, "kept")
	local name, note = values(first)
	eq(name, "Grace", "the bound field")
	eq(note, "kept", "the literal field")
	-- The reload: a new session with the same id replays the message.
	local again = openui.session { id = "m1", store = store }
	again:update(FORM, false)
	name, note = values(again)
	eq(name, "Grace", "the bound field after the reload")
	eq(note, "kept", "the literal field after the reload")
	local state = again:state()
	eq(state["$name"], "Grace", "the state's $name")
end)

check("a session without an id keeps nothing", function()
	local first = openui.session {}
	first:update(FORM, false)
	local nodes = first:snapshot().nodes
	first:write("openui", nodes[nodes.root.lists.children[1]].paths.value, "Grace")
	local again = openui.session {}
	again:update(FORM, false)
	local name = values(again)
	eq(name, "Ada", "a new session's field")
end)

check("a saved state restores", function()
	local saved = nil
	local first = openui.session {
		on_state = function(_, text)
			saved = text
		end,
	}
	first:update(FORM, false)
	local nodes = first:snapshot().nodes
	first:write("openui", nodes[nodes.root.lists.children[1]].paths.value, "Lin")
	eq(type(saved), "string", "the state handed to on_state")
	local again = openui.session { state = saved }
	again:update(FORM, false)
	eq(values(again), "Lin", "the restored field")
end)

check("errors are reported once, not again after a reload", function()
	local store = memory_store()
	local reports = {}
	local function on_errors(errors)
		table.insert(reports, #errors)
	end
	local program = 'root = Column([a, b])\na = Text("ok")\nb = Nope("x")'
	local first = openui.session { id = "m2", store = store, on_errors = on_errors }
	first:update(program, true)
	eq(#reports, 0, "reports while streaming")
	first:update(program, false)
	eq(#reports, 1, "reports at the end of the stream")
	eq(reports[1], 1, "errors reported")
	eq(first:errors()[1].code, "unknown-component", "the error's code")
	local again = openui.session { id = "m2", store = store, on_errors = on_errors }
	again:update(program, false)
	eq(#reports, 1, "reports after the reload")
end)

check("a query runs through the tools and its result draws", function()
	local calls = {}
	local pending = nil
	local session = openui.session {
		tools = function(tool, args, done)
			table.insert(calls, `{tool} {args.who}`)
			pending = function()
				done(true, { text = "Hello " .. args.who })
			end
		end,
	}
	session:update('root = Column([t])\nq = Query("greet", {who: "Ada"}, {text: "…"})\nt = Text(q.text)', false)
	eq(#calls, 1, "tool calls")
	eq(calls[1], "greet Ada", "the call")
	local nodes = session:snapshot().nodes
	eq(nodes[nodes.root.lists.children[1]].props.text, "…", "the text before the answer")
	pending()
	nodes = session:snapshot().nodes
	eq(nodes[nodes.root.lists.children[1]].props.text, "Hello Ada", "the text after the answer")
end)

check("a failed query reports a tool error", function()
	local codes = {}
	local session = openui.session {
		tools = function(_, _, done)
			done(false, "boom")
		end,
		on_errors = function(errors)
			for _, e in errors do
				table.insert(codes, e.code)
			end
		end,
	}
	session:update('root = Column([t])\nq = Query("greet", {}, {text: "…"})\nt = Text(q.text)', false)
	eq(table.concat(codes, ","), "tool-error", "the codes reported")
end)

check("a press runs a mutation, then the rest of its plan", function()
	local calls, events = {}, {}
	local answer = nil
	local session = openui.session {
		tools = function(tool, args, done)
			table.insert(calls, `{tool} {args.n}`)
			answer = done
		end,
		on_action = function(event)
			table.insert(events, event.humanFriendlyMessage)
		end,
	}
	session:update(
		'root = Column([b])\n$n = 3\nm = Mutation("save", {n: $n})\nb = Button(Action([@Run(m), @ToAssistant("Saved")]), null, null, "Save")',
		false
	)
	local nodes = session:snapshot().nodes
	local button = nodes[nodes.root.lists.children[1]]
	session:dispatch("openui", button, "action", nil)
	eq(table.concat(calls, ","), "save 3", "the mutation's call")
	eq(#events, 0, "events before the answer")
	answer(true, { ok = true })
	eq(table.concat(events, ","), "Saved", "events after the answer")
end)

ui.state("results", results)

return ui.text { "OpenUI sessions", id = "openui-session" }
