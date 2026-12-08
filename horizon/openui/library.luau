--!nonstrict
-- A component library from its `LibrarySpec` JSON (lang-core
-- `library.toSpec()`, `compileSchema`; horizon-gpui lang/library.rs): the
-- parser's catalog of components and calls, the two-way props, and the
-- functions a host implements.

local J = require("../a2ui/json")
local B = require("./builtins")
local VA = require("./validation")

local Lib = {}

-- ---- The catalog (lang-core `ParamMap` with its `callDefs`) ----

local Catalog = {}
Catalog.__index = Catalog

function Catalog:component(name: string): { any }?
	return self.params[name]
end

function Catalog:has_component(name: string): boolean
	return self.params[name] ~= nil
end

-- Component names in the schema's `$defs` order.
function Catalog:component_names(): { string }
	return self.names
end

function Catalog:call(name: string): any
	return self.calls[name]
end

-- zod's name for an untagged recursive type (`__schema0`).
local function is_zod_hoisted(name: string): boolean
	return string.match(name, "^__schema%d+$") ~= nil
end

-- `{$ref: "#/$defs/ActionExpression"}` → its body plus the keys beside the
-- `$ref`, so data shapes validate inline. A type that refers to itself stays
-- a `$ref` inside its own body.
local function inline_data_refs(node: any, data: { [string]: any }, inlining: { string }): any
	if J.is_object(node) then
		local r = rawget(node, "$ref")
		if type(r) == "string" then
			local body = data[r]
			if body == nil or table.find(inlining, r) then
				return node
			end
			table.insert(inlining, r)
			local inlined = inline_data_refs(body, data, inlining)
			table.remove(inlining)
			local out = J.object()
			if J.is_object(inlined) then
				for _, k in J.keys(inlined) do
					J.set(out, k, rawget(inlined, k))
				end
			end
			for _, k in J.keys(node) do
				if k ~= "$ref" then
					J.set(out, k, rawget(node, k))
				end
			end
			return out
		end
		local out = J.object()
		for _, k in J.keys(node) do
			J.set(out, k, inline_data_refs(rawget(node, k), data, inlining))
		end
		return out
	elseif J.is_array(node) then
		local items = table.create(#node)
		for i, v in node do
			items[i] = inline_data_refs(v, data, inlining)
		end
		return J.array(items)
	end
	return node
end

local function compile_params(def: any, data: { [string]: any }, has_data: boolean): { any }
	local properties = J.get(def, "properties")
	if not J.is_object(properties) then
		return {}
	end
	local required = VA.required_list(def)
	local out = {}
	for _, key in J.keys(properties) do
		local schema = rawget(properties, key)
		if has_data then
			schema = inline_data_refs(schema, data, {})
		end
		table.insert(out, {
			name = key,
			required = table.find(required, key) ~= nil,
			default = VA.schema_default(schema),
			schema = schema,
		})
	end
	return out
end

-- The catalog of a library JSON Schema (`library.toJSONSchema()`, the spec's `schema`).
function Lib.compile(schema: any): any
	local defs = J.get(schema, "$defs")
	if not J.is_object(defs) then
		defs = J.object()
	end
	local props = J.get(schema, "properties")
	local components = nil
	if J.is_object(props) then
		components = {}
		for _, k in J.keys(props) do
			components[k] = true
		end
	end
	local action_names = { ActionExpression = true, OpenUrl = true, ToAssistant = true }
	local actions = J.get(schema, "actions")
	if J.is_object(actions) then
		for _, k in J.keys(actions) do
			action_names[k] = true
		end
	end
	local data = {}
	local has_data = false
	for _, name in J.keys(defs) do
		if is_zod_hoisted(name) then
			continue
		end
		local is_data = if components then not components[name] else action_names[name] == true
		if is_data then
			data["#/$defs/" .. name] = rawget(defs, name)
			has_data = true
		end
	end
	local cat = setmetatable({ params = {}, names = {}, calls = B.calls() }, Catalog)
	for _, name in J.keys(defs) do
		local is_component = if components then components[name] == true else data["#/$defs/" .. name] == nil
		if is_component then
			table.insert(cat.names, name)
			cat.params[name] = compile_params(rawget(defs, name), data, has_data)
		end
	end
	for _, pair in { { "functions", "function" }, { "actions", "action" } } do
		local group = J.get(schema, pair[1])
		if J.is_object(group) then
			for _, name in J.keys(group) do
				local f = rawget(group, name)
				local p = J.get(f, "params")
				cat.calls[name] = {
					kind = pair[2],
					params = if p ~= nil then compile_params(p, data, has_data) else {},
					builtin = false,
					lazy = false,
				}
			end
		end
	end
	return cat
end

-- `value?: $binding<string>` → `value` (the reference runners' `/(\w+)\??: \$binding</g`).
local function binding_props(signature: string): { [string]: boolean }
	local out = {}
	local from = 1
	while true do
		local at = string.find(signature, ": $binding<", from, true)
		if at == nil then
			break
		end
		local head = string.sub(signature, 1, at - 1)
		head = string.gsub(head, "%?$", "")
		local name = string.match(head, "([%w_]+)$")
		if name then
			out[name] = true
		end
		from = at + 1
	end
	return out
end
Lib.binding_props = binding_props

-- ---- The library ----

local Library = {}
Library.__index = Library

-- A library from its spec (an `a2ui.json` value): `{root, components: {Name:
-- {signature, description}}, schema}`. Positional order is each component's
-- `properties` key order in `schema.$defs`; two-way props are those whose
-- signature prints `$binding<…>`.
function Lib.from_spec(spec: any): any
	local schema = J.get(spec, "schema")
	if schema == nil then
		schema = J.NULL
	end
	local catalog = Lib.compile(schema)
	local root = J.get(spec, "root")
	local entries = J.get(spec, "components")
	local names = {}
	local info = {}
	local defs = J.get(schema, "$defs")
	if J.is_object(entries) then
		for _, name in J.keys(entries) do
			table.insert(names, name)
			local entry = rawget(entries, name)
			local signature = J.get(entry, "signature")
			local bindable = binding_props(if type(signature) == "string" then signature else "")
			local params = catalog.params[name] or {}
			local bound, bound_set = {}, {}
			local has_rules = false
			for _, p in params do
				if bindable[p.name] then
					table.insert(bound, p.name)
					bound_set[p.name] = true
				end
				if p.name == "rules" then
					has_rules = true
				end
			end
			local actions, action_set = {}, {}
			local props = J.get(J.get(defs, name), "properties")
			if J.is_object(props) then
				for _, k in J.keys(props) do
					if J.get(rawget(props, k), "$ref") == "#/$defs/ActionExpression" then
						table.insert(actions, k)
						action_set[k] = true
					end
				end
			end
			info[name] = {
				bound = bound,
				bound_set = bound_set,
				actions = actions,
				action_set = action_set,
				rules = has_rules,
			}
		end
	end
	return setmetatable({
		spec = spec,
		schema = schema,
		catalog = catalog,
		root = if type(root) == "string" then root else nil,
		components = names,
		info = info,
		functions = {},
	}, Library)
end

-- Parses `text` as the spec JSON.
function Lib.from_spec_text(text: string): any
	return Lib.from_spec(J.decode(text))
end

-- A copy with the implementation of a function the spec declares
-- (`schema.functions`): `imp(args)` takes the args by param name (an
-- object) and returns a value, or errors (`@Name threw: …`). Undeclared
-- names are ignored, as lang-core ignores them.
function Library:with_function(name: string, imp: (any) -> any): any
	local copy = setmetatable(table.clone(self), Library)
	copy.functions = table.clone(self.functions)
	local def = J.get(J.get(self.schema, "functions"), name)
	if def ~= nil then
		local params = J.get(def, "params")
		copy.functions[name] = {
			params = if params ~= nil then params else J.NULL,
			returns = J.get(def, "returns"),
			imp = imp,
		}
	end
	return copy
end

-- `prop` of `component` is two-way (its signature prints `$binding<…>`).
function Library:is_bindable(component: string, prop: string): boolean
	local i = self.info[component]
	return i ~= nil and i.bound_set[prop] == true
end

-- A component's two-way props, action props and whether it takes `rules`.
function Library:component_info(component: string): any
	return self.info[component]
end

-- The custom actions (`schema.actions`), or nil.
function Library:actions(): any
	local a = J.get(self.schema, "actions")
	return if J.is_object(a) then a else nil
end

-- The params of a custom action, in key order.
function Library:action_params(name: string): { string }?
	local props = J.get(J.get(J.get(self:actions(), name), "params"), "properties")
	if not J.is_object(props) then
		return nil
	end
	return table.clone(J.keys(props))
end

Lib.Library = Library

local horizon_library = nil

-- HorizonUI's component library (horizon-ui `openui/library.json`, 67
-- components, root `Column`), parsed once: what the backend builds the
-- model's system prompt from.
function Lib.horizon(): any
	if horizon_library == nil then
		horizon_library = Lib.from_spec_text(require("./library_spec"))
	end
	return horizon_library
end

return table.freeze(Lib)
