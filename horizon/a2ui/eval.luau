--!nonstrict
-- Evaluation of dynamic values against a surface's data model (horizon-a2ui
-- `eval.rs`): data bindings (`{"@path"}`), function calls (`{"@call"}`, run
-- here or routed to the agent), `formatString` templates, `@index`, check rules
-- and actions.
--
-- Scope: `{ path = "/items/2", indices = { 2 } }` (indices from 0, as the
-- protocol's). Mode: "Binding" (a property), "Check" (a check rule),
-- "Action" (a user gesture: only actions carry user activation).

local J = require("@self/json")
local E = require("@self/error")
local DM = require("@self/data_model")
local X = require("@self/expression")
local F = require("@self/functions")
local C = require("@self/catalog")
local Msg = require("@self/message")

local M = {}

-- ---- Scope ----

function M.root_scope()
	return { path = "/", indices = {} }
end

-- The scope of item `index` (from 0) of the list at `list_path` (an absolute pointer).
function M.item_scope(scope, list_path: string, index: number)
	local indices = table.clone(scope.indices)
	table.insert(indices, index)
	local base = string.gsub(list_path, "/+$", "")
	return { path = `{base}/{index}`, indices = indices }
end

-- ---- Agent calls ----

-- Calls routed to the agent with `callAgentFunction`, per surface. Reactive
-- calls (bindings, checks) with the same catalog, name and arguments share one
-- request and its answer; action calls always send a new request.
local AgentCalls = {}
AgentCalls.__index = AgentCalls

function M.agent_calls()
	return setmetatable({ next_id = 0, in_flight = {}, settled = {}, pending = {} }, AgentCalls)
end

function AgentCalls:next_call_id(surface_id: string): string
	self.next_id += 1
	return `{surface_id}-call-{self.next_id}`
end

-- Records the agent's answer (`ok`, then the value or `{code, message}`).
-- Returns whether the call was pending here.
function AgentCalls:settle(function_call_id: string, ok: boolean, outcome: any): boolean
	local key = self.pending[function_call_id]
	if key == nil then
		return false
	end
	self.pending[function_call_id] = nil
	if key ~= false then
		self.in_flight[key] = nil
		self.settled[key] = { ok = ok, outcome = outcome, call_id = function_call_id }
	end
	return true
end

-- Forgets every pending call (surface deleted); late answers are then ignored.
function AgentCalls:cancel()
	table.clear(self.pending)
	table.clear(self.in_flight)
end

function AgentCalls:is_pending(function_call_id: string): boolean
	return self.pending[function_call_id] ~= nil
end

-- ---- Env ----

local Env = {}
Env.__index = Env

-- `fields`: surface_id, data, catalogs (id → catalog), functions,
-- default_catalog?, agent? (AgentCalls), outbox? (list), effects? (list).
function M.env(fields)
	local env = setmetatable(fields, Env)
	env.surface_id = env.surface_id or ""
	env.pending = false
	return env
end

-- An environment that only reads `data` (no agent, no effects).
function M.detached(data, catalogs, functions, default_catalog: string?)
	return M.env({ data = data, catalogs = catalogs, functions = functions, default_catalog = default_catalog })
end

-- Resolves a dynamic value: bindings and calls are evaluated, plain objects
-- and arrays recursively, `@@key` unescapes to `@key`.
function Env:resolve(value: any, scope, mode: string): any
	if J.is_object(value) then
		local path = value["@path"]
		if path ~= nil then
			if type(path) ~= "string" then
				E.raise(E.expression("@path must be a string"))
			end
			return self:read(path, scope)
		end
		if value["@call"] ~= nil then
			return self:call(value, scope, mode, nil)
		end
		local out = J.object()
		for _, key in J.keys(value) do
			local name = key
			if string.sub(key, 1, 1) == "@" then
				if string.sub(key, 2, 2) == "@" then
					name = string.sub(key, 2)
				else
					E.raise(E.expression(`Unknown directive '{key}'`))
				end
			end
			J.set(out, name, self:resolve(value[key], scope, mode))
		end
		return out
	elseif J.is_array(value) then
		local out = table.create(#value)
		for i, item in value do
			out[i] = self:resolve(item, scope, mode)
		end
		return J.array(out)
	end
	return value
end

-- The data at `path` (relative to the scope) as the model holds it (not a
-- copy: read only), `J.NULL` when absent.
function Env:read_ref(path: string, scope): any
	local absolute = DM.resolve(scope.path, path)
	local ok, segments = E.try(DM.segments, absolute)
	if not ok then
		E.raise(E.expression(segments.message))
	end
	local value = DM.lookup(self.data, segments)
	if value == nil then
		return J.NULL
	end
	return value
end

-- The data at `path` (relative to the scope), a copy; `J.NULL` when absent.
function Env:read(path: string, scope): any
	return J.clone(self:read_ref(path, scope))
end

-- Evaluates a `FunctionCall` object. `inherited` is the catalog of an
-- enclosing `formatString` template.
function Env:call(call: any, scope, mode: string, inherited: string?): any
	local name = call["@call"]
	if type(name) ~= "string" then
		E.raise(E.expression("@call must be a string"))
	end
	local explicit = call.catalogId
	if explicit ~= nil and type(explicit) ~= "string" then
		E.raise(E.validation("catalogId must be a string"))
	end
	local args = J.object()
	local given = call.args
	if given ~= nil then
		if not J.is_object(given) then
			E.raise(E.expression(`args of '{name}' must be an object`))
		end
		for _, key in J.keys(given) do
			J.set(args, key, self:resolve(given[key], scope, mode))
		end
	end
	return self:invoke(name, explicit or inherited, args, scope, mode)
end

-- The catalog a call or component resolves to: its own id, else the surface default.
function Env:catalog(explicit: string?, what: string)
	local id = explicit or self.default_catalog
	if id == nil then
		E.raise(E.catalog(`{what} has no catalogId and the surface has no default catalogId`))
	end
	local catalog = self.catalogs[id]
	if catalog == nil or catalog.protocol_version ~= C.PROTOCOL_VERSION then
		E.raise(E.catalog(`Catalog not found: {id}`))
	end
	return catalog
end

function Env:invoke(name: string, catalog_id: string?, args: any, scope, mode: string): any
	if string.sub(name, 1, 1) == "@" then
		if name ~= "@index" then
			E.raise(E.expression(`Unknown system function '{name}'`))
		end
		local index = scope.indices[#scope.indices]
		if index == nil then
			E.raise(
				E.expression("@index function can only be evaluated inside a collection template iteration scope.")
			)
		end
		local offset = args.offset
		return index + (if type(offset) == "number" then offset else 0)
	end
	local catalog = self:catalog(catalog_id, `Function call '{name}'`)
	local def = catalog:fn(name)
	if def then
		if not C.renderer_may_call(def) then
			E.raise(E.expression(`Function '{name}' cannot be called by renderer (allowedCallers is agentOnly)`))
		end
		if def.requires_user_activation and mode ~= "Action" then
			E.raise(E.expression(`Function '{name}' requires user activation`))
		end
	end
	if def and self.functions:has(name) then
		if name == "formatString" then
			return self:format_string(args, scope, mode, catalog.id)
		elseif name == "openUrl" then
			local url = F.checked_url(if args.url == nil then J.NULL else args.url)
			if url ~= nil and self.effects then
				table.insert(self.effects, { type = "open_url", url = url })
			end
			return J.NULL
		end
		local env = self
		local context = {
			surface_id = self.surface_id,
			data = self.data,
			scope = scope,
			mode = mode,
			write = function(_, path: string, value: any)
				if env.effects == nil or mode ~= "Action" then
					E.raise(E.expression("Only actions may write to the data model"))
				end
				table.insert(env.effects, {
					type = "write",
					surface_id = env.surface_id,
					path = DM.resolve(scope.path, path),
					value = value,
				})
			end,
		}
		return self.functions:get(name)(args, context)
	end
	return self:route_to_agent(name, catalog.id, args, mode)
end

function Env:route_to_agent(name: string, catalog_id: string, args: any, mode: string): any
	local agent, outbox = self.agent, self.outbox
	if agent == nil or outbox == nil then
		E.raise(
			E.expression(
				`Function '{name}' is not available: it is not implemented by the renderer and no agent connection exists`
			)
		)
	end
	local call = J.obj("@call", name, "catalogId", catalog_id, "args", args)
	local surface_id = self.surface_id
	local function send(key: string | false): string
		local function_call_id = agent:next_call_id(surface_id)
		agent.pending[function_call_id] = key
		table.insert(outbox, Msg.call_agent_function(surface_id, function_call_id, J.clone(call)))
		return function_call_id
	end
	if mode == "Action" then
		send(false)
		return J.NULL
	end
	local key = J.encode(call)
	local settled = agent.settled[key]
	if settled then
		if settled.ok then
			return J.clone(settled.outcome)
		end
		local err = settled.outcome
		E.raise(
			E.with_call(
				E.expression(`Agent function '{name}' failed: {err.message} ({err.code})`),
				settled.call_id
			)
		)
	end
	self.pending = true
	if agent.in_flight[key] == nil then
		agent.in_flight[key] = send(key)
	end
	return J.NULL
end

function Env:format_string(args: any, scope, mode: string, catalog_id: string): any
	local template = args.value
	if template == nil then
		template = ""
	elseif type(template) ~= "string" then
		return F.to_text(template)
	end
	local out = {}
	for _, part in X.parse_template(template) do
		table.insert(out, F.to_text(self:expr(part, scope, mode, catalog_id)))
	end
	return table.concat(out)
end

function Env:expr(expr, scope, mode: string, catalog_id: string): any
	if expr.kind == "literal" then
		return expr.value
	elseif expr.kind == "path" then
		return self:read(expr.path, scope)
	end
	local resolved = J.object()
	for _, arg in expr.args do
		J.set(resolved, arg.key, self:expr(arg.value, scope, mode, catalog_id))
	end
	return self:invoke(expr.name, catalog_id, resolved, scope, mode)
end

-- Evaluates `@checks` rules into ValidationResult objects, one per rule.
function Env:checks(rules: any, scope): { any }
	local out = {}
	if not J.is_array(rules) then
		return out
	end
	for _, rule in rules do
		table.insert(out, self:check(rule, scope))
	end
	return out
end

local function failed(message: string?): any
	local result = J.obj("valid", false, "severity", "error")
	if message ~= nil then
		J.set(result, "message", message)
	end
	return result
end

function Env:check(rule: any, scope): any
	local fallback = J.get(rule, "message")
	if type(fallback) ~= "string" then
		fallback = nil
	end
	local condition = J.get(rule, "condition")
	if condition == nil then
		return failed(fallback)
	end
	local path_bound = J.get(condition, "@path") ~= nil
	self.pending = false
	local ok, outcome = E.try(self.resolve, self, condition, scope, "Check")
	local pending = self.pending
	self.pending = false
	if pending then
		return J.obj("valid", true)
	end
	if not ok then
		return failed(fallback or outcome.message)
	end
	if J.is_object(outcome) and type(outcome.valid) == "boolean" then
		local result = J.clone(outcome)
		if result.valid == true then
			return result
		end
		local own = result.message
		if type(own) ~= "string" then
			own = nil
		end
		local message
		if path_bound then
			message = own or fallback
		else
			message = fallback or own
		end
		if message ~= nil then
			J.set(result, "message", message)
		end
		if result.severity == nil then
			J.set(result, "severity", "error")
		end
		return result
	end
	if F.to_bool(outcome) then
		return J.obj("valid", true)
	end
	return failed(fallback)
end

-- Runs an `Action` the user triggered on `source`. An `event` resolves its
-- context and user message into an action event for the agent; a
-- `functionCall` runs (here or on the agent) and returns nil.
function Env:action(action: any, source: string, scope, metadata: any?): any
	local function invalid(message: string)
		E.raise(E.with_code(E.validation(message), E.code.INVALID_ACTION))
	end
	if not J.is_object(action) then
		invalid("An action must be an object")
	end
	if metadata ~= nil then
		Msg.check_metadata(metadata, "action metadata")
	end
	local call = action.functionCall
	if call ~= nil then
		if not J.is_object(call) then
			invalid("action.functionCall must be an object")
		end
		self:call(call, scope, "Action", nil)
		return nil
	end
	local event = action.event
	if not J.is_object(event) then
		event = action
	end
	local name = event.name
	if type(name) ~= "string" then
		invalid("action.event.name is required")
	end
	local context = J.object()
	local entries = event.context
	if J.is_object(entries) then
		for _, key in J.keys(entries) do
			J.set(context, key, self:resolve(entries[key], scope, "Action"))
		end
	end
	local user_message = nil
	local given = event.userMessage
	if given ~= nil then
		if type(given) == "string" or J.is_object(given) then
			user_message = F.to_text(self:resolve(given, scope, "Action"))
		else
			invalid("action.event.userMessage must be a DynamicString")
		end
	end
	return {
		name = name,
		surface_id = self.surface_id,
		source_component_id = source,
		timestamp = F.now_iso8601(),
		user_message = user_message,
		context = context,
		metadata = metadata,
	}
end

return table.freeze(M)
