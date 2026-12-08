--!nonstrict
-- The zgx side of OpenUI Lang: a session owns one message's runtime and
-- hands its events, state and errors to the app, and `HzOpenUISurface`
-- draws its evaluated elements with `horizon.a2ui`'s renderer registry
-- (the views the A2UI surfaces draw; horizon-gpui `horizon-openui`
-- render.rs).
--
-- The session builds the snapshot an A2UI session builds (horizon/a2ui/render,
-- "The context a renderer gets"), as the web's `@horizonloop/a2ui/openui`
-- hands its views their props (`packages/a2ui/src/openui.tsx`):
-- - every element in the props (a child slot, a list of children, a
--   component inside a list item: `tabs[i].child`, `items[i].content`) is a
--   child instance keyed by its path from the root
--   (`root/children.0/tabs.1.child`); the prop holds that key where an A2UI
--   component holds a child id;
-- - two-way props are state fields named `<statement or component>.<prop>`
--   (react-lang `useStateField`): a bound `$variable` is read and written, a
--   literal is the field's first value;
-- - an action prop runs with the label `<Component>.<prop>`, plus
--   ` <JSON args>` when the view attaches item data;
-- - validation rules check the component's first two-way prop: the first
--   failing rule shows once the user has changed the value (HorizonUI's
--   library has no form);
-- - any other prop a view writes (an open tab, an expanded item) is view
--   state, as in A2UI.

local a2ui = require("../a2ui")
local a2render = require("../a2ui/render")
local J = require("../a2ui/json")
local E = require("./error")
local Lib = require("./library")
local R = require("./rules")
local Runtime = require("./runtime")
local V = require("./value")

local M = {}

-- The surface id the registry's context names (an OpenUI message has one surface).
local SURFACE = "openui"
M.SURFACE = SURFACE

-- The shortest polling interval a `Query` may ask for, in milliseconds.
local MIN_REFRESH_MS = 1000 -- hz-literal: queries poll at most once a second (horizon-gpui MIN_REFRESH_SECONDS)

-- What an action prop reads as in the views: they only test that one is there.
local function action_marker(): any
	return J.obj("openui", "action")
end

-- An evaluated action or a non-empty list of them: what the views run. A
-- data object with a `steps` list (a Blueprint flow) is data.
local function is_action(value: any): boolean
	if V.is_plan(value) then
		return true
	end
	if V.is_arr(value) and #value > 0 then
		for i = 1, #value do
			if not V.is_plan(value[i]) then
				return false
			end
		end
		return true
	end
	return false
end

-- `<statement or component>.<prop>`: a two-way prop's state field (react-lang `useStateField`).
local function field_name(element: any, prop: string): string
	return `{element.statement_id or element.type_name}.{prop}`
end
M.field_name = field_name

local EMPTY_INFO = table.freeze({
	bound = {},
	bound_set = {},
	actions = {},
	action_set = {},
	rules = false,
})

local Session = {}
Session.__index = Session

