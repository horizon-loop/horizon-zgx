--!nonstrict
-- Schema checks of materialized values, and the messages of validation
-- errors (lang-core `parser/validation.ts`, horizon-gpui lang/validation.rs).
-- Schemas are `a2ui.json` values (objects keep their key order).

local J = require("../a2ui/json")
local E = require("./error")
local V = require("./value")

local VA = {}

-- What a check reports into: the errors, the statement they name, and
-- whether the input is still streaming.
function VA.checks(cat: any?, partial: boolean): any
	return { cat = cat, errors = {}, partial = partial, statement = nil }
end

local function signature_suffix(s: string?): string
	return if s then ` — signature: {s}` else ""
end

local function message(component: string, path: string, issue: any): string
	local kind = issue.kind
	if kind == "TypeMismatch" then
		return `field "{path}" expects {issue.expected} but got {issue.actual}`
	elseif kind == "MissingRequired" then
		return `missing required field "{path}"{signature_suffix(issue.signature)}`
	elseif kind == "NullRequired" then
		return `required field "{path}" cannot be null{signature_suffix(issue.signature)}`
	elseif kind == "UnknownComponent" then
		local available = if #issue.available > 0
			then ". Available components: " .. table.concat(issue.available, ", ")
			else ""
		return `Unknown component "{component}" — not found in catalog or builtins{available}`
	elseif kind == "InlineReserved" then
		return `{component}() must be declared as a top-level statement, not used inline as a value`
	elseif kind == "ExcessArgs" then
		return `{component} takes {issue.declared} arg(s), got {issue.got} ({issue.got - issue.declared} excess dropped)`
	elseif kind == "UnknownFunction" then
		return `Unknown function "@{component}": not a built-in or action step. The call evaluates to null`
	elseif kind == "QueryCycle" then
		return `Queries {table.concat(issue.cycle, ", ")} read each other's results, so none of them can run first. They do not run`
	elseif kind == "NoRoot" then
		local reason = issue.reason
		if reason == "not_component" then
			return "root does not evaluate to a component"
		elseif reason == "fallback" then
			return `No root statement. Rendering the first statement that calls the root component {component}`
		elseif component == "" then
			return "No root statement"
		end
		return `No root statement, and no statement calls the root component {component}`
	end
	return kind
end

local CODES = {
	TypeMismatch = "type-mismatch",
	MissingRequired = "missing-required",
	NullRequired = "null-required",
	UnknownComponent = "unknown-component",
	InlineReserved = "inline-reserved",
	ExcessArgs = "excess-args",
	UnknownFunction = "unknown-function",
	QueryCycle = "query-cycle",
	NoRoot = "no-root",
}

-- Appends a validation error (lang-core `pushValidationIssue`).
function VA.push(cx: any, component: string, path: string, issue: any)
	local e = E.new("parser", CODES[issue.kind], message(component, path, issue))
	e.component = component
	e.path = path
	e.statement_id = cx.statement
	e.warning = issue.kind == "NoRoot" and issue.reason == "fallback" or nil
	table.insert(cx.errors, e)
end

-- What an invalid value becomes (lang-core `resolveInvalidValue`):
-- "default", value | "omit" | "invalid".
function VA.resolve_invalid(required: boolean, default: any): (string, any)
	if default ~= nil then
		return "default", V.from_json(default)
	end
	if required then
		return "invalid", nil
	end
	return "omit", nil
end

-- A schema fragment's `default` (an `a2ui.json` value; `J.NULL` is a default of null).
function VA.schema_default(schema: any): any
	if J.is_object(schema) then
		return rawget(schema, "default")
	end
	return nil
end

local function ref_name(s: any): string?
	local r = rawget(s, "$ref")
	if type(r) ~= "string" then
		return nil
	end
	return string.match(r, "([^/]*)$")
end

local function is_composite(s: any): boolean
	return rawget(s, "$ref") ~= nil or rawget(s, "anyOf") ~= nil or rawget(s, "oneOf") ~= nil or rawget(s, "allOf") ~= nil
end

local LEAF_TYPES = { string = "string", number = "number", integer = "number", boolean = "boolean" }

