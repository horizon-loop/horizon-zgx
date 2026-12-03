--!nonstrict
-- The message processor (horizon-a2ui `processor.rs`): applies agent →
-- renderer messages to surfaces (create, update components, update data,
-- delete), answers `callRendererFunction`, settles `agentFunctionResponse`,
-- validates what arrives, and queues every renderer → agent message
-- (actions, agent function calls, function responses, errors) in an outbox
-- the session drains. Pure Luau: no `ui.*`.

local J = require("@self/json")
local E = require("@self/error")
local C = require("@self/catalog")
local DM = require("@self/data_model")
local Ev = require("@self/eval")
local X = require("@self/expression")
local F = require("@self/functions")
local Msg = require("@self/message")
local R = require("@self/resolve")

local M = {}

-- The deepest JSON nesting a component may carry.
M.MAX_VALUE_DEPTH = 50

-- Which completeness rules a processor enforces. STRICT is the validator's
-- view (every `updateComponents` must leave a complete tree); RELAXED is
-- progressive rendering, where components may arrive before their parents
-- and references may dangle until they are filled in.
M.STRICT = table.freeze({
	allow_orphan_components = false,
	allow_dangling_references = false,
	allow_missing_root = false,
	-- Components, properties and functions the resolved catalog does not
	-- declare. Undeclared functions are then routed to the agent.
	allow_unknown_elements = false,
	-- Deepest component nesting from the root.
	max_depth = 64,
})
M.RELAXED = table.freeze({
	allow_orphan_components = true,
	allow_dangling_references = true,
	allow_missing_root = true,
	allow_unknown_elements = true,
	max_depth = 64,
})

local function not_found(surface_id: string)
	return E.with_surface(E.integrity(`Surface not found for message: {surface_id}`), surface_id)
end

local function touch(surface)
	surface.version += 1
	table.clear(surface.reported)
end

-- `['a', 'b']`, the reference validators' spelling.
local function python_list(items: { string }): string
	local quoted = {}
	for _, item in items do
		table.insert(quoted, `'{item}'`)
	end
	return "[" .. table.concat(quoted, ", ") .. "]"
end

local function depth(value: any): number
	if J.is_array(value) then
		local deepest = 0
		for _, item in value do
			deepest = math.max(deepest, depth(item))
		end
		return 1 + deepest
	elseif J.is_object(value) then
		local deepest = 0
		for _, key in J.keys(value) do
			deepest = math.max(deepest, depth(value[key]))
		end
		return 1 + deepest
	end
	return 0
end

-- Whether a component calls `@index` anywhere outside nested template scopes.
local function uses_index(value: any): boolean
	if J.is_object(value) then
		if value["@call"] == "@index" then
			return true
		end
		for _, key in J.keys(value) do
			if uses_index(value[key]) then
				return true
			end
		end
		return false
	elseif J.is_array(value) then
		for _, item in value do
			if uses_index(item) then
				return true
			end
		end
		return false
	elseif type(value) == "string" then
		return string.find(value, "${@index", 1, true) ~= nil
	end
	return false
end

-- Where a parent holds `child`: `/children/2` for a list, `/child` for a single reference.
local function child_slot(parent: any, child: string): string?
	for _, key in J.keys(parent) do
		local value = parent[key]
		if type(value) == "string" then
			if value == child and key ~= "id" and key ~= "component" then
				return `/{key}`
			end
		elseif J.is_array(value) then
			for i, id in value do
				if id == child then
					return `/{key}/{i - 1}`
				end
			end
		end
	end
	return nil
end

local function is_binding_or_call(value: any): boolean
	return J.is_object(value) and (value["@path"] ~= nil or value["@call"] ~= nil)
end

-- Whether a literal argument fits the declared JSON type; bindings and calls
-- are checked when they run.
local function literal_matches(schema: any, value: any): boolean
	if is_binding_or_call(value) then
		return true
	end
	local kind = J.get(schema, "type")
	if kind == "string" then
		return type(value) == "string"
	elseif kind == "number" then
		return type(value) == "number"
	elseif kind == "integer" then
		return type(value) == "number" and value == math.floor(value)
	elseif kind == "boolean" then
		return type(value) == "boolean"
	elseif kind == "array" then
		return J.is_array(value)
	elseif kind == "object" then
		return J.is_object(value)
	end
	return true
end

