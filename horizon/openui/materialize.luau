--!nonstrict
-- Schema-aware materialization: references resolved, component args named
-- and checked, literals as values, runtime expressions kept for the
-- evaluator, in one pass (lang-core `parser/materialize.ts`, horizon-gpui
-- lang/materialize.rs).

local A = require("./ast")
local B = require("./builtins")
local V = require("./value")
local VA = require("./validation")

local M = {}

local NULL = V.NULL

-- One materialization pass over a program's statements: `syms` (statement
-- name → expression), the catalog, the checks, the unresolved names, and the
-- statements not reached yet (in statement order; what remains are orphans).
function M.ctx(syms: { [string]: any }, cat: any, partial: boolean): any
	return {
		syms = syms,
		cat = cat,
		checks = VA.checks(cat, partial),
		unres = {},
		visited = {},
		unreached = nil,
		unreached_set = nil,
		memo_value = {},
		memo_expr = {},
	}
end

-- Runs `f` with errors naming statement `id`.
function M.with_statement(cx: any, id: string, f: () -> any): any
	local prev = cx.checks.statement
	cx.checks.statement = id
	local out = f()
	cx.checks.statement = prev
	return out
end

-- The statements the pass has not reached, in statement order.
function M.unreached(cx: any): { string }
	local out = {}
	for _, id in cx.unreached or {} do
		if cx.unreached_set[id] then
			table.insert(out, id)
		end
	end
	return out
end

local function runtime_call(cx: any, name: string): boolean
	return cx.cat:call(name) ~= nil or B.is_reserved_call(name)
end

-- A component call: not an `@` function, built-in, `Query` or `Mutation`.
local function is_component_call(node: any): boolean
	return node.t == "Comp" and not node.func and not B.is_builtin(node.name) and not B.is_reserved_call(node.name)
end
M.is_component_call = is_component_call

-- A value that needs runtime evaluation somewhere inside (lang-core `containsDynamicValue`).
local function contains_dynamic(v: any): boolean
	if type(v) ~= "table" then
		return false
	end
	local k = v.k
	if k == "ast" or k == "assign" or k == "plan" then
		return true
	elseif k == "arr" then
		for i = 1, #v do
			if contains_dynamic(v[i]) then
				return true
			end
		end
		return false
	elseif k == "el" then
		if v.dynamic ~= nil then
			return v.dynamic
		end
		for _, key in v.props.keys do
			if contains_dynamic(v.props.map[key]) then
				return true
			end
		end
		return false
	elseif k == "obj" then
		-- A `{steps: [...]}` literal is evaluated too, so data cannot pose as custom action steps.
		if V.is_arr(v.map.steps) then
			return true
		end
		for _, key in v.keys do
			if contains_dynamic(v.map[key]) then
				return true
			end
		end
	end
	return false
end
M.contains_dynamic = contains_dynamic

local function copy_element(el: any): any
	return table.clone(el)
end
M.copy_element = copy_element

-- The element tagged with the statement it came from; one already tagged
-- with another statement (a shared node reached through an alias, `b = a`) is copied.
function M.with_statement_id(el: any, id: string): any
	if el.statement_id == nil or el.statement_id == id then
		el.statement_id = id
		return el
	end
	local copy = copy_element(el)
	copy.statement_id = id
	return copy
end

local function comp_like(node: any, args: { any }, mapped: any): any
	return {
		k = "ast",
		t = "Comp",
		name = node.name,
		args = args,
		mapped = mapped,
		func = node.func,
		component_id = node.component_id,
	}
end

local materialize_value, materialize_expr_in

-- A reference: its statement's value (mode "value") or expression ("expr").
local function resolve_ref(name: string, cx: any, mode: string): any
	local target = cx.syms[name]
	if target == nil or cx.visited[name] then
		table.insert(cx.unres, name)
		return if mode == "expr" then A.ph(name) else NULL
	end
	if cx.unreached_set then
		cx.unreached_set[name] = nil
	end
	if target.t == "Comp" and B.is_reserved_call(target.name) then
		return A.runtime_ref(name, if target.name == "Mutation" then "mutation" else "query")
	end
	local memo = if mode == "value" then cx.memo_value else cx.memo_expr
	local hit = memo[name]
	if hit ~= nil then
		return hit
	end
	cx.visited[name] = true
	local out = M.with_statement(cx, name, function()
		local before = #cx.unres
		local v
		if mode == "value" then
			v = materialize_value(target, cx)
			if V.is_el(v) then
				v = M.with_statement_id(v, name)
			end
		else
			v = materialize_expr_in(target, cx, nil)
		end
		if #cx.unres == before then
			memo[name] = v
		end
		return v
	end)
	cx.visited[name] = nil
	return out
end

-- `[Num 1, Ref x]` with params `[a, b]` → `{{a, Num 1}, {b, Ref x}}`; extra args dropped.
local function name_args(args: { any }, params: { any }): { any }
	local out = {}
	for i, p in params do
		local a = args[i]
		if a == nil then
			break
		end
		table.insert(out, { p.name, a })
	end
	return out
end
M.name_args = name_args

