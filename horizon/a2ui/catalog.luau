--!nonstrict
-- Catalogs (horizon-a2ui `catalog.rs`): the components and functions a
-- surface may use, loaded at run time from A2UI 1.0 `catalog.json` documents
-- (so a case's or an app's inline catalog loads as the built-in ones do). For
-- each component the loader derives its properties (merged across `$ref` and
-- `allOf`), which hold component references (`ComponentId`, `Child`,
-- `ChildList`), which are `Dynamic*` (coerced when resolved) or `Action`s,
-- whether it is checkable, and its composition constraints; for each function
-- its callers, activation policy, return type and argument schema.

local J = require("@self/json")
local E = require("@self/error")
local xid = require("@self/xid")
local documents = require("@self/catalogs")

local M = {}

M.BASIC_CATALOG_ID = "https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json"
M.HORIZON_CATALOG_ID = "https://horizonui.dev/a2ui/v1/catalog.json"
M.PROTOCOL_VERSION = "1.0"

M.is_identifier = xid.is_identifier

local COMMON = {
	ComponentId = true,
	Child = true,
	ChildList = true,
	DynamicString = true,
	DynamicNumber = true,
	DynamicBoolean = true,
	DynamicStringList = true,
	DynamicValue = true,
	AccessibilityAttributes = true,
	CheckRule = true,
	Checkable = true,
	Action = true,
	DataBinding = true,
	FunctionCall = true,
}