-- What a literal property value should have been, when it does not fit its
-- declared type or enum.
local function literal_mismatch(def, key: string, schema: any, value: any): string?
	if is_binding_or_call(value) then
		return nil
	end
	local kind = def.dynamic[key]
	local fits
	if kind == "String" then
		fits = type(value) == "string"
	elseif kind == "Number" then
		fits = type(value) == "number"
	elseif kind == "Boolean" then
		fits = type(value) == "boolean"
	elseif kind == "StringList" then
		fits = J.is_array(value)
		if fits then
			for _, item in value do
				if type(item) ~= "string" then
					fits = false
					break
				end
			end
		end
	else
		fits = literal_matches(schema, value)
	end
	if not fits then
		if kind then
			return `a {kind} or a binding`
		end
		local t = J.get(schema, "type")
		return `of type {if type(t) == "string" then t else "?"}`
	end
	local allowed = J.get(schema, "enum")
	if not J.is_array(allowed) then
		return nil
	end
	for _, option in allowed do
		if J.equal(option, value) then
			return nil
		end
	end
	return `one of {J.encode(allowed)}`
end

local function check_template_callable(catalog, expr): string?
	if expr.kind ~= "call" then
		return nil
	end
	local name = expr.name
	if string.sub(name, 1, 1) ~= "@" then
		local def = catalog:fn(name)
		if def == nil then
			return `Function '{name}' is not registered`
		end
		if not C.agent_may_call(def) or def.requires_user_activation then
			return `Function '{name}' cannot be called by agent`
		end
	end
	for _, arg in expr.args do
		local err = check_template_callable(catalog, arg.value)
		if err then
			return err
		end
	end
	return nil
end

-- `callRendererFunction` may run only functions the catalog lets the agent
-- call, and so may every call nested in its arguments. Functions needing user
-- activation never run for the agent. Returns the refusal, or nil.
local function check_agent_callable(catalog, call: any): string?
	if J.is_object(call) then
		local name = call["@call"]
		if type(name) == "string" and string.sub(name, 1, 1) ~= "@" then
			local def = catalog:fn(name)
			if def == nil then
				return `Function '{name}' is not registered in catalog '{catalog.id}'`
			end
			if not C.agent_may_call(def) then
				return `Function '{name}' cannot be called by agent (allowedCallers is rendererOnly).`
			end
			if def.requires_user_activation then
				return `Function '{name}' requires user activation`
			end
			local template = J.get(call.args, "value")
			if name == "formatString" and type(template) == "string" then
				local ok, parts = E.try(X.parse_template, template)
				if not ok then
					return parts.message
				end
				for _, part in parts do
					local err = check_template_callable(catalog, part)
					if err then
						return err
					end
				end
			end
		end
		for _, key in J.keys(call) do
			local err = check_agent_callable(catalog, call[key])
			if err then
				return err
			end
		end
	elseif J.is_array(call) then
		for _, item in call do
			local err = check_agent_callable(catalog, item)
			if err then
				return err
			end
		end
	end
	return nil
end

-- ---- MessageProcessor ----

local Processor = {}
Processor.__index = Processor

-- A processor with `catalogs` (a list of catalogs; default the Basic Catalog)
-- and relaxed validation.
function M.new(catalogs: { any }?)
	local self = setmetatable({
		catalogs = {},
		functions = F.new(),
		surfaces = {},
		config = M.RELAXED,
		outbox = {},
		effects = {},
	}, Processor)
	for _, catalog in catalogs or { C.basic() } do
		self.catalogs[catalog.id] = catalog
	end
	return self
end

function Processor:with_validation(config)
	self.config = config
	return self
end

function Processor:validation()
	return self.config
end

function Processor:set_validation(config)
	self.config = config
end

-- Registers a catalog; raises a catalog error when a different catalog
-- already holds its id.
function Processor:add_catalog(catalog)
	local existing = self.catalogs[catalog.id]
	if existing and not J.equal(existing.document, catalog.document) then
		E.raise(E.catalog(`A different catalog is already registered as '{catalog.id}'`))
	end
	self.catalogs[catalog.id] = catalog
end

-- The renderer functions; register host capabilities here (`register(name, fn(args, ctx))`).
function Processor:functions_registry()
	return self.functions
end

function Processor:surface(id: string)
	for _, surface in self.surfaces do
		if surface.id == id then
			return surface
		end
	end
	return nil
end

-- Takes the queued renderer → agent messages.
function Processor:drain_outbox(): { any }
	local out = self.outbox
	self.outbox = {}
	return out
end

-- Takes the queued effects (URLs to open).
function Processor:drain_effects(): { any }
	local out = self.effects
	self.effects = {}
	return out
end

function Processor:has_outbound(): boolean
	return #self.outbox > 0 or #self.effects > 0
end