local function find_pair(mapped: { any }, name: string): number?
	for i, pair in mapped do
		if pair[1] == name then
			return i
		end
	end
	return nil
end

-- A library call's args named and checked: a literal that fails its schema
-- is a `type-mismatch`, and the call becomes null (a function) or a no-op
-- (an action) when it cannot run (lang-core `mapCallArgs`). Nil when invalid.
local function map_call_args(name: string, args: { any }, def: any, cx: any): { any }?
	local params = def.params
	local checks = cx.checks
	if #args > #params then
		VA.push(checks, name, "", { kind = "ExcessArgs", declared = #params, got = #args })
	end
	local mapped = name_args(args, params)
	local invalid = false
	local before = #checks.errors
	for _, p in params do
		local at = find_pair(mapped, p.name)
		local arg = at and mapped[at][2]
		local lit
		if arg ~= nil then
			lit = A.literal_value(arg)
			if lit == nil then
				continue
			end
		else
			lit = V.UNDEF
		end
		if V.is_nullish(lit) then
			if not p.required or p.default ~= nil then
				continue
			end
			local signature = VA.params_signature(name, params)
			VA.push(checks, name, "/" .. p.name, {
				kind = if arg ~= nil then "NullRequired" else "MissingRequired",
				signature = signature,
			})
			invalid = true
			continue
		end
		local status, new_value = VA.validate(lit, p.schema, name, "/" .. p.name, checks)
		if status == "same" then
			continue
		end
		local next_value = nil
		if status == "new" then
			next_value = new_value
		else
			local how, fallback = VA.resolve_invalid(p.required, p.default)
			if how == "default" then
				next_value = fallback
			elseif how == "invalid" then
				invalid = true
				continue
			end
		end
		at = find_pair(mapped, p.name)
		if next_value ~= nil then
			local node = A.from_literal(next_value)
			if at then
				mapped[at] = { p.name, node }
			else
				table.insert(mapped, { p.name, node })
			end
		elseif at then
			table.remove(mapped, at)
		end
	end
	-- An action never runs with a value the model did not write.
	if def.kind == "action" and #checks.errors > before then
		invalid = true
	end
	return if invalid then nil else mapped
end

-- `@Percent(3, total)` → its args by name; an invalid library call is null,
-- an invalid action an empty plan.
local function materialize_call(node: any, cx: any, arg: (any, any) -> any): any
	local args = table.create(#node.args)
	for i, a in node.args do
		args[i] = arg(a, cx)
	end
	local def = cx.cat:call(node.name)
	if def == nil or def.lazy then
		return comp_like(node, args, nil)
	end
	local mapped = if def.builtin then name_args(args, def.params) else map_call_args(node.name, args, def, cx)
	if mapped then
		return comp_like(node, args, mapped)
	end
	if def.kind == "action" then
		return A.comp("Action", { A.arr({}) })
	end
	return A.NULL
end

-- `@Each(array, item, template)`: the loop variable resolves inside the template.
local function materialize_lazy_builtin(node: any, cx: any, scoped: { [string]: boolean }?): any
	local def = cx.cat:call(node.name)
	if def == nil or def.kind ~= "function" or not def.lazy or #node.args < 3 then
		return nil
	end
	local second = node.args[2]
	local var
	if second.t == "Ref" then
		var = second.n
	elseif second.t == "Str" then
		var = second.v
	else
		return nil
	end
	if var == "" then
		return nil
	end
	local inner = if scoped then table.clone(scoped) else {}
	inner[var] = true
	local args = table.create(#node.args)
	for i, a in node.args do
		args[i] = if i == 2 then a else materialize_expr_in(a, cx, inner)
	end
	return comp_like(node, args, node.mapped)
end

function materialize_expr_in(node: any, cx: any, scoped: { [string]: boolean }?): any
	local t = node.t
	local function rec(n)
		return materialize_expr_in(n, cx, scoped)
	end
	if t == "Ref" then
		if scoped and scoped[node.n] then
			return node
		end
		return resolve_ref(node.n, cx, "expr")
	elseif t == "Comp" then
		local name = node.name
		if node.func and not runtime_call(cx, name) then
			VA.push(cx.checks, name, "", { kind = "UnknownFunction" })
			return A.NULL
		end
		local lazy = materialize_lazy_builtin(node, cx, scoped)
		if lazy then
			return lazy
		end
		if runtime_call(cx, name) then
			return materialize_call(node, cx, function(a, _)
				return materialize_expr_in(a, cx, scoped)
			end)
		end
		local args = table.create(#node.args)
		for i, a in node.args do
			args[i] = rec(a)
		end
		local params = cx.cat:component(name)
		if params then
			return comp_like(node, args, name_args(args, params))
		end
		VA.push(cx.checks, name, "", { kind = "UnknownComponent", available = cx.cat:component_names() })
		return comp_like(node, args, node.mapped)
	elseif t == "Arr" then
		local els = table.create(#node.els)
		for i, e in node.els do
			els[i] = rec(e)
		end
		return A.arr(els)
	elseif t == "Obj" then
		local entries = table.create(#node.entries)
		for i, pair in node.entries do
			entries[i] = { pair[1], rec(pair[2]) }
		end
		return A.obj(entries)
	elseif t == "BinOp" then
		return { k = "ast", t = "BinOp", op = node.op, left = rec(node.left), right = rec(node.right) }
	elseif t == "Unary" then
		return { k = "ast", t = "Unary", op = node.op, operand = rec(node.operand) }
	elseif t == "Ternary" then
		return { k = "ast", t = "Ternary", cond = rec(node.cond), ["then"] = rec(node["then"]), ["else"] = rec(node["else"]) }
	elseif t == "Member" then
		return { k = "ast", t = "Member", obj = rec(node.obj), field = node.field }
	elseif t == "Index" then
		return { k = "ast", t = "Index", obj = rec(node.obj), index = rec(node.index) }
	elseif t == "Assign" then
		return { k = "ast", t = "Assign", target = node.target, value = rec(node.value) }
	end
	return node
end

-- An expression normalized for the evaluator: references resolved, components' args named.
function M.materialize_expr(node: any, cx: any): any
	return materialize_expr_in(node, cx, nil)
end

local function materialize_component(node: any, params: { any }, cx: any): any
	local name = node.name
	local args = node.args
	local checks = cx.checks
	local props = V.obj()
	-- A required prop holding invalid data with no default drops the component.
	local drop = false
	for i, param in params do
		local arg = args[i]
		if arg == nil then
			break
		end
		local value = materialize_value(arg, cx)
		V.set(props, param.name, value)
		if param.schema == nil then
			continue
		end
		local status, new_value = VA.validate(value, param.schema, name, "/" .. param.name, checks)
		if status == "new" then
			V.set(props, param.name, new_value)
		elseif status == "invalid" then
			local how, fallback = VA.resolve_invalid(param.required, param.default)
			if how == "default" then
				V.set(props, param.name, fallback)
			elseif how == "omit" then
				V.remove(props, param.name)
			else
				drop = true
			end
		end
	end
	if #args > #params then
		VA.push(checks, name, "", { kind = "ExcessArgs", declared = #params, got = #args })
	end
	local still_invalid = {}
	for _, p in params do
		if p.required then
			local v = props.map[p.name]
			if v == nil or v == NULL then
				if p.default ~= nil then
					V.set(props, p.name, V.from_json(p.default))
				else
					table.insert(still_invalid, p)
				end
			end
		end
	end
	if #still_invalid > 0 then
		for _, p in still_invalid do
			VA.push(checks, name, "/" .. p.name, {
				kind = if props.map[p.name] ~= nil then "NullRequired" else "MissingRequired",
				signature = VA.params_signature(name, params),
			})
		end
		return NULL
	end
	if drop then
		return NULL
	end
	local dynamic = false
	for _, key in props.keys do
		if contains_dynamic(props.map[key]) then
			dynamic = true
			break
		end
	end
	return {
		k = "el",
		type_name = name,
		props = props,
		statement_id = nil,
		component_id = node.component_id,
		partial = checks.partial,
		dynamic = dynamic,
	}
end

-- A statement's expression as a value: an element for a component, plain
-- data for literals, an expression for runtime expressions and calls, null
-- for what cannot render (lang-core `materializeValue`).
function materialize_value(node: any, cx: any): any
	local t = node.t
	if t == "Ref" then
		return resolve_ref(node.n, cx, "value")
	elseif t == "Str" or t == "Num" or t == "Bool" then
		return node.v
	elseif t == "Null" or t == "Ph" then
		return NULL
	elseif t == "Arr" then
		local items = {}
		for _, e in node.els do
			if e.t == "Ph" then
				continue
			end
			local v = materialize_value(e, cx)
			-- An element that could not render, an unresolved reference: dropped from the list.
			if v == NULL and (e.t == "Comp" or e.t == "Ref") then
				continue
			end
			table.insert(items, v)
		end
		return V.arr(items)
	elseif t == "Obj" then
		local o = V.obj()
		for _, pair in node.entries do
			V.set(o, pair[1], materialize_value(pair[2], cx))
		end
		return o
	elseif t == "Comp" then
		local name = node.name
		if node.func and not runtime_call(cx, name) then
			VA.push(cx.checks, name, "", { kind = "UnknownFunction" })
			return NULL
		end
		if B.is_reserved_call(name) then
			VA.push(cx.checks, name, "", { kind = "InlineReserved" })
			return NULL
		end
		if runtime_call(cx, name) then
			local lazy = materialize_lazy_builtin(node, cx, nil)
			if lazy then
				return lazy
			end
			return materialize_call(node, cx, function(a, c)
				return M.materialize_expr(a, c)
			end)
		end
		local params = cx.cat:component(name)
		if params == nil then
			VA.push(cx.checks, name, "", { kind = "UnknownComponent", available = cx.cat:component_names() })
			return NULL
		end
		return materialize_component(node, params, cx)
	elseif A.is_runtime_expr(node) then
		return M.materialize_expr(node, cx)
	end
	return node
end
M.materialize_value = materialize_value

return table.freeze(M)