export type Options = {
	-- Keeps the user's edits across zgx reloads (with `store`, or `ui.state`).
	id: string?,
	-- The component library: HorizonUI's (`openui.library()`) when left out.
	library: any?,
	-- An action event, lang-core's `ActionEvent` as plain data (`{ type,
	-- params, humanFriendlyMessage, formState?, formName? }`), and its JSON
	-- text: `continue_conversation` (send `humanFriendlyMessage` to the
	-- assistant), `open_url` (`params.url`), a custom action (its name).
	on_action: ((event: any, text: string) -> ())?,
	-- The current errors (plain lang-core error objects) once the stream has
	-- ended, and an empty list when a new stream begins: send them to the
	-- model to fix its program.
	on_errors: ((errors: { any }, text: string) -> ())?,
	-- The state after a user edit or a `@Set` / `@Reset` (plain data, and as
	-- JSON text): to restore the message later (`state`).
	on_state: ((state: any, text: string) -> ())?,
	-- What `Query(...)` and `Mutation(...)` call: `tools(tool, args, done)`,
	-- answering `done(true, result)` or `done(false, failure)` (a message, or
	-- `{ available = { … } }` for an unknown tool). Without it queries read
	-- their defaults and mutations do not run.
	tools: ((tool: string, args: any, done: (ok: boolean, result: any) -> ()) -> ())?,
	-- A state saved from `on_state` (its JSON text or plain data) to restore.
	state: any?,
	-- Where a session with an `id` keeps its record: `{ get(key), set(key, record) }`.
	store: any?,
	[string]: any,
}

-- A session for one message (see `Options`).
function M.session(options: Options?): any
	local o = options or {}
	local library = o.library or Lib.horizon()
	local self = setmetatable({
		library = library,
		runtime = Runtime.new(library, o.tools ~= nil),
		on_action = o.on_action,
		on_errors = o.on_errors,
		on_state = o.on_state,
		tools = o.tools,
		id = o.id,
		store = o.store,
		listeners = {},
		next_listener = 0,
		snap = nil,
		built = -1,
		elements = {},
		checked = {},
		reported = nil,
		-- `session.null` is what renderers read for null in plain props (nil: absent).
		null = nil,
	}, Session)
	if self.id ~= nil and self.store == nil then
		self.store = a2render.state_store()
	end
	local restored = o.state
	local record = self:_record()
	if record then
		restored = restored or record.state
		self.reported = record.reported
	end
	if restored ~= nil then
		local value = if type(restored) == "string" then J.decode(restored) else J.from_plain(restored, nil)
		local state = V.from_json(value)
		if V.is_obj(state) then
			self.runtime:restore(state)
		end
	end
	self:_flush()
	return self
end

-- ---- Records (reloads) ----

function Session:_key(): string
	return `horizon.openui.session.{self.id}`
end

function Session:_record(): any
	if self.id == nil or self.store == nil then
		return nil
	end
	return self.store.get(self:_key())
end

function Session:_save(changes: any)
	if self.id == nil or self.store == nil then
		return
	end
	local record = table.clone(self:_record() or {})
	for k, v in changes do
		record[k] = v
	end
	self.store.set(self:_key(), record)
end

-- ---- Input ----

-- The whole message so far: appended when it extends the last text,
-- otherwise replacing it; `streaming` false ends the stream (queries run,
-- errors are reported).
function Session:update(text: string, streaming: boolean)
	self.runtime:update(text, streaming)
	self:_flush()
end

-- Appends a streamed chunk.
function Session:append(delta: string)
	self.runtime:append(delta)
	self:_flush()
end

-- Ends the stream.
function Session:finish()
	self.runtime:finish()
	self:_flush()
end

-- Fetches the failed queries again.
function Session:retry_queries()
	self.runtime:retry_queries()
	self:_flush()
end

-- The state (plain data) and its JSON text.
function Session:state(): (any, string)
	local json = V.to_json(self.runtime:state())
	return J.to_plain(json, nil), J.encode(json)
end

-- The current errors (plain lang-core error objects), empty while streaming.
function Session:errors(): { any }
	local out = {}
	for _, e in self.runtime.errors do
		table.insert(out, J.to_plain(E.to_json(e), nil))
	end
	return out
end

-- ---- Output ----

local function plain_event(e: any): (any, string)
	local json = Runtime.event_json(e)
	return J.to_plain(json, nil), J.encode(json)
end

local function failure_of(result: any): any
	if type(result) == "table" and type(result.available) == "table" then
		return { kind = "not_found", available = result.available }
	end
	if type(result) == "table" and result.mcp ~= nil then
		return { kind = "mcp", text = tostring(result.mcp) }
	end
	return { kind = "failed", text = if result == nil then "" else tostring(result) }
end

-- Delivers what the runtime produced: events, state and errors to the app,
-- tool calls to the tools; redraws when the runtime changed.
function Session:_flush()
	local rt = self.runtime
	for _, event in rt:take_events() do
		if self.on_action then
			self.on_action(plain_event(event))
		end
	end
	local state = rt:take_state_update()
	if state then
		local json = V.to_json(state)
		local text = J.encode(json)
		self:_save({ state = text })
		if self.on_state then
			self.on_state(J.to_plain(json, nil), text)
		end
	end
	local errors = rt:take_errors()
	if errors then
		local parts = table.create(#errors)
		for i, e in errors do
			parts[i] = E.to_json(e)
		end
		local text = J.encode(J.array(parts))
		-- What was reported before a reload is not reported again.
		if text ~= self.reported then
			self.reported = text
			self:_save({ reported = text })
			if self.on_errors then
				self.on_errors(J.to_plain(J.array(parts), nil), text)
			end
		end
	end
	local calls = rt:take_calls()
	if self.tools then
		for _, call in calls do
			local id = call.id
			local done = false
			self.tools(call.tool, J.to_plain(V.to_json(call.args), nil), function(ok: boolean, result: any)
				if done then
					return
				end
				done = true
				local outcome = if ok then V.from_json(J.from_plain(result, nil)) else failure_of(result)
				self.runtime:complete_call(id, ok, outcome)
				self:_flush()
			end)
		end
	end
	if rt.revision ~= self.built then
		self:_build()
		for _, listener in self.listeners do
			listener(SURFACE)
		end
	end
end

-- The queries that poll, as `id=ms` pairs joined by `;` (ms at least a
-- second): what `HzOpenUISurface` runs timers for while it shows.
function Session:poll_key(): string
	if self.tools == nil then
		return ""
	end
	local parts = {}
	for _, pair in self.runtime:polling() do
		table.insert(parts, `{pair[1]}={math.max(pair[2] * 1000, MIN_REFRESH_MS)}`)
	end
	table.sort(parts)
	return table.concat(parts, ";")
end

-- A polling tick of query `id`.
function Session:poll(id: string)
	self.runtime:poll(id)
	self:_flush()
end

-- Stops the session's queries and plans (the message left the screen); the
-- state and results stay.
function Session:close()
	self.runtime:deactivate()
end

-- ---- The snapshot the registry draws ----

-- A two-way prop's value (lang-core `resolveStateField`): its `$variable`,
-- else the field stored under its name, else its literal; nil when none.
function Session:_bound(element: any, prop: string): any
	local raw = element.props.map[prop]
	if V.is_assign(raw) then
		return self.runtime:variable(raw.target)
	end
	local field = self.runtime:field(nil, field_name(element, prop))
	if field ~= nil and not V.is_nullish(field) then
		return field
	end
	return raw
end

-- A value as the views read it (an `a2ui.json` value): data as JSON,
-- elements as child keys (their nodes built under `path`, their keys added
-- to `kids`), actions as a marker.
function Session:_json(value: any, path: string, kids: { string }): any
	local t = type(value)
	if t == "string" or t == "boolean" then
		return value
	elseif t == "number" then
		return V.json_number(value)
	elseif value == nil or V.is_nullish(value) then
		return J.NULL
	end
	local k = value.k
	if k == "arr" then
		local items = table.create(#value)
		for i = 1, #value do
			items[i] = self:_json(value[i], `{path}.{i - 1}`, kids)
		end
		return J.array(items)
	elseif k == "obj" then
		local o = J.object()
		for _, key in value.keys do
			local v = value.map[key]
			if v ~= V.UNDEF then
				J.set(o, key, self:_json(v, `{path}.{key}`, kids))
			end
		end
		return o
	elseif k == "plan" then
		return action_marker()
	elseif k == "el" then
		self:_node(value, path)
		table.insert(kids, path)
		return path
	elseif k == "assign" then
		local v = self.runtime:variable(value.target)
		return if v == nil then J.NULL else V.to_json(v)
	end
	return J.NULL
end

function Session:_node(element: any, key: string)
	local info = self.library:component_info(element.type_name) or EMPTY_INFO
	-- Inputs that take validation rules check their first two-way prop.
	local checked = if info.rules then info.bound[1] else nil
	local props = J.object()
	local lists = {}
	local paths = {}
	for _, prop in element.props.keys do
		local value = element.props.map[prop]
		local kids = {}
		local json = nil
		if info.bound_set[prop] then
			local bound = self:_bound(element, prop)
			if bound ~= nil then
				json = self:_json(bound, `{key}/{prop}`, kids)
			end
		elseif (info.action_set[prop] and not V.is_nullish(value)) or is_action(value) then
			json = action_marker()
		else
			json = self:_json(value, `{key}/{prop}`, kids)
		end
		if json ~= nil and not (json == J.NULL and value == V.UNDEF) then
			J.set(props, prop, json)
		end
		if #kids > 0 then
			lists[prop] = kids
		end
	end
	-- A two-way prop the model left out still reads what the user set.
	for _, prop in info.bound do
		paths[prop] = `{key}|{prop}`
		if J.get(props, prop) == nil then
			local bound = self:_bound(element, prop)
			if bound ~= nil then
				local kids = {}
				J.set(props, prop, self:_json(bound, `{key}/{prop}`, kids))
				if #kids > 0 then
					lists[prop] = kids
				end
			end
		end
	end
	local messages = {}
	if checked and self.runtime:is_touched(field_name(element, checked)) then
		local rules = R.parse_structured(element.props.map.rules or V.UNDEF)
		local bound = self:_bound(element, checked)
		local message = R.validate(if bound == nil then V.NULL else bound, rules)
		if message then
			table.insert(messages, message)
		end
	end
	self.elements[key] = element
	self.checked[key] = checked
	self.nodes[key] = {
		key = key,
		id = key,
		type = element.type_name,
		props = J.to_plain(props, nil) or {},
		orders = J.orders(props),
		paths = paths,
		lists = lists,
		suffix = "",
		scope = { path = "/", indices = {} },
		checks = {},
		valid = #messages == 0,
		messages = messages,
		notices = {},
		a11y = {},
		errors = 0,
	}
end

function Session:_build()
	local rt = self.runtime
	self.built = rt.revision
	self.nodes = {}
	self.elements = {}
	self.checked = {}
	if rt.root then
		self:_node(rt.root, "root")
	end
	self.snap = { version = rt.revision, nodes = self.nodes }
end

-- The registry's session interface (horizon/a2ui/render: `snapshot`,
-- `subscribe`, `write`, `dispatch`).

-- The current snapshot: `{ version, nodes = { [key] = node } }` (`nodes.root`
-- absent until the root arrives).
function Session:snapshot(surface_id: string?): any
	if surface_id ~= nil and surface_id ~= SURFACE then
		return nil
	end
	return self.snap
end

-- Calls `listener(surface_id)` after each change; returns a function that removes it.
function Session:subscribe(listener: (surface_id: string) -> ()): () -> ()
	self.next_listener += 1
	local id = self.next_listener
	self.listeners[id] = listener
	return function()
		self.listeners[id] = nil
	end
end

-- The user's input for a two-way prop (`path` is `<instance key>|<prop>`):
-- written to its `$variable`, or stored under its field name.
function Session:write(_surface_id: string, path: string, value: any)
	local key, prop = string.match(path, "^(.*)|([^|]*)$")
	local element = key and self.elements[key]
	if element == nil then
		return
	end
	local input = V.from_json(J.from_plain(value, nil))
	local raw = element.props.map[prop]
	local field = field_name(element, prop)
	if V.is_assign(raw) then
		self.runtime:write_binding(raw, input)
	else
		self.runtime:set_field(nil, nil, field, input)
	end
	if self.checked[key] == prop then
		self.runtime:touch(field)
	end
	self:_flush()
end

-- A press of the action at property `prop` of the instance `node`: the
-- action's plan runs, or without one the label (`<Component>.<prop>`, plus
-- the item's data as JSON) goes to the assistant.
function Session:dispatch(_surface_id: string, node: any, prop: string, metadata: any?)
	local element = self.elements[node.key]
	if element == nil then
		return
	end
	local item = metadata and metadata.extensions and metadata.extensions.horizonui
	local label = `{element.type_name}.{prop}`
	if item ~= nil then
		label ..= " " .. J.encode(J.from_plain(item, nil))
	end
	local action = element.props.map[prop]
	self.runtime:press(label, if action == nil then nil else action, nil)
	self:_flush()
end

M.Session = Session

-- A session's message drawn with HorizonUI (the A2UI surfaces' renderers), at
-- `scale` if given, else at the enclosing UI size. Other props style the box
-- it sits in (`w_full`, `p`…). While it shows, the queries that poll are
-- fetched again at their interval.
M.HzOpenUISurface = ui.component(function(props: any): Node
	local session = props.session
	local polls = ui.use_state(session:poll_key())
	local unsubscribe = session:subscribe(function()
		local key = session:poll_key()
		if key ~= polls:peek() then
			polls:set(key)
		end
	end)
	ui.on_cleanup(unsubscribe)
	ui.effect(function()
		local stops = {}
		for _, entry in string.split(polls:get(), ";") do
			local id, ms = string.match(entry, "^(.*)=(%d+)$")
			if id then
				table.insert(
					stops,
					ui.every(tonumber(ms) :: number, function()
						session:poll(id)
						return nil
					end)
				)
			end
		end
		ui.on_cleanup(function()
			for _, stop in stops do
				stop()
			end
		end)
	end)
	local box = {}
	for k, v in props do
		if type(k) == "string" and k ~= "children" then
			box[k] = v
		end
	end
	box.surface = SURFACE
	return a2ui.HzA2uiSurface(box)
end)

return M