-- `a2uiRendererCapabilities` for transport metadata.
function Processor:capabilities(include_inline: boolean?): any
	local ids = {}
	for _, id in C.sorted_keys(self.catalogs) do
		if self.catalogs[id].protocol_version == C.PROTOCOL_VERSION then
			table.insert(ids, id)
		end
	end
	local capabilities = J.obj("supportedCatalogIds", J.array(ids))
	if include_inline then
		local inline = {}
		for _, id in ids do
			local document = self.catalogs[id].document
			if document ~= J.NULL then
				table.insert(inline, document)
			end
		end
		J.set(capabilities, "inlineCatalogs", J.array(inline))
	end
	return J.obj(C.PROTOCOL_VERSION, capabilities)
end

-- `a2uiRendererDataModel`: the data models of the surfaces that asked for `sendDataModel`.
function Processor:data_model_metadata(): any
	local surfaces = J.object()
	for _, surface in self.surfaces do
		if surface.send_data_model then
			J.set(surfaces, surface.id, surface.data.root)
		end
	end
	return J.obj("version", C.PROTOCOL_VERSION, "surfaces", surfaces)
end

-- Parses and applies text: one JSON envelope, a JSON array of envelopes,
-- `{"messages": […]}`, or JSON Lines. Every failure is also queued as an
-- `error` message; lines after a failing line still apply. Returns the errors.
function Processor:process_str(text: string): { any }
	local value = J.try_decode(text)
	if value ~= nil then
		local err = self:process(value)
		return if err then { err } else {}
	end
	local errors = {}
	for _, line in string.split(text, "\n") do
		line = string.gsub(line, "^%s+", "")
		line = string.gsub(line, "%s+$", "")
		if line ~= "" then
			local parsed, problem = J.try_decode(line)
			if parsed == nil then
				table.insert(errors, self:report(E.parse(`Invalid JSON: {problem}`)))
			else
				local err = self:process(parsed)
				if err then
					table.insert(errors, err)
				end
			end
		end
	end
	return errors
end

-- Applies one envelope, an array of envelopes or a `{"messages": […]}`
-- wrapper (J values). Stops at the first failure, which is returned and
-- queued as an `error` message; the failing message changes nothing.
-- Returns nil on success.
function Processor:process(input: any): any?
	local list = if J.is_array(input) then input else nil
	if list == nil and J.is_object(input) and J.is_array(input.messages) then
		list = input.messages
	end
	if list then
		for _, message in list do
			local err = self:process(message)
			if err then
				return err
			end
		end
		return nil
	end
	local ok, message = E.try(Msg.from_json, input)
	if not ok then
		return self:report(message)
	end
	local surface_id = Msg.surface_id(message)
	local applied, err = E.try(self.apply, self, message)
	if applied then
		return nil
	end
	if surface_id ~= nil and err.function_call_id == nil then
		E.with_surface(err, surface_id)
	end
	return self:report(err)
end

function Processor:report(err)
	table.insert(self.outbox, Msg.error(E.clone(err)))
	return err
end

function Processor:apply(message)
	local kind = message.type
	if kind == "createSurface" then
		self:create_surface(message)
	elseif kind == "updateComponents" then
		local surface = self:surface(message.surface_id)
		if surface == nil then
			E.raise(not_found(message.surface_id))
		end
		surface.components = self:candidate(surface, message.components, "/components")
		touch(surface)
	elseif kind == "updateDataModel" then
		local surface = self:surface(message.surface_id)
		if surface == nil then
			E.raise(not_found(message.surface_id))
		end
		if message.value == J.NULL then
			surface.data:delete(message.path)
		else
			surface.data:set(message.path, message.value)
		end
		touch(surface)
	elseif kind == "deleteSurface" then
		for i, surface in self.surfaces do
			if surface.id == message.surface_id then
				table.remove(self.surfaces, i)
				surface.agent:cancel()
				break
			end
		end
	elseif kind == "callRendererFunction" then
		local ok, outcome = self:call_renderer_function(message)
		table.insert(self.outbox, Msg.function_response(message.function_call_id, ok, outcome))
	else
		local id = message.function_call_id
		local owner
		for _, surface in self.surfaces do
			if surface.agent:is_pending(id) then
				owner = surface
				break
			end
		end
		if owner == nil then
			return
		end
		owner.agent:settle(id, message.ok, if message.ok then message.value else message.error)
		touch(owner)
		if not message.ok then
			local text = `Agent function failed: {message.error.message} ({message.error.code})`
			self:report(E.with_call(E.expression(text), id))
		end
	end
end