-- Scalar leaf info: ("enum", values) | ("type", typeof) | nil.
local function leaf(s: any): (string?, any)
	local values = rawget(s, "enum")
	if J.is_array(values) then
		return "enum", values
	end
	local c = rawget(s, "const")
	if c ~= nil then
		return "enum", { c }
	end
	local t = LEAF_TYPES[rawget(s, "type")]
	if t then
		return "type", t
	end
	return nil, nil
end

local function encoded_list(values: any, sep: string): string
	local parts = table.create(#values)
	for i, v in values do
		parts[i] = J.encode(v)
	end
	return table.concat(parts, sep)
end

-- A param's type for signatures and hints (lang-core `getTypeFromSchema`).
function VA.schema_type(schema: any): string?
	if not J.is_object(schema) then
		return nil
	end
	local name = ref_name(schema)
	if name then
		return name
	end
	local kind, info = leaf(schema)
	if kind == "enum" then
		return encoded_list(info, "|")
	elseif kind == "type" then
		return info
	end
	local t = rawget(schema, "type")
	return if type(t) == "string" then t else nil
end

-- `Header(title*: string, variant: "a"|"b")` (lang-core `buildParamsSignature`).
function VA.params_signature(component: string, params: { any }): string
	local rendered = table.create(#params)
	for i, p in params do
		local marked = if p.required then p.name .. "*" else p.name
		local t = VA.schema_type(p.schema)
		rendered[i] = if t then `{marked}: {t}` else marked
	end
	return `{component}({table.concat(rendered, ", ")})`
end

-- A value equal to one of the literals (SameValueZero).
local function json_matches(value: any, literal: any): boolean
	local t = type(value)
	return (t == "string" or t == "number" or t == "boolean") and type(literal) == t and value == literal
end

local function shown(value: any): string
	return V.json_text(value) or "undefined"
end

local function check_leaf(value: any, s: any, component: string, path: string, cx: any): boolean
	local kind, info = leaf(s)
	if kind == nil then
		return false
	end
	local expected, actual
	if kind == "enum" then
		if cx.partial then
			return false
		end
		local t = V.type_of(value)
		if t ~= "string" and t ~= "number" and t ~= "boolean" then
			return false
		end
		for _, v in info do
			if json_matches(value, v) then
				return false
			end
		end
		expected, actual = `one of [{encoded_list(info, ", ")}]`, shown(value)
	else
		if info == V.type_of(value) then
			return false
		end
		expected, actual = info, V.js_type(value)
	end
	VA.push(cx, component, path, { kind = "TypeMismatch", expected = expected, actual = actual })
	return true
end

local function check_element_position(el: any, s: any, component: string, path: string, cx: any): boolean
	if is_composite(s) then
		return false
	end
	local t = rawget(s, "type")
	local ty = if type(t) == "string" then t else nil
	if ty ~= nil or J.is_array(rawget(s, "enum")) or rawget(s, "const") ~= nil then
		VA.push(cx, component, path, {
			kind = "TypeMismatch",
			expected = ty or "a literal value",
			actual = `component "{el.type_name}"`,
		})
		return true
	end
	return false
end

local function slot_ref_names(s: any): { any }
	local options = rawget(s, "anyOf") or rawget(s, "oneOf")
	if J.is_array(options) then
		local names = table.create(#options)
		for i, o in options do
			names[i] = if J.is_object(o) then ref_name(o) or false else false
		end
		return names
	end
	return { ref_name(s) or false }
end

local function only_component_slot(s: any, cx: any): boolean
	local names = slot_ref_names(s)
	if #names == 0 or cx.cat == nil then
		return false
	end
	for _, n in names do
		if n == false or not cx.cat:has_component(n) then
			return false
		end
	end
	return true
end

local validate

local function required_list(s: any): { string }
	local out = {}
	local r = rawget(s, "required")
	if J.is_array(r) then
		for _, k in r do
			if type(k) == "string" then
				table.insert(out, k)
			end
		end
	end
	return out
end
VA.required_list = required_list

local function check_object(value: any, s: any, component: string, path: string, cx: any): (string, any)
	local k = V.kind(value)
	if k ~= "obj" then
		if k == "arr" or k == "string" or k == "number" or k == "boolean" then
			VA.push(cx, component, path, { kind = "TypeMismatch", expected = "object", actual = V.js_type(value) })
			return "invalid", nil
		end
		-- Plans and bindings are objects too; their members are not data the schema describes.
		return "same", nil
	end
	local props = rawget(s, "properties")
	if not J.is_object(props) then
		props = nil
	end
	local required = required_list(s)
	local out = nil
	local invalid = false
	if not cx.partial then
		for _, key in required do
			local current = value.map[key]
			if current == nil or V.is_nullish(current) then
				local fallback = VA.schema_default(props and rawget(props, key))
				if fallback ~= nil then
					out = out or V.clone_obj(value)
					V.set(out, key, V.from_json(fallback))
					continue
				end
				VA.push(cx, component, `{path}/{key}`, {
					kind = if current ~= nil then "NullRequired" else "MissingRequired",
				})
				invalid = true
			end
		end
	end
	if props then
		for _, key in J.keys(props) do
			local current = value.map[key]
			if current == nil then
				continue
			end
			local sub = rawget(props, key)
			local status, next_value = validate(current, sub, component, `{path}/{key}`, cx)
			if status == "same" then
				continue
			end
			local drop = false
			if status == "invalid" then
				local how, fallback = VA.resolve_invalid(table.find(required, key) ~= nil, VA.schema_default(sub))
				if how == "default" then
					if V.same(fallback, current) then
						continue
					end
					next_value = fallback
				elseif how == "omit" then
					drop = true
				else
					invalid = true
					continue
				end
			end
			out = out or V.clone_obj(value)
			if drop then
				V.remove(out, key)
			else
				V.set(out, key, next_value)
			end
		end
	end
	if invalid then
		return "invalid", nil
	end
	if out then
		return "new", out
	end
	return "same", nil
end

local function check_array(value: any, s: any, component: string, path: string, cx: any): (string, any)
	if not V.is_arr(value) then
		VA.push(cx, component, path, { kind = "TypeMismatch", expected = "array", actual = V.js_type(value) })
		return "invalid", nil
	end
	local item_schema = rawget(s, "items")
	if not J.is_object(item_schema) then
		return "same", nil
	end
	local out = nil
	for i = 1, #value do
		local item = value[i]
		local status, v = validate(item, item_schema, component, `{path}/{i - 1}`, cx)
		if status == "same" then
			if out then
				table.insert(out, item)
			end
		else
			if out == nil then
				out = table.move(value, 1, i - 1, 1, {})
			end
			if status == "new" then
				table.insert(out, v)
			end
		end
	end
	if out then
		return "new", V.arr(out)
	end
	return "same", nil
end

-- Checks a materialized value against a JSON Schema fragment (lang-core
-- `validateSchemaValue`): objects and arrays recursively (an invalid array
-- item is pruned; an invalid member takes its default, is left out when
-- optional, or makes the object invalid), leaves by type and enum, a
-- component only by its position. Every violation is reported. Returns
-- "same" | "new", value | "invalid".
function validate(value: any, schema: any, component: string, path: string, cx: any): (string, any)
	if not J.is_object(schema) then
		return "same", nil
	end
	if V.is_nullish(value) then
		return "same", nil
	end
	local k = V.kind(value)
	if k == "ast" then
		return "same", nil
	end
	if k == "el" then
		if check_element_position(value, schema, component, path, cx) then
			return "invalid", nil
		end
		return "same", nil
	end
	if is_composite(schema) then
		if not only_component_slot(schema, cx) then
			return "same", nil
		end
		local actual
		if k == "arr" then
			actual = "array"
		elseif V.type_of(value) == "object" then
			actual = "plain object"
		else
			actual = V.type_of(value)
		end
		local names = slot_ref_names(schema)
		local parts = table.create(#names)
		for i, n in names do
			parts[i] = if n == false then "undefined" else n
		end
		VA.push(cx, component, path, { kind = "TypeMismatch", expected = table.concat(parts, " | "), actual = actual })
		return "invalid", nil
	end
	local t = rawget(schema, "type")
	if t == "object" then
		return check_object(value, schema, component, path, cx)
	elseif t == "array" then
		return check_array(value, schema, component, path, cx)
	end
	if check_leaf(value, schema, component, path, cx) then
		return "invalid", nil
	end
	return "same", nil
end
VA.validate = validate

-- The value after a check, or nil when invalid.
function VA.value_after(status: string, new_value: any, original: any): any
	if status == "same" then
		return original
	elseif status == "new" then
		return new_value
	end
	return nil
end

return table.freeze(VA)
