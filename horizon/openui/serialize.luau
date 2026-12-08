--!nonstrict
-- An element tree back to OpenUI Lang (lang-core `parser/serialize.ts`,
-- horizon-gpui lang/serialize.rs).

local V = require("./value")

local S = {}

-- hz-literal: binding powers, as the expression parser's.
local PRECEDENCE = {
	["||"] = 2,
	["&&"] = 3,
	["=="] = 4,
	["!="] = 4,
	[">"] = 5,
	["<"] = 5,
	[">="] = 5,
	["<="] = 5,
	["+"] = 6,
	["-"] = 6,
	["*"] = 7,
	["/"] = 7,
	["%"] = 7,
}

local function is_identifier(key: string): boolean
	return string.match(key, "^[%a_$][%w_$]*$") ~= nil
end

local serialize_ast

local function operand(node: any, min: number, cat: any): string
	local inner = serialize_ast(node, cat)
	local t = node.t
	-- hz-literal: the ternary's, a unary's and an atom's binding powers
	local prec = if t == "Ternary" then 1 elseif t == "BinOp" then PRECEDENCE[node.op] or 0 elseif t == "Unary" then 8 else 10
	return if prec < min then `({inner})` else inner
end

-- An expression as source; registry calls (built-ins, library functions and
-- actions, but `Action`) get their `@`.
function serialize_ast(node: any, cat: any): string
	local t = node.t
	if t == "Str" then
		return V.json_string(node.v)
	elseif t == "Num" then
		return V.js_number_string(node.v)
	elseif t == "Bool" then
		return if node.v then "true" else "false"
	elseif t == "Null" then
		return "null"
	elseif t == "Ph" or t == "StateRef" or t == "Ref" or t == "RuntimeRef" then
		return node.n
	elseif t == "Arr" then
		local parts = table.create(#node.els)
		for i, e in node.els do
			parts[i] = serialize_ast(e, cat)
		end
		return "[" .. table.concat(parts, ", ") .. "]"
	elseif t == "Obj" then
		local parts = table.create(#node.entries)
		for i, pair in node.entries do
			local key = if is_identifier(pair[1]) then pair[1] else V.json_string(pair[1])
			parts[i] = `{key}: {serialize_ast(pair[2], cat)}`
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	elseif t == "BinOp" then
		local p = PRECEDENCE[node.op] or 0
		return `{operand(node.left, p, cat)} {node.op} {operand(node.right, p + 1, cat)}`
	elseif t == "Unary" then
		-- hz-literal: the unary binding power
		return node.op .. operand(node.operand, 8, cat)
	elseif t == "Ternary" then
		return `{operand(node.cond, 2, cat)} ? {operand(node["then"], 2, cat)} : {operand(node["else"], 2, cat)}`
	elseif t == "Member" then
		-- hz-literal: the member binding power
		return `{operand(node.obj, 9, cat)}.{node.field}`
	elseif t == "Index" then
		-- hz-literal: the member binding power
		return `{operand(node.obj, 9, cat)}[{serialize_ast(node.index, cat)}]`
	elseif t == "Assign" then
		return `{node.target} = {serialize_ast(node.value, cat)}`
	elseif t == "Comp" then
		local parts = table.create(#node.args)
		for i, a in node.args do
			parts[i] = serialize_ast(a, cat)
		end
		local args = table.concat(parts, ", ")
		if cat:call(node.name) ~= nil and node.name ~= "Action" then
			return `@{node.name}({args})`
		end
		return `{node.name}({args})`
	end
	return "null"
end
S.serialize_ast = serialize_ast

local serialize_element

local function serialize_value(value: any, cat: any, out: any): string
	local t = type(value)
	if t == "string" then
		return V.json_string(value)
	elseif t == "number" then
		return V.js_number_string(value)
	elseif t == "boolean" then
		return if value then "true" else "false"
	elseif V.is_nullish(value) then
		return "null"
	end
	local k = value.k
	if k == "el" then
		local id = value.statement_id
		if id then
			if not out.registered[id] then
				local expr = serialize_element(value, cat, out)
				if not out.registered[id] then
					out.registered[id] = true
					table.insert(out.statements, { id, `{id} = {expr}` })
				end
			end
			return id
		end
		return serialize_element(value, cat, out)
	elseif k == "ast" then
		return serialize_ast(value, cat)
	elseif k == "arr" then
		local parts = table.create(#value)
		for i = 1, #value do
			parts[i] = serialize_value(value[i], cat, out)
		end
		return "[" .. table.concat(parts, ", ") .. "]"
	elseif k == "obj" then
		local parts = table.create(#value.keys)
		for i, key in value.keys do
			parts[i] = `{key}: {serialize_value(value.map[key], cat, out)}`
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return serialize_value(V.from_json(V.to_json(value)), cat, out)
end

function serialize_element(el: any, cat: any, out: any): string
	local params = cat:component(el.type_name)
	local args = {}
	if params == nil then
		for _, key in el.props.keys do
			table.insert(args, serialize_value(el.props.map[key], cat, out))
		end
		return `{el.type_name}({table.concat(args, ", ")})`
	end
	for _, p in params do
		local v = el.props.map[p.name]
		table.insert(args, serialize_value(if v == nil then V.UNDEF else v, cat, out))
	end
	-- Trailing nulls of optional params are left out.
	while #args > 0 do
		local p = params[#args]
		if args[#args] ~= "null" or p == nil or p.required then
			break
		end
		table.remove(args)
	end
	return `{el.type_name}({table.concat(args, ", ")})`
end

-- The tree as OpenUI Lang (lang-core `jsonToOpenUI`): the root statement
-- first, then each named element.
function S.to_openui(root: any, cat: any): string
	local out = { statements = {}, registered = {} }
	local expr = serialize_element(root, cat, out)
	local root_id = if root.statement_id and root.statement_id ~= "" then root.statement_id else "root"
	local lines = { `{root_id} = {expr}` }
	for _, entry in out.statements do
		if entry[1] ~= root_id then
			table.insert(lines, entry[2])
		end
	end
	return table.concat(lines, "\n")
end

return table.freeze(S)