function Processor:create_surface(create)
	if self:surface(create.surface_id) then
		E.raise(E.integrity(`Surface '{create.surface_id}' already exists`))
	end
	if create.catalog_id ~= nil then
		self:env_catalog(create.catalog_id, nil, "Surface")
	end
	local surface = {
		id = create.surface_id,
		catalog_id = create.catalog_id,
		send_data_model = create.send_data_model,
		metadata = create.metadata,
		components = J.object(),
		data = DM.new(if create.data_model ~= nil then J.clone(create.data_model) else J.object()),
		agent = Ev.agent_calls(),
		version = 1,
		reported = {},
	}
	if #create.components > 0 then
		surface.components = self:candidate(surface, create.components, "/components")
	end
	table.insert(self.surfaces, surface)
end

function Processor:env_catalog(explicit: string?, default: string?, what: string)
	local env = Ev.detached(J.NULL, self.catalogs, self.functions, default)
	return env:catalog(explicit, what)
end

-- `surface`'s components with `components` merged in, checked component by
-- component and then as a tree.
function Processor:candidate(surface, components: any, at: string): any
	local seen = {}
	local merged = J.object()
	for _, id in J.keys(surface.components) do
		J.set(merged, id, surface.components[id])
	end
	for i, component in components do
		local index = i - 1
		local path = `{at}/{index}`
		component = self:normalize_envelope(surface, component)
		local id = self:check_component(surface, component, path)
		if seen[id] ~= nil then
			E.raise(E.with_path(E.integrity(`Duplicate component id '{id}' in one message`), `{path}/id`))
		end
		seen[id] = index
		J.set(merged, id, component)
	end
	self:check_tree(surface, merged, seen, at)
	return merged
end

-- Older agents write the envelope keys without the `@` sigil. `catalogId` and
-- `metadata` count as `@catalogId` and `@metadata` when the component they
-- would route to does not declare a property of that name.
function Processor:normalize_envelope(surface, component: any): any
	if not J.is_object(component) then
		return component
	end
	local object = J.object()
	for _, key in J.keys(component) do
		J.set(object, key, component[key])
	end
	local name = object.component
	if type(name) ~= "string" then
		name = ""
	end
	local function declares(catalog_id: string?, key: string): boolean
		local ok, catalog = E.try(self.env_catalog, self, catalog_id, surface.catalog_id, "Component")
		if not ok then
			return false
		end
		local def = catalog:component(name)
		return def ~= nil and def.properties[key] ~= nil
	end
	local legacy = object.catalogId
	if
		object["@catalogId"] == nil
		and type(legacy) == "string"
		and self.catalogs[legacy] ~= nil
		and not declares(legacy, "catalogId")
	then
		J.remove(object, "catalogId")
		J.set(object, "@catalogId", legacy)
	end
	local catalog_id = object["@catalogId"]
	if type(catalog_id) ~= "string" then
		catalog_id = nil
	end
	if
		object["@metadata"] == nil
		and J.get(object.metadata, "extensions") ~= nil
		and not declares(catalog_id, "metadata")
	then
		local metadata = J.remove(object, "metadata")
		J.set(object, "@metadata", metadata)
	end
	return object
end

-- The catalog definition of a component, or nil; raises when its catalog is missing.
function Processor:def_for(surface, component: any)
	local explicit = component["@catalogId"]
	if type(explicit) ~= "string" then
		explicit = nil
	end
	local id = component.id
	local what = `Component '{if type(id) == "string" then id else ""}'`
	local catalog = self:env_catalog(explicit, surface.catalog_id, what)
	local name = component.component
	return catalog:component(if type(name) == "string" then name else "")
end

