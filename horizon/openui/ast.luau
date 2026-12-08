--!nonstrict
-- The expression tree (lang-core `parser/ast.ts`, horizon-gpui lang/ast.rs).
-- A node is `{ k = "ast", t = <kind>, … }`:
--
--   Comp      name, args, mapped? ({ {param, node} … }), func?, component_id?
--   Str v · Num v · Bool v · Null
--   Arr els · Obj entries ({ {key, node} … })
--   Ref n · Ph n (unresolved) · StateRef n · RuntimeRef n, ref_type ("query" | "mutation")
--   BinOp op, left, right · Unary op, operand · Ternary cond, then, else
--   Member obj, field · Index obj, index · Assign target, value

local V = require("./value")

local A = {}

local NULL_NODE = table.freeze({ k = "ast", t = "Null" })
A.NULL = NULL_NODE

function A.comp(name: string, args: { any }): any
	return { k = "ast", t = "Comp", name = name, args = args }
end

function A.str(s: string): any
	return { k = "ast", t = "Str", v = s }
end

function A.num(n: number): any
	return { k = "ast", t = "Num", v = n }
end

function A.bool(b: boolean): any
	return { k = "ast", t = "Bool", v = b }
end

function A.arr(els: { any }): any
	return { k = "ast", t = "Arr", els = els }
end

function A.obj(entries: { any }): any
	return { k = "ast", t = "Obj", entries = entries }
end

function A.ref(n: string): any
	return { k = "ast", t = "Ref", n = n }
end

function A.ph(n: string): any
	return { k = "ast", t = "Ph", n = n }
end

function A.state_ref(n: string): any
	return { k = "ast", t = "StateRef", n = n }
end

function A.runtime_ref(n: string, ref_type: string): any
	return { k = "ast", t = "RuntimeRef", n = n, ref_type = ref_type }
end

local RUNTIME = {
	StateRef = true,
	RuntimeRef = true,
	BinOp = true,
	Unary = true,
	Ternary = true,
	Member = true,
	Index = true,
	Assign = true,
}

-- The runtime expression kinds the parser keeps for the evaluator (lang-core `isRuntimeExpr`).
function A.is_runtime_expr(node: any): boolean
	return RUNTIME[node.t] == true
end

-- Visits this node and every node under it, pre-order (lang-core `walkAST`).
local function walk(node: any, visit: (any) -> ())
	visit(node)
	local t = node.t
	if t == "Comp" then
		for _, a in node.args do
			walk(a, visit)
		end
		if node.mapped then
			for _, pair in node.mapped do
				walk(pair[2], visit)
			end
		end
	elseif t == "Arr" then
		for _, e in node.els do
			walk(e, visit)
		end
	elseif t == "Obj" then
		for _, pair in node.entries do
			walk(pair[2], visit)
		end
	elseif t == "BinOp" then
		walk(node.left, visit)
		walk(node.right, visit)
	elseif t == "Unary" then
		walk(node.operand, visit)
	elseif t == "Ternary" then
		walk(node.cond, visit)
		walk(node["then"], visit)
		walk(node["else"], visit)
	elseif t == "Member" then
		walk(node.obj, visit)
	elseif t == "Index" then
		walk(node.obj, visit)
		walk(node.index, visit)
	elseif t == "Assign" then
		walk(node.value, visit)
	end
end
A.walk = walk

-- A literal's value (`[1, "a"]` → `[1, "a"]`); nil for anything with a
-- reference or call (lang-core `literalValue`).
local function literal_value(node: any): any
	local t = node.t
	if t == "Str" or t == "Num" or t == "Bool" then
		return node.v
	elseif t == "Null" then
		return V.NULL
	elseif t == "Arr" then
		local items = table.create(#node.els)
		for i, e in node.els do
			local v = literal_value(e)
			if v == nil then
				return nil
			end
			items[i] = v
		end
		return V.arr(items)
	elseif t == "Obj" then
		local o = V.obj()
		for _, pair in node.entries do
			local v = literal_value(pair[2])
			if v == nil then
				return nil
			end
			V.set(o, pair[1], v)
		end
		return o
	end
	return nil
end
A.literal_value = literal_value

-- A value as a literal node (lang-core `toLiteralAST`).
local function from_literal(value: any): any
	local t = type(value)
	if t == "string" then
		return A.str(value)
	elseif t == "number" then
		return A.num(value)
	elseif t == "boolean" then
		return A.bool(value)
	elseif V.is_nullish(value) then
		return NULL_NODE
	end
	local k = value.k
	if k == "arr" then
		local els = table.create(#value)
		for i = 1, #value do
			els[i] = from_literal(value[i])
		end
		return A.arr(els)
	elseif k == "obj" then
		local entries = table.create(#value.keys)
		for i, key in value.keys do
			entries[i] = { key, from_literal(value.map[key]) }
		end
		return A.obj(entries)
	elseif k == "el" then
		-- What `{...element}` would copy.
		local entries = { { "type", A.str("element") } }
		if value.statement_id then
			table.insert(entries, { "statementId", A.str(value.statement_id) })
		end
		table.insert(entries, { "typeName", A.str(value.type_name) })
		table.insert(entries, { "props", from_literal(value.props) })
		table.insert(entries, { "partial", A.bool(value.partial) })
		return A.obj(entries)
	elseif k == "ast" then
		return value
	end
	-- A binding or a plan: its JSON form.
	return from_literal(V.from_json(V.to_json(value)))
end
A.from_literal = from_literal

return table.freeze(A)
