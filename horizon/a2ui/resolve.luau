--!nonstrict
-- Resolution of one component instance (horizon-a2ui `resolve.rs`): its
-- dynamic properties against the data model in its scope, its checks, its
-- accessibility attributes, and the children its `ChildList`s expand to
-- (templates repeat per list item).

local J = require("@self/json")
local DM = require("@self/data_model")
local F = require("@self/functions")
local Ev = require("@self/eval")
local E = require("@self/error")

local function Ev_try(env, value, scope)
	return E.try(env.resolve, env, value, scope, "Binding")
end

local M = {}

-- Component keys that belong to the envelope, not to the component's own properties.
M.ENVELOPE_KEYS = { "id", "component", "@catalogId", "@accessibility", "@metadata", "@checks" }
local ENVELOPE = {}
for _, key in M.ENVELOPE_KEYS do
	ENVELOPE[key] = true
end

-- One resolved instance: `props` (a J object: bindings and calls evaluated,
-- actions and child references kept as written), `checks` (one
-- ValidationResult per `@checks` rule), `a11y` ({label?, description?, live?,
-- hidden}) and `errors` (evaluation failures; their properties resolved to null).
local Resolved = {}
Resolved.__index = Resolved

-- No check failed with severity `error` (warnings and infos do not block).
function Resolved:is_valid(): boolean
	for _, check in self.checks do
		local severity = check.severity
		if check.valid ~= true and not (type(severity) == "string" and severity ~= "error") then
			return false
		end
	end
	return true
end

function Resolved:failed(severity: string): { string }
	local out = {}
	for _, check in self.checks do
		if check.valid ~= true then
			local own = check.severity
			if (if type(own) == "string" then own else "error") == severity and type(check.message) == "string" then
				table.insert(out, check.message)
			end
		end
	end
	return out
end

-- Messages of the failed checks with severity `error` (what blocks the component).
function Resolved:messages(): { string }
	return self:failed("error")
end

-- Messages of failed checks with severity `warning` or `info`.
function Resolved:notices(): { string }
	local out = self:failed("warning")
	for _, message in self:failed("info") do
		table.insert(out, message)
	end
	return out
end

function Resolved:str(key: string): string?
	local value = self.props[key]
	return if type(value) == "string" then value else nil
end

-- A property as display text (`""` when absent).
function Resolved:text(key: string): string
	local value = self.props[key]
	return if value == nil then "" else F.to_text(value)
end

function Resolved:number(key: string): number?
	local value = self.props[key]
	return if value == nil then nil else F.to_number(value)
end

function Resolved:bool(key: string): boolean?
	local value = self.props[key]
	if value == nil or value == J.NULL then
		return nil
	end
	return F.to_bool(value)
end

-- `{"event": …}` or `{"functionCall": …}`.
function M.is_action(value: any): boolean
	return J.is_object(value)
		and J.len(value) == 1
		and (J.is_object(value.event) or J.is_object(value.functionCall))
end