-- Checks one component on its own; returns its id.
function Processor:check_component(surface, component: any, path: string): string
	local function invalid(at: string, message: string)
		E.raise(E.with_path(E.validation(message), path .. at))
	end
	if not J.is_object(component) then
		invalid("", "A component must be an object")
	end
	local id = component.id
	if type(id) ~= "string" then
		invalid("/id", "A component needs a string id")
	end
	local strict = not self.config.allow_unknown_elements
	if strict and not C.is_identifier(id) then
		invalid("/id", `Component id '{id}' is not a valid UAX #31 identifier`)
	end
	local name = component.component
	if type(name) ~= "string" then
		invalid("/component", `Component '{id}' needs a string 'component' type`)
	end
	if name == "Surface" then
		invalid("/component", "'Surface' is reserved for the surface container")
	end
	local catalog_key = component["@catalogId"]
	if catalog_key ~= nil and type(catalog_key) ~= "string" then
		invalid("/@catalogId", `@catalogId of component '{id}' must be a string`)
	end
	local metadata = component["@metadata"]
	if metadata ~= nil then
		local ok, err = E.try(Msg.check_metadata, metadata, `@metadata of component '{id}'`)
		if not ok then
			E.raise(E.with_path(err, `{path}/@metadata`))
		end
	end
	local a11y = component["@accessibility"]
	if a11y ~= nil and not J.is_object(a11y) then
		invalid("/@accessibility", `@accessibility of component '{id}' must be an object`)
	end
	for _, key in J.keys(component) do
		if string.sub(key, 1, 1) == "@" and not table.find(R.ENVELOPE_KEYS, key) then
			invalid(`/{key}`, `Unknown envelope key '{key}' on component '{id}'`)
		end
	end
	if depth(component) > M.MAX_VALUE_DEPTH then
		local message =
			`Global recursion limit exceeded: component '{id}' nests deeper than {M.MAX_VALUE_DEPTH}`
		E.raise(E.with_code(E.with_path(E.recursion(message), path), E.code.RECURSION_LIMIT_EXCEEDED))
	end
	local ok, def = E.try(self.def_for, self, surface, component)
	if not ok then
		E.raise(E.with_path(def, path))
	end
	local catalog_id = if type(catalog_key) == "string" then catalog_key else (surface.catalog_id or "")
	if def == nil then
		if strict then
			invalid("/component", `Unknown component '{name}' in catalog '{catalog_id}'`)
		end
	else
		if strict then
			for _, required in def.required do
				if required ~= "component" and component[required] == nil then
					invalid(`/{required}`, `Component '{id}' ({name}) is missing required property '{required}'`)
				end
			end
		end
		for _, key in J.keys(component) do
			if string.sub(key, 1, 1) ~= "@" and key ~= "id" and key ~= "component" then
				local schema = def.properties[key]
				if schema == nil then
					if strict then
						invalid(`/{key}`, `Unknown property '{key}' on component '{id}' ({name})`)
					end
				elseif strict then
					local expected = literal_mismatch(def, key, schema, component[key])
					if expected then
						invalid(`/{key}`, `Property '{key}' of component '{id}' ({name}) must be {expected}`)
					end
				end
			end
		end
	end
	for _, key in J.keys(component) do
		if key ~= "id" and key ~= "component" and key ~= "@catalogId" and key ~= "@metadata" then
			self:check_dynamic(surface, component[key], `{path}/{key}`, nil)
		end
	end
	return id
end

-- Checks bindings and calls inside a property value: reserved keys, function
-- names and catalogs.
function Processor:check_dynamic(surface, value: any, path: string, inherited: string?)
	if J.is_array(value) then
		for i, item in value do
			self:check_dynamic(surface, item, `{path}/{i - 1}`, inherited)
		end
	elseif J.is_object(value) then
		local binding = value["@path"]
		if binding ~= nil then
			if type(binding) ~= "string" or J.len(value) ~= 1 then
				E.raise(E.with_path(E.validation('A data binding is exactly {"@path": "<pointer>"}'), path))
			end
			return
		end
		local name = value["@call"]
		if name ~= nil then
			self:check_call(surface, value, name, path, inherited)
			return
		end
		for _, key in J.keys(value) do
			if string.sub(key, 1, 1) == "@" and string.sub(key, 1, 2) ~= "@@" then
				E.raise(E.with_path(E.validation(`Unknown directive '{key}'`), `{path}/{key}`))
			end
			self:check_dynamic(surface, value[key], `{path}/{key}`, inherited)
		end
	end
end

function Processor:check_call(surface, call: any, name: any, path: string, inherited: string?)
	local function invalid(message: string)
		E.raise(E.with_path(E.validation(message), path))
	end
	if type(name) ~= "string" then
		invalid("@call must be a string")
	end
	local args_path = `{path}/args`
	local args = call.args
	if args ~= nil and not J.is_object(args) then
		invalid(`args of '{name}' must be an object`)
	end
	if string.sub(name, 1, 1) == "@" then
		if name ~= "@index" then
			invalid(`Unknown system function '{name}'`)
		end
	else
		if not C.is_identifier(name) then
			invalid(`Function name '{name}' is not a valid UAX #31 identifier`)
		end
		local explicit = call.catalogId
		if explicit ~= nil and type(explicit) ~= "string" then
			invalid(`catalogId of call '{name}' must be a string`)
		end
		local catalog = self:env_catalog(explicit or inherited, surface.catalog_id, `Function call '{name}'`)
		local def = catalog:fn(name)
		if def == nil then
			if not self.config.allow_unknown_elements then
				invalid(`Unrecognized function '{name}'`)
			end
		else
			local schema = def.args
			local declared = J.get(schema, "properties")
			local required = J.get(schema, "required")
			if J.is_array(required) then
				for _, key in required do
					local key_text = if type(key) == "string" then key else ""
					if not (args ~= nil and args[key_text] ~= nil) then
						E.raise(
							E.with_path(
								E.validation(`Function '{name}' is missing argument '{key_text}'`),
								`{args_path}/{key_text}`
							)
						)
					end
				end
			end
			if J.is_object(declared) and args ~= nil then
				for _, key in J.keys(args) do
					local arg_schema = declared[key]
					if arg_schema ~= nil and not literal_matches(arg_schema, args[key]) then
						E.raise(
							E.with_path(
								E.validation(`Argument '{key}' of '{name}' has the wrong type`),
								`{args_path}/{key}`
							)
						)
					end
				end
			end
		end
		local template = J.get(args, "value")
		if name == "formatString" and type(template) == "string" then
			local ok, parts = E.try(X.parse_template, template)
			if not ok then
				E.raise(E.with_path(E.validation(parts.message), args_path))
			end
			for _, part in parts do
				self:check_template_call(surface, part, catalog.id, args_path)
			end
		end
	end
	if args ~= nil then
		for _, key in J.keys(args) do
			self:check_dynamic(surface, args[key], `{args_path}/{key}`, nil)
		end
	end