-- `common_types.json#/$defs/Child` → `Child`. A local `#/$defs/<Name>` with a
-- common type's name counts too (hand-written catalogs reference
-- `#/$defs/ChildList`).
local function common_type_name(reference: string): string?
	local prefix = "common_types.json#/$defs/"
	if string.sub(reference, 1, #prefix) == prefix then
		return string.sub(reference, #prefix + 1)
	end
	local localp = "#/$defs/"
	if string.sub(reference, 1, #localp) == localp then
		local name = string.sub(reference, #localp + 1)
		if COMMON[name] then
			return name
		end
	end
	return nil
end

local function string_list(value: any): { string }?
	if not J.is_array(value) then
		return nil
	end
	local out = {}
	for _, item in value do
		if type(item) == "string" then
			table.insert(out, item)
		end
	end
	return out
end

local function sorted_keys(map: { [string]: any }): { string }
	local keys = {}
	for k in map do
		table.insert(keys, k)
	end
	table.sort(keys)
	return keys
end
M.sorted_keys = sorted_keys

local Catalog = {}
Catalog.__index = Catalog

function Catalog:resolve_local(reference: string): any
	local prefix = "#/$defs/"
	if string.sub(reference, 1, #prefix) ~= prefix then
		return nil
	end
	return J.get(self.defs, string.sub(reference, #prefix + 1))
end

function Catalog:common_type(schema: any): string?
	if not J.is_object(schema) then
		return nil
	end
	local reference = schema["$ref"]
	if type(reference) == "string" then
		local name = common_type_name(reference)
		if name then
			return name
		end
		local target = self:resolve_local(reference)
		return if target ~= nil then self:common_type(target) else nil
	end
	local all = schema.allOf
	if not J.is_array(all) then
		return nil
	end
	for _, branch in all do
		local found = self:common_type(branch)
		if found then
			return found
		end
	end
	return nil
end

function Catalog:merge_object(schema: any, def, depth: number)
	if depth > 8 or not J.is_object(schema) then
		return
	end
	local reference = schema["$ref"]
	if type(reference) == "string" then
		if common_type_name(reference) == "Checkable" then
			def.checkable = true
		end
		local target = self:resolve_local(reference)
		if target ~= nil then
			self:merge_object(target, def, depth + 1)
		end
	end
	local properties = schema.properties
	if J.is_object(properties) then
		for _, key in J.keys(properties) do
			if key == "@checks" then
				def.checkable = true
			end
			def.properties[key] = properties[key]
		end
	end
	for _, required in string_list(schema.required) or {} do
		if not table.find(def.required, required) then
			table.insert(def.required, required)
		end
	end
	if J.is_array(schema.allOf) then
		for _, branch in schema.allOf do
			self:merge_object(branch, def, depth + 1)
		end
	end
end

local function same_steps(a, b): boolean
	if a.kind ~= b.kind or #a.steps ~= #b.steps then
		return false
	end
	for i, step in a.steps do
		if step ~= b.steps[i] then
			return false
		end
	end
	return true
end

local function with_step(steps: { any }, step: any): { any }
	local out = table.clone(steps)
	table.insert(out, step)
	return out
end

-- A step is a key (string) or `EACH` (every item of an array).
local EACH = table.freeze({})
M.EACH = EACH

function Catalog:collect_refs(schema: any, steps: { any }, out: { any }, depth: number)
	if depth > 8 or not J.is_object(schema) then
		return
	end
	local reference = schema["$ref"]
	if type(reference) == "string" then
		local name = common_type_name(reference)
		if name == "ComponentId" or name == "Child" then
			table.insert(out, { steps = steps, kind = "single" })
			return
		elseif name == "ChildList" then
			table.insert(out, { steps = steps, kind = "list" })
			return
		end
		local target = self:resolve_local(reference)
		if target ~= nil then
			self:collect_refs(target, table.clone(steps), out, depth + 1)
		end
	end
	if schema.items ~= nil then
		self:collect_refs(schema.items, with_step(steps, EACH), out, depth + 1)
	end
	local properties = schema.properties
	if J.is_object(properties) then
		for _, key in J.keys(properties) do
			self:collect_refs(properties[key], with_step(steps, key), out, depth + 1)
		end
	end
	for _, combiner in { "allOf", "anyOf", "oneOf" } do
		local branches = schema[combiner]
		if J.is_array(branches) then
			for _, branch in branches do
				self:collect_refs(branch, table.clone(steps), out, depth + 1)
			end
		end
	end
	-- Rust's `Vec::dedup`: consecutive equal paths kept once.
	local i = 2
	while i <= #out do
		if same_steps(out[i], out[i - 1]) then
			table.remove(out, i)
		else
			i += 1
		end
	end
end

function Catalog:component_def(name: string, schema: any)
	local description = J.get(schema, "description")
	local def = {
		name = name,
		description = if type(description) == "string" then description else nil,
		-- Property schemas by name; `property_names` in Rust's BTreeMap order (sorted).
		properties = {},
		property_names = {},
		required = {},
		refs = {},
		dynamic = {},
		actions = {},
		checkable = false,
		allowed_parents = string_list(J.get(schema, "allowedParents")),
		allowed_children = string_list(J.get(schema, "allowedChildren")),
	}
	self:merge_object(schema, def, 0)
	def.property_names = sorted_keys(def.properties)
	local refs = {}
	for _, key in def.property_names do
		self:collect_refs(def.properties[key], { key }, refs, 0)
	end
	def.refs = refs
	for _, key in def.property_names do
		local kind = self:common_type(def.properties[key])
		if kind == "DynamicString" then
			def.dynamic[key] = "String"
		elseif kind == "DynamicNumber" then
			def.dynamic[key] = "Number"
		elseif kind == "DynamicBoolean" then
			def.dynamic[key] = "Boolean"
		elseif kind == "DynamicStringList" then
			def.dynamic[key] = "StringList"
		elseif kind == "Action" then
			table.insert(def.actions, key)
		end
	end
	return def
end

local function function_def(name: string, schema: any)
	local callers = J.get(schema, "allowedCallers")
	local allowed
	if type(callers) ~= "string" or callers == "rendererOnly" then
		allowed = "rendererOnly"
	elseif callers == "agentOnly" or callers == "rendererOrAgent" then
		allowed = callers
	else
		E.raise(E.catalog(`Function '{name}' has unknown allowedCallers '{callers}'`))
	end
	local return_type = J.get(schema, "returnType")
	local activation = J.get(schema, "requiresUserActivation")
	local properties = J.get(schema, "properties")
	return {
		name = name,
		return_type = if type(return_type) == "string" then return_type else "any",
		allowed_callers = allowed,
		requires_user_activation = activation == true,
		args = J.get(properties, "args"),
	}
end

function M.renderer_may_call(def): boolean
	return def.allowed_callers ~= "agentOnly"
end

function M.agent_may_call(def): boolean
	return def.allowed_callers ~= "rendererOnly"
end

-- Loads an A2UI catalog document (a JSON value). `catalogId` (or `$id`) is
-- required; `protocolVersion` defaults to `0.9`, as the specification says.
function M.from_json(document: any)
	if not J.is_object(document) then
		E.raise(E.catalog("A catalog must be a JSON object"))
	end
	local id = document.catalogId
	if id == nil then
		id = document["$id"]
	end
	if type(id) ~= "string" then
		E.raise(E.catalog("A catalog needs a string catalogId"))
	end
	local version = document.protocolVersion
	local instructions = document.instructions
	local catalog = setmetatable({
		id = id,
		protocol_version = if type(version) == "string" then version else "0.9",
		instructions = if type(instructions) == "string" then instructions else nil,
		components = {},
		functions = {},
		defs = document["$defs"] or J.NULL,
		document = document,
	}, Catalog)
	local components = document.components
	if J.is_object(components) then
		for _, name in J.keys(components) do
			catalog.components[name] = catalog:component_def(name, components[name])
		end
	end
	local functions = document.functions
	if J.is_object(functions) then
		for _, name in J.keys(functions) do
			catalog.functions[name] = function_def(name, functions[name])
		end
	end
	return catalog
end

-- A catalog with only an id and version (capability stubs, tests).
function M.stub(id: string, protocol_version: string)
	return setmetatable({
		id = id,
		protocol_version = protocol_version,
		components = {},
		functions = {},
		defs = J.NULL,
		document = J.NULL,
	}, Catalog)
end

-- The same catalog under another id (fixtures that alias the basic catalog as `"basic"`).
function Catalog:with_id(id: string)
	local copy = table.clone(self)
	copy.id = id
	return setmetatable(copy, Catalog)
end

function Catalog:component(name: string)
	return self.components[name]
end

-- `catalog:fn(name)`: `function` is a Luau keyword.
function Catalog:fn(name: string)
	return self.functions[name]
end

local basic, horizon
-- The Basic Catalog (parsed once).
function M.basic()
	if basic == nil then
		basic = M.from_json(J.decode(documents.basic))
	end
	return basic
end

-- The HorizonUI catalog (parsed once).
function M.horizon()
	if horizon == nil then
		horizon = M.from_json(J.decode(documents.horizon))
	end
	return horizon
end

local function collect_ref_values(value: any, steps: { any }, at: number, kind: string, out: { any })
	if at > #steps then
		if kind == "single" and type(value) == "string" then
			table.insert(out, value)
		elseif kind == "list" and (J.is_array(value) or J.is_object(value)) then
			table.insert(out, value)
		end
		return
	end
	local step = steps[at]
	if step == EACH then
		if J.is_array(value) then
			for _, item in value do
				collect_ref_values(item, steps, at + 1, kind, out)
			end
		end
	else
		local child = J.get(value, step)
		if child ~= nil then
			collect_ref_values(child, steps, at + 1, kind, out)
		end
	end
end

-- The reference values `component` holds, as written: ids, id arrays and
-- template objects, in schema order.
function M.reference_values(def, component: any): { any }
	local out = {}
	for _, path in def.refs do
		collect_ref_values(component, path.steps, 1, path.kind, out)
	end
	return out
end

-- Every id `component` references. Template children report their `componentId`.
function M.component_refs(def, component: any): { string }
	local ids = {}
	for _, value in M.reference_values(def, component) do
		if type(value) == "string" then
			table.insert(ids, value)
		elseif J.is_array(value) then
			for _, item in value do
				if type(item) == "string" then
					table.insert(ids, item)
				end
			end
		elseif J.is_object(value) then
			local id = value.componentId
			if type(id) == "string" then
				table.insert(ids, id)
			end
		end
	end
	return ids
end

return M
