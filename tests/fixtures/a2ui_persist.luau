--!nonstrict
-- A2UI sessions across reloads (horizon/a2ui/session.luau, "Reloads"): a
-- reload is a new session given the same store and the same messages again.
-- Each check's outcome goes to the `results` state (name → true, or what went
-- wrong) for tests/a2ui_persist.test.luau.

local horizon = require("@horizon")
horizon.HzTheme.setup()
local a2ui = horizon.a2ui

local BASIC = a2ui.BASIC_CATALOG_ID

local function stream(name: string): string
	return table.concat({
		`\{"version":"1.0","createSurface":\{"surfaceId":"s","catalogId":"{BASIC}"}}`,
		[[{"version":"1.0","updateComponents":{"surfaceId":"s","components":[
			{"id":"root","component":"Column","children":["name","weather"]},
			{"id":"name","component":"TextField","label":"Name","value":{"@path":"/name"}},
			{"id":"weather","component":"Text","text":{"@call":"lookupWeather","args":{"city":"Cluj"}}}]}}]],
		`\{"version":"1.0","updateDataModel":\{"surfaceId":"s","path":"/name","value":"{name}"}}`,
		[[{"version":"1.0","bogus":{}}]],
	}, "\n")
end

-- JSON Lines: one envelope a line.
local function lines(text: string): string
	return (string.gsub(string.gsub(text, "\n%s+", ""), "}}\n", "}}\n"))
end

local function memory()
	local records = {}
	return {
		get = function(key)
			return records[key]
		end,
		set = function(key, record)
			records[key] = record
		end,
		records = records,
	}
end

local function session(store, sent, cap)
	return a2ui.session {
		id = "chat",
		store = store,
		journal_cap = cap,
		on_send = function(_, text)
			table.insert(sent, text)
		end,
	}
end

local function name_of(s): any
	local surface = s.processor:surface("s")
	return surface and surface.data:get("/name")
end

local function count(sent, needle: string): number
	local n = 0
	for _, text in sent do
		if string.find(text, needle, 1, true) then
			n += 1
		end
	end
	return n
end

local results = {}
local function check(name: string, ok: boolean, detail: string?)
	results[name] = if ok then true else (detail or "failed")
end

local messages = lines(stream("Ana"))

-- An edit survives a reload; nothing is sent again.
do
	local store, sent1, sent2 = memory(), {}, {}
	local first = session(store, sent1)
	first:process(messages)
	first:write("s", "/name", "Bo")
	first:write("s", "/name", "Bob") -- coalesced with the one before
	check("first session sent the call and the error", count(sent1, "callAgentFunction") == 1 and count(sent1, '"error"') == 1,
		`{count(sent1, "callAgentFunction")} calls, {count(sent1, '"error"')} errors`)
	check("the journal coalesces", #store.records["a2ui:chat"].writes == 1, `{#store.records["a2ui:chat"].writes} writes`)

	local second = session(store, sent2)
	second:process(messages)
	check("an edit survives a reload", name_of(second) == "Bob", tostring(name_of(second)))
	check("a reload sends no call or error again", #sent2 == 0, `{#sent2} sent: {table.concat(sent2, " | ")}`)
	check("a reload draws once caught up", second:snapshot("s") ~= nil and second:snapshot("s").nodes.root ~= nil)

	-- The agent's answer to the call made before the reload still settles it.
	second:process([[{"version":"1.0","agentFunctionResponse":{"functionCallId":"s-call-1","value":"Sunny"}}]])
	local node = second:snapshot("s").nodes.weather
	check("a call made before the reload settles after it", node and node.props.text == "Sunny", node and tostring(node.props.text))
	second:write("s", "/name", "Bea")
	check("edits after a reload ask nothing again", count(sent2, "callAgentFunction") == 0, table.concat(sent2, " | "))

	-- A third launch: both edits' last value.
	local third = session(store, {})
	third:process(messages)
	third:process([[{"version":"1.0","agentFunctionResponse":{"functionCallId":"s-call-1","value":"Sunny"}}]])
	check("edits after a reload are kept too", name_of(third) == "Bea", tostring(name_of(third)))
end

-- Other messages on the reload: the journal is dropped.
do
	local store = memory()
	local first = session(store, {})
	first:process(messages)
	first:write("s", "/name", "Bob")
	local sent = {}
	local other = session(store, sent)
	other:process(lines(stream("Eve")))
	other:caught_up()
	check("a hash mismatch drops the journal", name_of(other) == "Eve", tostring(name_of(other)))
	check("a dropped journal is not saved again", #store.records["a2ui:chat"].writes == 0)
	check("a dropped replay sends again", count(sent, "callAgentFunction") == 1, `{count(sent, "callAgentFunction")} calls`)
end

-- A replay short of the recorded messages: dropped when the app says it caught up.
do
	local store = memory()
	local first = session(store, {})
	first:process(messages)
	first:write("s", "/name", "Bob")
	first:process([[{"version":"1.0","updateDataModel":{"surfaceId":"s","path":"/city","value":"Cluj"}}]])
	local short = session(store, {})
	short:process(messages)
	check("a short replay is still waiting", short:snapshot("s") == nil)
	short:caught_up()
	check("caught_up ends a short replay", short:snapshot("s") ~= nil)
end

-- Past the cap the journal is dropped and nothing is kept.
do
	local store = memory()
	local first = session(store, {}, 2)
	first:process(messages)
	first:write("s", "/name", "A")
	first:write("s", "/a", 1)
	first:write("s", "/b", 2)
	check("past the cap nothing is kept", store.records["a2ui:chat"] == nil, "a record is left")
	local second = session(store, {})
	second:process(messages)
	check("past the cap a reload starts from the messages", name_of(second) == "Ana", tostring(name_of(second)))
end

-- Without an id nothing is kept.
do
	local store = memory()
	local plain = a2ui.session { store = store }
	plain:process(messages)
	plain:write("s", "/name", "Bob")
	check("without an id nothing is kept", next(store.records) == nil)
end

-- The ui.state store: `id` alone.
do
	local s = a2ui.session { id = "fixture" }
	s:process(messages)
	s:write("s", "/name", "Kim")
	check("the ui.state store takes a session", name_of(s) == "Kim")
end

ui.state("results", results)

return ui.text { "A2UI reloads", id = "a2ui-persist" }