end

function Processor:check_template_call(surface, expr, catalog_id: string, path: string)
	if expr.kind ~= "call" then
		return
	end
	if string.sub(expr.name, 1, 1) ~= "@" then
		local catalog = self:env_catalog(catalog_id, surface.catalog_id, "Function call")
		if catalog:fn(expr.name) == nil and not self.config.allow_unknown_elements then
			E.raise(E.with_path(E.validation(`Unrecognized function '{expr.name}'`), path))
		end
	end
	for _, arg in expr.args do
		self:check_template_call(surface, arg.value, catalog_id, path)
	end
end

local function visit(id: string, edges, state)
	local mark = state[id]
	if mark == 1 then
		E.raise(E.recursion(`Circular reference detected at component '{id}'`))
	elseif mark ~= nil then
		return
	end
	state[id] = 1
	for _, edge in edges[id] or {} do
		visit(edge.child, edges, state)
	end
	state[id] = 2
end

-- Tree rules over the merged components: cycles, dangling references, root,
-- depth, composition constraints, `@index` only under list templates,
-- orphans. `indices` maps the ids of this message to their position in it,
-- for error paths under `at`.
function Processor:check_tree(surface, components: any, indices: { [string]: number }, at: string)
	local config = self.config
	local function with_path_of(err, id: string, suffix: string?)
		local index = indices[id]
		if index ~= nil then
			E.with_path(err, `{at}/{index}` .. (suffix or ""))
		end
		return err
	end
	local edges = {}
	local edge_ids = {}
	local types = {}
	for _, id in J.keys(components) do
		local component = components[id]
		if J.is_object(component) then
			local def = self:def_for(surface, component)
			local name = component.component
			types[id] = { name = if type(name) == "string" then name else "", def = def }
			if def then
				local templates = {}
				for _, list in C.reference_values(def, component) do
					local template = J.get(list, "componentId")
					if type(template) == "string" then
						templates[template] = true
					end
				end
				local children = {}
				for _, child in C.component_refs(def, component) do
					table.insert(children, { child = child, template = templates[child] == true })
				end
				edges[id] = children
				table.insert(edge_ids, id)
			end
		end
	end
	table.sort(edge_ids)
	local state = {}
	if edges.root then
		visit("root", edges, state)
	end
	for _, start in edge_ids do
		visit(start, edges, state)
	end
	for _, parent in edge_ids do
		for _, edge in edges[parent] do
			if components[edge.child] == nil and not config.allow_dangling_references then
				local message =
					`Dangling reference: component '{parent}' references missing component '{edge.child}'`
				E.raise(with_path_of(E.integrity(message), parent))
			end
		end
	end
	if components.root == nil then
		if config.allow_missing_root then
			return
		end
		E.raise(E.validation(`Surface '{surface.id}' has no component with id 'root'`))
	end
	local reachable = {}
	local stack = { { id = "root", parent_id = "Surface", parent_type = "Surface", in_template = false, level = 1 } }
	while #stack > 0 do
		local top = table.remove(stack) :: any
		local id = top.id
		if top.level > config.max_depth then
			local message = `Component tree is deeper than {config.max_depth} levels`
			E.raise(E.with_code(E.recursion(message), E.code.RECURSION_LIMIT_EXCEEDED))
		end
		local info = types[id]
		if info ~= nil then
			local name, def = info.name, info.def
			local allowed = def and def.allowed_parents
			if allowed and not table.find(allowed, top.parent_type) then
				local message = `Component '{id}' ({name}) cannot be placed under parent '{top.parent_id}' ({top.parent_type}). Allowed parents: {python_list(
					allowed
				)}.`
				E.raise(with_path_of(E.with_code(E.validation(message), E.code.UNALLOWED_PARENT), id))
			end
			local seen = reachable[id]
			if not (seen == true or seen == top.in_template) then
				reachable[id] = top.in_template or (seen == true)
				if not top.in_template and uses_index(components[id]) then
					local message =
						"@index function can only be evaluated inside a collection template iteration scope."
					E.raise(with_path_of(E.validation(message), id))
				end
				local children = edges[id] or {}
				for i = #children, 1, -1 do
					local edge = children[i]
					table.insert(stack, {
						id = edge.child,
						parent_id = id,
						parent_type = name,
						in_template = top.in_template or edge.template,
						level = top.level + 1,
					})
				end
				local allowed_children = def and def.allowed_children
				if allowed_children then
					for _, edge in children do
						local child_info = types[edge.child]
						if child_info and not table.find(allowed_children, child_info.name) then
							local message = `Container '{id}' ({name}) cannot contain child '{edge.child}' ({child_info.name}). Allowed children: {python_list(
								allowed_children
							)}.`
							local err = E.with_code(E.validation(message), E.code.UNALLOWED_CHILD)
							local slot = J.is_object(components[id]) and child_slot(components[id], edge.child) or nil
							E.raise(with_path_of(err, id, slot))
						end
					end
				end
			end
		end
	end
	if not config.allow_orphan_components then
		for _, id in J.keys(components) do
			if reachable[id] == nil then
				E.raise(with_path_of(E.integrity(`Component '{id}' is not reachable from 'root'`), id))
			end
		end
	end
