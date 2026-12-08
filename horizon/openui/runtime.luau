--!nonstrict
-- One OpenUI Lang message's runtime without a UI toolkit (lang-core
-- `runtime/renderer`, react-lang's `useOpenUIState`; horizon-gpui
-- runtime.rs): its text, parse, state, forms, queries, actions and errors.
-- `openui.session` wraps it for zgx; a test drives it directly.
--
-- Text goes in with `update(text, streaming)` (the whole message so far) or
-- `append(delta)` and `finish()`. Every change parses (one streaming parse)
-- and evaluates the root against the state; once the stream has ended,
-- queries run and errors are reported. What the host must act on comes out
-- of the `take_*` methods: tool calls to run (`take_calls`, answered with
-- `complete_call`), action events, the state after a user edit, and error
-- lists.
--
-- An action event is `{ type, params, human_friendly_message, form_state?,
-- form_name? }` (`params` and `form_state` are `a2ui.json` values):
-- `continue_conversation`, `open_url`, or a custom action's name.

local E = require("./error")
local Ev = require("./evaluator")
local J = require("../a2ui/json")
local P = require("./parser")
local Q = require("./queries")
local Store = require("./store")
local V = require("./value")

local Runtime = {}
Runtime.__index = Runtime

local NULL, UNDEF = V.NULL, V.UNDEF

-- An action event as lang-core's JSON object (an `a2ui.json` value).
function Runtime.event_json(e: any): any
	local o = J.obj("type", e.type, "params", e.params, "humanFriendlyMessage", e.human_friendly_message)
	if e.form_state ~= nil then
		J.set(o, "formState", e.form_state)
	end
	if e.form_name ~= nil then
		J.set(o, "formName", e.form_name)
	end
	return o
end

-- A runtime for `library`; `has_tools`: a host runs `Query` and `Mutation`
-- tools (without, queries read their defaults and mutations do not run).
function Runtime.new(library: any, has_tools: boolean?): any
	return setmetatable({
		library = library,
		parser = P.stream(library),
		streaming = true,
		ended = false,
		result = nil,
		store = Store.new(),
		persisted = V.obj(),
		declarations = nil,
		queries = Q.new(has_tools == true),
		root = nil,
		eval_errors = {},
		touched = {},
		events = {},
		state_changed = false,
		reported = "",
		errors_out = nil,
		errors = {},
		plans = {},
		generation = 0,
		active = true,
		revision = 0,
		last_text = nil,
		last_streaming = nil,
	}, Runtime)
end

-- Restores a state saved earlier (an object): `$` keys are bindings, the rest form fields.
function Runtime:restore(state: any)
	for _, key in state.keys do
		local value = state.map[key]
		if string.sub(key, 1, 1) == "$" then
			V.set(self.persisted, key, value)
		else
			self.store:set(key, value, false)
		end
	end
	self:_refresh()
end

-- The text so far.
function Runtime:text(): string
	return self.parser:text()
end