local function coerce(value: any, kind: string?): any
	if value == J.NULL then
		return J.NULL
	end
	if kind == "String" and type(value) == "number" then
		-- Numbers become text; other values pass, as in the reference binders.
		return F.to_text(value)
	elseif kind == "Boolean" then
		return F.to_bool(value)
	elseif kind == "Number" then
		local n = F.to_number(value)
		return if n == nil then J.NULL else n
	elseif kind == "StringList" and J.is_array(value) then
		local out = table.create(#value)
		for i, item in value do
			out[i] = F.to_text(item)
		end
		return J.array(out)
	end
	return value
end

local function keeps_as_written(def, key: string, value: any): boolean
	if def == nil then
		return M.is_action(value)
	end
	if table.find(def.actions, key) then
		return true
	end
	for _, path in def.refs do
		if #path.steps == 1 and path.steps[1] == key then
			return true
		end
	end
	return false
end

local function accessibility(env, attributes: any, scope, errors: { any })
	local a11y = { hidden = false }
	if not J.is_object(attributes) then
		return a11y
	end
	local function text(key: string): string?
		local value = attributes[key]
		if value == nil then
			return nil
		end
		local ok, resolved = Ev_try(env, value, scope)
		if not ok then
			table.insert(errors, resolved)
			return nil
		end
		if resolved == J.NULL then
			return nil
		end
		return F.to_text(resolved)
	end
	a11y.label = text("label")
	a11y.description = text("description")
	local hidden = attributes.hidden
	if hidden ~= nil then
		local ok, resolved = Ev_try(env, hidden, scope)
		a11y.hidden = ok and F.to_bool(resolved)
	end
	local live = attributes.live
	a11y.live = if type(live) == "string" then live else nil
	return a11y
end

-- Resolves `component` (a component object) in `scope`. `def` drives coercion
-- and tells actions and references apart; without it every property is
-- resolved as a DynamicValue.
function M.resolve_component(env, def, component: any, scope)
	local resolved = setmetatable({ props = J.object(), checks = {}, errors = {}, a11y = { hidden = false } }, Resolved)
	for _, key in J.keys(component) do
		if not ENVELOPE[key] then
			local value = component[key]
			if keeps_as_written(def, key, value) then
				J.set(resolved.props, key, value)
			else
				local ok, result = Ev_try(env, value, scope)
				if ok then
					J.set(resolved.props, key, coerce(result, if def then def.dynamic[key] else nil))
				else
					table.insert(resolved.errors, result)
					J.set(resolved.props, key, J.NULL)
				end
			end
		end
	end
	local rules = component["@checks"]
	if rules ~= nil then
		resolved.checks = env:checks(rules, scope)
	end
	resolved.a11y = accessibility(env, component["@accessibility"], scope, resolved.errors)
	return resolved
end

local function escape_key(key: string): string
	return (string.gsub(string.gsub(key, "~", "~0"), "/", "~1"))
end

-- The instances a `ChildList` (or a single id) stands for: `{ id, scope }`
-- pairs, ids in the same scope, or the template once per item of the bound
-- list (per key of a bound object, in its order), each in the item's scope.
function M.expand_children(env, list: any, scope): { any }
	if type(list) == "string" then
		return { { id = list, scope = scope } }
	elseif J.is_array(list) then
		local out = {}
		for _, id in list do
			if type(id) == "string" then
				table.insert(out, { id = id, scope = scope })
			end
		end
		return out
	elseif J.is_object(list) then
		local id, path = list.componentId, list.path
		if type(id) ~= "string" or type(path) ~= "string" then
			return {}
		end
		local absolute = DM.resolve(scope.path, path)
		local ok, items = E.try(env.read_ref, env, absolute, scope)
		if not ok then
			return {}
		end
		local out = {}
		if J.is_array(items) then
			for index = 0, #items - 1 do
				table.insert(out, { id = id, scope = Ev.item_scope(scope, absolute, index) })
			end
		elseif J.is_object(items) then
			local base = string.gsub(absolute, "/+$", "")
			for index, key in J.keys(items) do
				local item = Ev.item_scope(scope, absolute, index - 1)
				item.path = `{base}/{escape_key(key)}`
				table.insert(out, { id = id, scope = item })
			end
		end
		return out
	end
	return {}
end

-- The id of an instance: the component id plus `_<index>` per enclosing
-- template (`row_0`, `cell_2_1`).
function M.instance_key(id: string, scope): string
	local key = id
	for _, index in scope.indices do
		key ..= `_{index}`
	end
	return key
end

-- Unescapes `@@key` → `@key` in plain objects (the stored form of literal `@`
-- keys), leaving bindings and calls.
function M.unescape(value: any): any
	if J.is_object(value) then
		local out = J.object()
		for _, key in J.keys(value) do
			local name = if string.sub(key, 1, 2) == "@@" then string.sub(key, 2) else key
			J.set(out, name, M.unescape(value[key]))
		end
		return out
	elseif J.is_array(value) then
		local out = table.create(#value)
		for i, item in value do
			out[i] = M.unescape(item)
		end
		return J.array(out)
	end
	return value
end

M.Resolved = Resolved

return table.freeze(M)