end

-- Answers a `callRendererFunction`: `true, value` or `false, {code, message}`.
function Processor:call_renderer_function(call)
	local function reject(message: string)
		return false, { code = E.code.INVALID_FUNCTION_CALL, message = message }
	end
	local object = call.call
	local name = object["@call"]
	if type(name) ~= "string" then
		return reject("callFunction needs '@call'")
	end
	local catalog_id = object.catalogId
	if type(catalog_id) ~= "string" then
		return reject("callFunction needs 'catalogId'")
	end
	local data, surface = J.object(), nil
	if call.surface_id ~= nil then
		surface = self:surface(call.surface_id)
		if surface == nil then
			return reject(`No active surface '{call.surface_id}'`)
		end
		data = surface.data.root
	end
	local catalog = self.catalogs[catalog_id]
	if catalog == nil or catalog.protocol_version ~= C.PROTOCOL_VERSION then
		return reject(`Catalog not found: {catalog_id}`)
	end
	local refused = check_agent_callable(catalog, object)
	if refused then
		return reject(refused)
	end
	if not self.functions:has(name) or catalog:fn(name) == nil then
		return reject(`Function '{name}' is not registered on this renderer`)
	end
	local env = Ev.detached(data, self.catalogs, self.functions, surface and surface.catalog_id)
	local ok, value = E.try(env.call, env, object, Ev.root_scope(), "Binding", nil)
	if ok then
		return true, value
	end
	local code = if value.kind == "Catalog" then E.code.INVALID_FUNCTION_CALL else E.code.EXECUTION_ERROR
	return false, { code = code, message = value.message }
end

-- An evaluation environment for `surface`, wired to the agent channel and the effect queue.
function Processor:env(surface)
	return Ev.env({
		surface_id = surface.id,
		data = surface.data.root,
		catalogs = self.catalogs,
		functions = self.functions,
		default_catalog = surface.catalog_id,
		agent = surface.agent,
		outbox = self.outbox,
		effects = self.effects,
	})
end

-- The catalog definition of a stored component (nil when unknown).
function Processor:component_def(surface, component: any)
	local ok, def = E.try(self.def_for, self, surface, component)
	return if ok then def else nil
end

-- Resolves a component instance and reports new evaluation errors to the
-- agent (once each until the surface changes). Errors from agent functions
-- were reported when their answer arrived.
function Processor:resolve(surface, id: string, scope)
	local component = J.get(surface.components, id)
	if not J.is_object(component) then
		return nil
	end
	local env = self:env(surface)
	local resolved = R.resolve_component(env, self:component_def(surface, component), component, scope)
	for _, err in resolved.errors do
		local key = `{id}:{err.message}`
		if err.function_call_id == nil and not surface.reported[key] then
			surface.reported[key] = true
			local reported = E.with_code(E.with_surface(E.clone(err), surface.id), E.code.EXPRESSION_ERROR)
			table.insert(self.outbox, Msg.error(reported))
		end
	end
	return resolved