-- The state (an object, the store's snapshot): to persist and pass back to `restore`.
function Runtime:state(): any
	return self.store:snapshot()
end

-- A query is loading.
function Runtime:is_query_loading(): boolean
	return self.queries:is_loading()
end

-- The whole message so far: appended when it extends the text, replacing
-- it otherwise; the stream ends when `streaming` is false.
function Runtime:update(text: string, streaming: boolean)
	local have_text = self.parser:text()
	if have_text == text and self.last_text == text and self.last_streaming == streaming then
		return
	end
	self.last_text, self.last_streaming = text, streaming
	local have = #have_text
	if string.sub(text, 1, have) == have_text and (have > 0 or self.result == nil) then
		if #text > have then
			self:append(string.sub(text, have + 1))
		end
		if not streaming then
			self:finish()
		end
		return
	end
	self:replace(text, streaming)
end

-- Appends a chunk and parses.
function Runtime:append(delta: string)
	if delta == "" then
		return
	end
	self.ended = false
	self.streaming = true
	self.result = self.parser:push(delta, false)
	self:_refresh()
end

-- Ends the stream: queries run and errors are reported.
function Runtime:finish()
	if self.ended then
		return
	end
	self.ended = true
	self.streaming = false
	self.result = self.parser:result(true)
	self:_refresh()
end

-- `text` replaces the message (an edit, a regenerated reply): the state and
-- query results carry over, running plans stop, validation marks are dropped.
function Runtime:replace(text: string, streaming: boolean)
	self.generation += 1
	self.plans = {}
	self.touched = {}
	self.parser = P.stream(self.library)
	self.streaming = streaming
	self.ended = not streaming
	self.result = self.parser:set(text, not streaming)
	self:_refresh()
end

-- A new tool provider (or none): every cached result is dropped and queries run again.
function Runtime:set_tools(has_tools: boolean)
	self.queries:reset(has_tools)
	self:_refresh()
end

-- Stops queries, polling and plans; the state and cached results stay.
function Runtime:deactivate()
	if not self.active then
		return
	end
	self.active = false
	self.generation += 1
	self.plans = {}
	self.queries:dispose()
end

-- Resumes after `deactivate`.
function Runtime:activate()
	if self.active then
		return
	end
	self.active = true
	self.queries:activate()
	self:_refresh()
end

function Runtime:_get_state(name: string): any
	local v = self.store:get(name)
	if v == nil then
		return UNDEF
	end
	-- A form field `{value, componentType}` reads as its value.
	if V.is_obj(v) and v.map.value ~= nil then
		return v.map.value
	end
	return v
end

function Runtime:context(): any
	return {
		get_state = function(name: string)
			return self:_get_state(name)
		end,
		resolve_ref = function(name: string)
			return self.queries:resolve(name)
		end,
		functions = self.library.functions,
		actions = self.library:actions(),
	}
end

-- Evaluates and syncs queries and errors.
function Runtime:_refresh()
	local rounds = 2 + (if self.result then #self.result.queries else 0)
	for _ = 1, rounds do
		self:_pass()
		if not self.queries:take_changed() then
			break
		end
	end
	self:_publish_errors()
	self.revision += 1
end

function Runtime:_pass()
	local result = self.result
	if result == nil then
		self.root = nil
		return
	end
	if self.declarations == nil or not V.equal(self.declarations, result.state) then
		self.store:initialize(result.state, self.persisted)
		self.declarations = result.state
	end
	local errors = {}
	local cx = self:context()
	local tree = Ev.tree(cx, self.library, errors)
	self.root = Ev.evaluate_root(result.root, result.root_expression, tree)
	self.eval_errors = errors
	if self.streaming or not self.active then
		return
	end
	local tools = {}
	for _, m in result.mutations do
		local tool = ""
		if m.tool then
			local v = Ev.evaluate(m.tool, cx, nil)
			tool = if type(v) == "string" then v else V.js_string(v)
		end
		table.insert(tools, { m.statement_id, tool })
	end
	self.queries:evaluate_statements(result.queries, self:_env())
	self.queries:register_mutations(tools)
end

function Runtime:_env(): any
	return {
		get_state = function(name: string)
			return self:_get_state(name)
		end,
		functions = self.library.functions,
		actions = self.library:actions(),
	}
end

-- A parser error as the error report lists it (lang-core `enrichErrors`):
-- no empty path, and a hint for the model.
local function enrich(error: any, library: any): any
	local e = table.clone(error)
	if e.path == "" then
		e.path = nil
	end
	local component = e.component or ""
	if e.code == "unknown-component" and #library.components > 0 then
		e.hint = "Available components: " .. table.concat(library.components, ", ")
	elseif e.code == "missing-required" or e.code == "null-required" then
		local def = J.get(J.get(library.schema, "$defs"), component)
		local props = J.get(def, "properties")
		if J.is_object(props) then
			local required = {}
			local r = J.get(def, "required")
			if J.is_array(r) then
				for _, k in r do
					required[k] = true
				end
			end
			local params = {}
			for _, k in J.keys(props) do
				table.insert(params, if required[k] then k .. "*" else k)
			end
			e.hint = `Signature: {component}({table.concat(params, ", ")}) — * marks required`
		else
			e.hint = nil
		end
	elseif e.code == "inline-reserved" then
		e.hint = `Declare as a top-level statement: myVar = {component}(...)`
	end
	return e
end

-- lang-core's error report: nothing while streaming (one empty list if
-- errors were reported), else every error once the list changes.
function Runtime:_publish_errors()
	if self.streaming then
		if self.reported ~= "" then
			self.reported = ""
			self.errors = {}
			self.errors_out = {}
		end
		return
	end
	local list = {}
	if V.trim(self.parser:text()) ~= "" and (self.result == nil or self.result.meta.statement_count == 0) then
		local e = E.new("parser", "parse-failed", "Response could not be parsed as valid openui-lang")
		e.hint = `The entire response must be valid openui-lang code starting with root = {self.library.root or "Root"}(...)`
		table.insert(list, e)
	end
	if self.result then
		for _, e in self.result.meta.errors do
			table.insert(list, enrich(e, self.library))
		end
	end
	for _, e in self.eval_errors do
		table.insert(list, e)
	end
	for _, e in self.queries:errors() do
		table.insert(list, e)
	end
	local parts = table.create(#list)
	for i, e in list do
		parts[i] = E.to_json(e)
	end
	local key = J.encode(J.array(parts))
	if key == self.reported then
		return
	end
	self.reported = key
	self.errors = list
	self.errors_out = table.clone(list)
end

-- Evaluates `ast` against the current state and results.
function Runtime:evaluate(ast: any): any
	return Ev.evaluate(ast, self:context(), nil)
end

function Runtime:_set_state(key: string, value: any, pristine: boolean)
	if self.store:set(key, value, pristine) then
		-- The user's value wins from now on over a restored one.
		V.remove(self.persisted, key)
		self.state_changed = true
	end
end

-- ---- What views read and write ----

-- A `$variable` as stored (nil when absent).
function Runtime:variable(name: string): any
	return self.store:get(name)
end

local function unwrap(v: any): any
	if V.is_obj(v) and v.map.value ~= nil then
		return v.map.value
	end
	return v
end

-- A named field's value in `form` (page level without one): react-lang
-- `getFieldValue`. Nil when absent.
function Runtime:field(form: string?, name: string): any
	if form == nil then
		local v = self.store:get(name)
		return if v == nil then nil else unwrap(v)
	end
	local fields = self.store:get(form)
	if not V.is_obj(fields) then
		return nil
	end
	local v = fields.map[name]
	return if v == nil then nil else unwrap(v)
end

-- The user's input for a named field (react-lang `setFieldValue`): stored as
-- `{value, componentType}`.
function Runtime:set_field(form: string?, component_type: string?, name: string, value: any)
	local wrapped = V.obj_of("value", value)
	if component_type then
		V.set(wrapped, "componentType", component_type)
	end
	if form == nil then
		self:_set_state(name, wrapped, false)
	else
		local current = self.store:get(form)
		local data = if V.is_obj(current) then V.clone_obj(current) else V.obj()
		V.set(data, name, wrapped)
		self:_set_state(form, data, false)
	end
	self:_refresh()
end

-- The user's input through a binding (`$name = $value`).
function Runtime:write_binding(assign: any, input: any)
	local value = Ev.binding_value(assign, input, self:context())
	self:_set_state(assign.target, value, false)
	self:_refresh()
end

-- Marks a field the user changed: its validation rules show from now on.
function Runtime:touch(field: string)
	if not self.touched[field] then
		self.touched[field] = true
		self.revision += 1
	end
end

function Runtime:is_touched(field: string): boolean
	return self.touched[field] == true
end

function Runtime:_form_payload(form: string?): any
	if form ~= nil then
		local raw = self.store:get(form)
		if V.is_obj(raw) then
			return J.obj(form, V.to_json(raw))
		end
	end
	return V.to_json(self.store:snapshot())
end

function Runtime:_event(kind: string, params: any, message: string, form: string?)
	table.insert(self.events, {
		type = kind,
		params = params,
		human_friendly_message = message,
		form_state = self:_form_payload(form),
		form_name = form,
	})
end

-- A step object read from data, by its `type`.
local function data_step(data: any): any
	local function text(key: string): string
		local v = V.get(data, key)
		if type(v) == "string" then
			return v
		end
		return V.text(v)
	end
	local kind = V.get(data, "type")
	if type(kind) ~= "string" then
		return nil
	end
	if kind == "continue_conversation" then
		local context = V.get(data, "context")
		return { s = "to_assistant", message = text("message"), context = if context ~= UNDEF then context else nil }
	elseif kind == "open_url" then
		return { s = "open_url", url = text("url") }
	elseif kind == "reset" then
		local targets = {}
		local list = V.get(data, "targets")
		if V.is_arr(list) then
			for i = 1, #list do
				if type(list[i]) == "string" then
					table.insert(targets, list[i])
				end
			end
		end
		return { s = "reset", targets = targets }
	elseif kind == "run" then
		return {
			s = "run",
			statement_id = text("statementId"),
			ref_type = if V.get(data, "refType") == "mutation" then "mutation" else "query",
		}
	elseif kind == "set" then
		local ast = V.get(data, "valueAST")
		if V.is_ast(ast) then
			return { s = "set", target = text("target"), value = ast }
		end
	end
	return nil
end

-- A press (lang-core `triggerAction(label, formName, action)`): the action's
-- plan runs step by step; a legacy `{type, params}` object is sent as it is;
-- without an action the label goes to the assistant.
function Runtime:press(label: string, action: any, form: string?)
	if V.is_nullish(action) then
		action = nil
	end
	local steps = nil
	if action ~= nil then
		if V.is_plan(action) then
			steps = action.steps
		elseif V.is_obj(action) and action.map.steps ~= nil then
			steps = {}
			local list = action.map.steps
			if V.is_arr(list) then
				for i = 1, #list do
					table.insert(steps, { s = "data", value = list[i] })
				end
			end
		end
	end
	if steps then
		self:_run_steps(steps, 1, form, self.generation)
	elseif action ~= nil then
		local t = V.get(action, "type")
		local kind = if V.truthy(t) then V.js_string(t) else "continue_conversation"
		local actions = self.library:actions()
		if actions and rawget(actions, kind) ~= nil then
			return
		end
		local p = V.get(action, "params")
		local params = if V.is_obj(p) then V.to_json(p) else J.object()
		for _, key in { "url", "context" } do
			local v = V.get(action, key)
			if V.truthy(v) then
				J.set(params, key, V.to_json(v))
			end
		end
		self:_event(kind, params, label, form)
	else
		self:_event("continue_conversation", J.object(), label, form)
	end
	self:_refresh()
end

function Runtime:_run_steps(steps: { any }, start: number, form: string?, generation: number)
	if generation ~= self.generation or not self.active then
		return
	end
	for i = start, #steps do
		local step = steps[i]
		if step.s == "data" then
			step = data_step(step.value)
			if step == nil then
				continue
			end
		end
		local s = step.s
		if s == "run" and step.ref_type == "mutation" then
			local args = nil
			for _, m in (self.result and self.result.mutations) or {} do
				if m.statement_id == step.statement_id then
					args = m.args
					break
				end
			end
			local value = if args then self:evaluate(args) else V.obj()
			-- The plan waits for the answer; a mutation that cannot run stops it.
			local call = self.queries:fire_mutation(step.statement_id, value)
			if call then
				table.insert(self.plans, { call = call, steps = steps, next = i + 1, form = form, generation = generation })
			end
			return
		elseif s == "run" then
			self.queries:invalidate({ step.statement_id })
		elseif s == "to_assistant" then
			local params = if step.context ~= nil then J.obj("context", V.to_json(step.context)) else J.object()
			self:_event("continue_conversation", params, step.message, form)
		elseif s == "open_url" then
			self:_event("open_url", J.obj("url", step.url), "", form)
		elseif s == "custom" then
			self:_event(step.name, V.to_json(step.params), "", form)
		elseif s == "set" then
			self:_set_state(step.target, self:evaluate(step.value), false)
		elseif s == "reset" then
			for _, target in step.targets do
				local default = self.result and self.result.state.map[target]
				if default == nil or V.is_nullish(default) then
					default = NULL
				end
				self:_set_state(target, default, true)
			end
		end
	end
end

-- ---- Tools ----

-- The tool calls to run: `{ id, tool, args }` (args a value).
function Runtime:take_calls(): { any }
	return self.queries:take_calls()
end

-- The answer to tool call `id` (`ok` with a value, else a failure; see
-- queries.luau): query readers update, a plan waiting on a mutation
-- continues or stops.
function Runtime:complete_call(id: number, ok: boolean, outcome: any)
	local finished = self.queries:complete(id, ok, outcome, self:_env())
	if finished and finished.kind == "mutation" then
		for at, plan in self.plans do
			if plan.call == id then
				table.remove(self.plans, at)
				if finished.ok == true then
					self:_run_steps(plan.steps, plan.next, plan.form, plan.generation)
				end
				break
			end
		end
	end
	self:_refresh()
end

-- The queries that poll: `{ { id, seconds } }`.
function Runtime:polling(): { any }
	return self.queries:polling()
end

-- A polling tick of query `id`.
function Runtime:poll(id: string)
	self.queries:poll(id)
end

-- Fetches the failed queries again.
function Runtime:retry_queries()
	if self.streaming then
		return
	end
	local failed = self.queries:failed()
	if #failed > 0 then
		self.queries:invalidate(failed)
	end
end

-- ---- What the host receives ----

-- The action events since the last call, in order.
function Runtime:take_events(): { any }
	local out = self.events
	self.events = {}
	return out
end

-- The state (an object), when a user edit or a `@Set` / `@Reset` changed it since the last call.
function Runtime:take_state_update(): any
	if not self.state_changed then
		return nil
	end
	self.state_changed = false
	return self.store:snapshot()
end

-- The error list, when it changed since the last call (an empty list when a new stream began).
function Runtime:take_errors(): { any }?
	local out = self.errors_out
	self.errors_out = nil
	return out
end

return Runtime