end

-- The instances `list` (a ChildList or id) expands to in `scope`: `{ {id, scope} }`.
function Processor:children(surface, list: any, scope): { any }
	return R.expand_children(self:env(surface), list, scope)
end

-- The child instances of instance `id`: every Child/ChildList it holds, expanded in `scope`.
function Processor:child_instances(surface, id: string, scope): { any }
	local component = J.get(surface.components, id)
	if not J.is_object(component) then
		return {}
	end
	local def = self:component_def(surface, component)
	if def == nil then
		return {}
	end
	local env = self:env(surface)
	local out = {}
	for _, list in C.reference_values(def, component) do
		for _, child in R.expand_children(env, list, scope) do
			table.insert(out, child)
		end
	end
	return out
end

-- Every instance reachable from `root`, depth first: `{ key, id, scope }`.
-- Stops at cycles and at the depth limit.
function Processor:instances(surface): { any }
	local out = {}
	local stack = { { id = "root", scope = Ev.root_scope(), level = 0 } }
	local path = {}
	while #stack > 0 do
		local top = table.remove(stack) :: any
		for i = #path, top.level + 1, -1 do
			path[i] = nil
		end
		local id = top.id
		if top.level <= self.config.max_depth and not table.find(path, id) and J.get(surface.components, id) ~= nil then
			table.insert(out, { key = R.instance_key(id, top.scope), id = id, scope = top.scope })
			local children = self:child_instances(surface, id, top.scope)
			table.insert(path, id)
			for i = #children, 1, -1 do
				table.insert(stack, { id = children[i].id, scope = children[i].scope, level = top.level + 1 })
			end
		end
	end
	return out
end

-- Runs the action stored at `key` on instance `id` (a user gesture). Returns
-- `event?, err?` as `run_action`.
function Processor:dispatch_action(surface_id: string, id: string, key: string, scope, metadata: any?)
	local surface = self:surface(surface_id)
	if surface == nil then
		return nil, not_found(surface_id)
	end
	local component = J.get(surface.components, id)
	if not J.is_object(component) then
		return nil, E.validation(`No component '{id}'`)
	end
	local action = component[key]
	if action == nil then
		return nil, E.validation(`Component '{id}' has no '{key}'`)
	end
	return self:run_action(surface_id, id, action, scope, metadata)
end

-- Runs an action value on behalf of instance `id` with optional
-- `action.metadata`: an `event` is queued for the agent and returned; a
-- `functionCall` runs here (its data model writes applied) or on the agent.
-- Failures are reported. Returns `event?, err?`.
function Processor:run_action(surface_id: string, id: string, action: any, scope, metadata: any?)
	local surface = self:surface(surface_id)
	if surface == nil then
		return nil, not_found(surface_id)
	end
	local env = self:env(surface)
	local ok, outcome = E.try(env.action, env, action, id, scope, metadata)
	-- Writes of steps that ran stay applied even when a later step fails.
	local kept, writes = {}, {}
	for _, effect in self.effects do
		table.insert(if effect.type == "write" then writes else kept, effect)
	end
	self.effects = kept
	for _, write in writes do
		local target = self:surface(write.surface_id)
		if target == nil then
			return nil, not_found(write.surface_id)
		end
		local written, err = E.try(target.data.set, target.data, write.path, write.value)
		if not written then
			return nil, E.with_surface(err, write.surface_id)
		end
		touch(target)
	end
	if not ok then
		local err = outcome
		local code = if err.code == E.code.INVALID_ACTION or err.function_call_id ~= nil
			then err.code
			else E.code.EXECUTION_ERROR
		return nil, self:report(E.with_code(E.with_surface(err, surface_id), code))
	end
	if outcome ~= nil then
		table.insert(self.outbox, Msg.action(outcome))
	end
	return outcome, nil
end

-- Two-way binding: writes a user's input at `path` (relative to `scope`),
-- creating the path when missing. Returns an error or nil.
function Processor:write(surface_id: string, path: string, scope, value: any): any?
	local absolute = DM.resolve(scope.path, path)
	local surface = self:surface(surface_id)
	if surface == nil then
		return not_found(surface_id)
	end
	local ok, err = E.try(surface.data.set, surface.data, absolute, value)
	if not ok then
		return err
	end
	touch(surface)
	return nil
end

-- Aliases the Basic Catalog under another id (fixtures that name it `"basic"`).
function M.basic_as(id: string)
	if id == C.BASIC_CATALOG_ID then
		return C.basic()
	end
	return C.basic():with_id(id)
end

M.Processor = Processor

return table.freeze(M)
