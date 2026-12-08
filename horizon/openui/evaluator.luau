--!nonstrict
-- The evaluator: runtime expressions to values, and element props with
-- two-way bindings kept (lang-core `runtime/evaluator.ts`,
-- `evaluate-prop.ts`, `evaluate-tree.ts`; horizon-gpui lang/evaluator.rs).
--
-- A context is `{ get_state(name), resolve_ref(name), extra_scope?,
-- functions?, actions?, report_error? }`: a `$variable` from the store, a
-- query's or mutation's value (and a loop variable inside `@Each`), `$value`
-- while a binding writes the user's input, the library's functions with
-- their implementations, its custom actions (`schema.actions`, an
-- `a2ui.json` object), and where a failed library call reports.

local A = require("./ast")
local B = require("./builtins")
local E = require("./error")
local J = require("../a2ui/json")
local V = require("./value")
local VA = require("./validation")

local Ev = {}

local UNDEF, NULL = V.UNDEF, V.NULL

local function no_value(_: string): any
	return NULL
end

-- A context that reads nothing: every state and reference is null.
function Ev.empty(): any
	return { get_state = no_value, resolve_ref = no_value }
end

-- `cx` with `changes` over it.
local function with(cx: any, changes: any): any
	local out = table.clone(cx)
	for k, v in changes do
		out[k] = v
	end
	return out
end
Ev.with = with

local evaluate, evaluate_element_inline

local function non_null(v: any): any
	return if V.is_nullish(v) then NULL else v
end

local function binop(op: string, left: any, right: any, cx: any): any
	if op == "&&" then
		local l = evaluate(left, cx, nil)
		return if V.truthy(l) then evaluate(right, cx, nil) else l
	end
	if op == "||" then
		local l = evaluate(left, cx, nil)
		return if V.truthy(l) then l else evaluate(right, cx, nil)
	end
	local l = evaluate(left, cx, nil)
	local r = evaluate(right, cx, nil)
	if op == "+" then
		if type(l) == "string" or type(r) == "string" then
			return V.text(l) .. V.text(r)
		end
		return V.to_number(l) + V.to_number(r)
	elseif op == "-" then
		return V.to_number(l) - V.to_number(r)
	elseif op == "*" then
		return V.to_number(l) * V.to_number(r)
	elseif op == "/" then
		-- Division by zero is 0, not Infinity or NaN.
		local d = V.to_number(r)
		return if d == 0 then 0 else V.to_number(l) / d
	elseif op == "%" then
		local d = V.to_number(r)
		if d == 0 then
			return 0
		end
		-- JavaScript's remainder: the sign of the dividend.
		return math.fmod(V.to_number(l), d)
	elseif op == "==" then
		return V.loose_eq(l, r)
	elseif op == "!=" then
		return not V.loose_eq(l, r)
	elseif op == ">" then
		return V.to_number(l) > V.to_number(r)
	elseif op == "<" then
		return V.to_number(l) < V.to_number(r)
	elseif op == ">=" then
		return V.to_number(l) >= V.to_number(r)
	elseif op == "<=" then
		return V.to_number(l) <= V.to_number(r)
	end
	return NULL
end

-- `@Percent(done, 10)` → `{part: 3, total: 10}`: the args by name (from the
-- parser, else by `params`), evaluated.
local function evaluate_args(node: any, cx: any, params: { string }): any
	local out = V.obj()
	if node.mapped then
		for _, pair in node.mapped do
			V.set(out, pair[1], evaluate(pair[2], cx, nil))
		end
	else
		for i, p in params do
			local a = node.args[i]
			if a == nil then
				break
			end
			V.set(out, p, evaluate(a, cx, nil))
		end
	end
	return out
end

local function param_names(schema: any): { string }
	local props = J.get(schema, "properties")
	return if J.is_object(props) then J.keys(props) else {}
end

-- A library call's args; an explicit null for an optional param is left
-- out, so its default applies.
local function call_args(node: any, cx: any, params: any): any
	local args = evaluate_args(node, cx, param_names(params))
	local req = VA.required_list(params)
	local drop = {}
	for _, k in args.keys do
		if args.map[k] == NULL and table.find(req, k) == nil then
			table.insert(drop, k)
		end
	end
	for _, k in drop do
		V.remove(args, k)
	end
	return args
end

-- A value checked against its schema; each error is reported as `@name: ...`.
-- Strict: any error is invalid. Nil when invalid.
local function check_value(value: any, schema: any, name: string, path: string, cx: any, strict: boolean): any
	local checks = VA.checks(nil, false)
	local status, new_value = VA.validate(value, schema, name, path, checks)
	if cx.report_error then
		for _, e in checks.errors do
			cx.report_error(`@{name}: {e.message}`)
		end
	end
	if strict and #checks.errors > 0 then
		return nil
	end
	return VA.value_after(status, new_value, value)
end

-- A required arg is null with no default: the call is skipped.
local function misses_required(args: any, params: any): boolean
	local props = J.get(params, "properties")
	for _, key in VA.required_list(params) do
		local v = args.map[key]
		if (v == nil or V.is_nullish(v)) and VA.schema_default(J.get(props, key)) == nil then
			return true
		end
	end
	return false
end

local function call_function(name: string, def: any, node: any, cx: any): any
	local raw = call_args(node, cx, def.params)
	if misses_required(raw, def.params) then
		return NULL
	end
	local args = check_value(raw, def.params, name, "", cx, false)
	if args == nil then
		return NULL
	end
	if not V.is_obj(args) then
		args = V.obj()
	end
	local ok, result = pcall(def.imp, args)
	if not ok then
		if cx.report_error then
			cx.report_error(`@{name} threw: {tostring(result)}`)
		end
		return NULL
	end
	if result == nil then
		result = UNDEF
	end
	if def.returns == nil then
		return result
	end
	local v = check_value(result, def.returns, name, "/returns", cx, false)
	if v == nil or v == UNDEF then
		return NULL
	end
	return v
end

-- A two-way prop bound to `$name`: writes evaluate `$name = $value`.
local function binding(target: string): any
	return V.assign(target, A.state_ref("$value"))
end

-- A binding's current value where a prop is not two-way (lang-core `stripReactiveAssign`).
function Ev.strip_assign(value: any, cx: any): any
	if V.is_assign(value) then
		return non_null(cx.get_state(value.target))
	end
	return value
end

-- A data step posing as a custom action (`{type: "custom_action"}`): only a real call makes one.
local function forged(step: any): boolean
	return V.get(step, "type") == "custom_action"
end

local function forged_step(s: any): boolean
	return s.s == "data" and forged(s.value)
end

local function own_plan(plan: any): any
	local any_forged = false
	for _, s in plan.steps do
		if forged_step(s) then
			any_forged = true
			break
		end
	end
	if not any_forged then
		return plan
	end
	local steps = {}
	for _, s in plan.steps do
		if not forged_step(s) then
			table.insert(steps, s)
		end
	end
	return V.plan(steps)
end

-- Plans and stray step objects flattened into one plan; other values are dropped.
local function flatten_plans(values: any): any
	local steps = {}
	for i = 1, #values do
		local v = values[i]
		local k = V.kind(v)
		if k == "plan" then
			for _, s in v.steps do
				table.insert(steps, s)
			end
		elseif k == "obj" and V.is_arr(v.map.steps) then
			local items = v.map.steps
			for j = 1, #items do
				table.insert(steps, { s = "data", value = items[j] })
			end
		elseif k == "obj" and v.map.type ~= nil then
			table.insert(steps, { s = "data", value = v })
		elseif k == "el" then
			table.insert(steps, { s = "data", value = v })
		end
	end
	return own_plan(V.plan(steps))
end

-- lang-core `ownSteps` on an evaluated prop: a plan read from data loses the
-- custom steps no call made. A data object with a `steps` list keeps its other fields.
function Ev.own_steps(value: any): any
	local k = V.kind(value)
	if k == "plan" then
		return own_plan(value)
	elseif k == "obj" then
		local steps = value.map.steps
		if V.is_arr(steps) then
			local any_forged = false
			for i = 1, #steps do
				if forged(steps[i]) then
					any_forged = true
					break
				end
			end
			if any_forged then
				local kept = {}
				for i = 1, #steps do
					if not forged(steps[i]) then
						table.insert(kept, steps[i])
					end
				end
				local copy = V.clone_obj(value)
				V.set(copy, "steps", V.arr(kept))
				return copy
			end
		end
	end
	return value
end

local MESSAGE_CONTEXT = { "message", "context" }
local URL = { "url" }

-- A step call is a one-step plan, an invalid step an empty plan; `Action([...])` flattens.
local function evaluate_action_call(name: string, node: any, cx: any): any
	local args = node.args
	if name == "Action" then
		local list = if args[1] then evaluate(args[1], cx, nil) else V.arr()
		return flatten_plans(if V.is_arr(list) then list else V.arr())
	end
	local step = nil
	if name == "ToAssistant" then
		local a = evaluate_args(node, cx, MESSAGE_CONTEXT)
		local context = a.map.context
		step = {
			s = "to_assistant",
			message = V.text(a.map.message),
			context = if context ~= nil and not V.is_nullish(context) then context else nil,
		}
	elseif name == "OpenUrl" then
		local a = evaluate_args(node, cx, URL)
		step = { s = "open_url", url = V.text(a.map.url) }
	elseif name == "Run" then
		local first = args[1]
		if first and first.t == "RuntimeRef" then
			step = { s = "run", statement_id = first.n, ref_type = first.ref_type }
		end
	elseif name == "Set" then
		local first, value = args[1], args[2]
		if first and first.t == "StateRef" and value then
			step = { s = "set", target = first.n, value = value }
		end
	elseif name == "Reset" then
		local targets = {}
		for _, a in args do
			if a.t == "StateRef" then
				table.insert(targets, a.n)
			end
		end
		if #targets > 0 then
			step = { s = "reset", targets = targets }
		end
	end
	return V.plan(if step then { step } else {})
end

-- Every `Ref(var)` in `node` as the literal `value`, so deferred steps keep the loop item.
local function substitute(node: any, var: string, value: any): any
	local function sub(n)
		return substitute(n, var, value)
	end
	local t = node.t
	if t == "Ref" then
		if node.n == var then
			return A.from_literal(value)
		end
		return node
	elseif t == "Member" then
		local obj = sub(node.obj)
		if obj.t == "Obj" then
			for _, pair in obj.entries do
				if pair[1] == node.field then
					return pair[2]
				end
			end
		end
		return { k = "ast", t = "Member", obj = obj, field = node.field }
	elseif t == "Index" then
		return { k = "ast", t = "Index", obj = sub(node.obj), index = sub(node.index) }
	elseif t == "BinOp" then
		return { k = "ast", t = "BinOp", op = node.op, left = sub(node.left), right = sub(node.right) }
	elseif t == "Unary" then
		return { k = "ast", t = "Unary", op = node.op, operand = sub(node.operand) }
	elseif t == "Ternary" then
		return { k = "ast", t = "Ternary", cond = sub(node.cond), ["then"] = sub(node["then"]), ["else"] = sub(node["else"]) }
	elseif t == "Arr" then
		local els = table.create(#node.els)
		for i, e in node.els do
			els[i] = sub(e)
		end
		return A.arr(els)
	elseif t == "Obj" then
		local entries = table.create(#node.entries)
		for i, pair in node.entries do
			entries[i] = { pair[1], sub(pair[2]) }
		end
		return A.obj(entries)
	elseif t == "Comp" then
		local args = table.create(#node.args)
		for i, a in node.args do
			args[i] = sub(a)
		end
		local mapped = nil
		if node.mapped then
			mapped = table.create(#node.mapped)
			for i, pair in node.mapped do
				mapped[i] = { pair[1], sub(pair[2]) }
			end
		end
		return {
			k = "ast",
			t = "Comp",
			name = node.name,
			args = args,
			mapped = mapped,
			func = node.func,
			component_id = node.component_id,
		}
	elseif t == "Assign" then
		return { k = "ast", t = "Assign", target = node.target, value = sub(node.value) }
	end
	return node
end

-- `@Each(array, item, template)`: the template once per item.
local function evaluate_each(args: { any }, cx: any, lib: any): any
	if #args < 3 then
		return V.arr()
	end
	local arr = evaluate(args[1], cx, nil)
	if not V.is_arr(arr) then
		return V.arr()
	end
	local second = args[2]
	local var
	if second.t == "Ref" then
		var = second.n
	elseif second.t == "Str" then
		var = second.v
	else
		return V.arr()
	end
	if var == "" then
		return V.arr()
	end
	local out = table.create(#arr)
	for i = 1, #arr do
		local item = arr[i]
		local template = substitute(args[3], var, item)
		local parent = cx.resolve_ref
		local child = with(cx, {
			resolve_ref = function(name: string)
				if name == var then
					return item
				end
				return parent(name)
			end,
		})
		local result = evaluate(template, child, lib)
		if V.is_el(result) and lib then
			result = evaluate_element_inline(result, child, lib)
		end
		out[i] = result
	end
	return V.arr(out)
end

local function evaluate_call(node: any, cx: any, lib: any): any
	local name = node.name
	if B.is_builtin_function(name) then
		if name == "Each" then
			return evaluate_each(node.args, cx, lib)
		end
		return B.call(name, evaluate_args(node, cx, B.param_names(name)))
	end
	if B.is_builtin_step(name) then
		return evaluate_action_call(name, node, cx)
	end
	local fdef = cx.functions and cx.functions[name]
	if fdef then
		return call_function(name, fdef, node, cx)
	end
	local adef = cx.actions and rawget(cx.actions, name)
	if adef ~= nil then
		-- Any invalid arg gives an empty plan, a no-op: an action never runs
		-- with a default the model did not pick.
		local params = J.get(adef, "params")
		if params == nil then
			params = J.NULL
		end
		local args = call_args(node, cx, params)
		if misses_required(args, params) then
			return V.plan()
		end
		local checked = check_value(args, params, name, "", cx, true)
		if checked == nil then
			return V.plan()
		end
		return V.plan({ { s = "custom", name = name, params = if V.is_obj(checked) then checked else V.obj() } })
	end
	local mapped = node.mapped
	if mapped == nil then
		return NULL
	end
	local props = V.obj()
	for _, pair in mapped do
		local key, val = pair[1], pair[2]
		local v
		if val.t == "StateRef" then
			if lib and lib:is_bindable(name, key) then
				v = binding(val.n)
			elseif lib then
				v = cx.get_state(val.n)
			else
				v = val
			end
		else
			v = evaluate(val, cx, lib)
		end
		V.set(props, key, v)
	end
	if lib then
		for _, key in props.keys do
			local v = props.map[key]
			if V.is_el(v) then
				props.map[key] = evaluate_element_inline(v, cx, lib)
			elseif V.is_arr(v) then
				local items = table.create(#v)
				for i = 1, #v do
					local item = v[i]
					items[i] = if V.is_el(item) then evaluate_element_inline(item, cx, lib) else item
				end
				props.map[key] = V.arr(items)
			end
		end
	end
	return {
		k = "el",
		type_name = name,
		props = props,
		statement_id = nil,
		component_id = node.component_id,
		partial = false,
		dynamic = true,
	}
end

-- An expression's value. `lib` (the library) makes component calls keep their two-way bindings.
function evaluate(node: any, cx: any, lib: any): any
	local t = node.t
	if t == "Str" or t == "Num" or t == "Bool" then
		return node.v
	elseif t == "Null" or t == "Ph" then
		return NULL
	elseif t == "StateRef" then
		local scope = cx.extra_scope
		local v = scope and scope.map[node.n]
		if v ~= nil and not V.is_nullish(v) then
			return v
		end
		return cx.get_state(node.n)
	elseif t == "Ref" or t == "RuntimeRef" then
		return cx.resolve_ref(node.n)
	elseif t == "Arr" then
		local items = table.create(#node.els)
		for i, e in node.els do
			items[i] = evaluate(e, cx, nil)
		end
		return V.arr(items)
	elseif t == "Obj" then
		local o = V.obj()
		for _, pair in node.entries do
			V.set(o, pair[1], evaluate(pair[2], cx, nil))
		end
		return o
	elseif t == "Comp" then
		return evaluate_call(node, cx, lib)
	elseif t == "BinOp" then
		return binop(node.op, node.left, node.right, cx)
	elseif t == "Unary" then
		if node.op == "!" then
			return not V.truthy(evaluate(node.operand, cx, nil))
		elseif node.op == "-" then
			return -V.to_number(evaluate(node.operand, cx, nil))
		end
		return NULL
	elseif t == "Ternary" then
		if V.truthy(evaluate(node.cond, cx, nil)) then
			return evaluate(node["then"], cx, nil)
		end
		return evaluate(node["else"], cx, nil)
	elseif t == "Member" then
		local obj = evaluate(node.obj, cx, nil)
		local field = node.field
		if V.is_nullish(obj) then
			return NULL
		end
		if V.is_arr(obj) then
			if field == "length" then
				return #obj
			end
			-- Array pluck: the field of every item.
			local out = table.create(#obj)
			for i = 1, #obj do
				local item = obj[i]
				local v = if V.is_nullish(item) then UNDEF else V.get(item, field)
				out[i] = if V.is_nullish(v) then NULL else v
			end
			return V.arr(out)
		end
		return V.get(obj, field)
	elseif t == "Index" then
		local obj = evaluate(node.obj, cx, nil)
		local idx = evaluate(node.index, cx, nil)
		if V.is_nullish(obj) or V.is_nullish(idx) then
			return NULL
		end
		if V.is_arr(obj) then
			local i = V.to_number(idx)
			if i >= 0 and i == math.floor(i) then
				local got = obj[i + 1]
				return if got == nil then UNDEF else got
			end
			return UNDEF
		end
		return V.get(obj, V.js_string(idx))
	elseif t == "Assign" then
		return V.assign(node.target, node.value)
	end
	return NULL
end
Ev.evaluate = evaluate

-- One prop's value with two-way bindings kept on `reactive` props (lang-core
-- `evaluatePropCore`). `into(el, cx)` evaluates a nested element.
local function evaluate_prop(value: any, cx: any, reactive: boolean, lib: any, into: (any, any) -> any): any
	local k = V.kind(value)
	local result
	if k == "assign" and not reactive then
		result = non_null(cx.get_state(value.target))
	elseif k == "ast" then
		if value.t == "StateRef" and reactive then
			result = binding(value.n)
		else
			local v = evaluate(value, cx, lib)
			local vk = V.kind(v)
			if vk == "el" then
				result = into(v, cx)
			elseif vk == "arr" then
				local items = table.create(#v)
				for i = 1, #v do
					local item = v[i]
					items[i] = if V.is_el(item) then into(item, cx) else item
				end
				result = V.arr(items)
			elseif vk == "assign" and not reactive then
				result = non_null(cx.get_state(v.target))
			else
				result = v
			end
		end
	elseif k == "arr" then
		local items = table.create(#value)
		for i = 1, #value do
			items[i] = evaluate_prop(value[i], cx, reactive, lib, into)
		end
		result = V.arr(items)
	elseif k == "el" then
		result = into(value, cx)
	elseif V.is_plan_like(value) then
		result = value
	elseif k == "obj" then
		local nested = false
		for _, key in value.keys do
			local v = value.map[key]
			if V.type_of(v) == "object" and v ~= NULL then
				nested = true
				break
			end
		end
		if nested then
			local o = V.obj()
			for _, key in value.keys do
				V.set(o, key, evaluate_prop(value.map[key], cx, reactive, lib, into))
			end
			result = o
		else
			result = value
		end
	else
		result = value
	end
	if V.is_plan_like(result) then
		return Ev.own_steps(result)
	end
	return result
end

-- lang-core `evaluateElementInline`: nested elements in the same context.
function evaluate_element_inline(el: any, cx: any, lib: any): any
	if el.dynamic == false then
		return el
	end
	local function into(child, c)
		return evaluate_element_inline(child, c, lib)
	end
	local props = V.obj()
	for _, key in el.props.keys do
		local reactive = lib:is_bindable(el.type_name, key)
		V.set(props, key, evaluate_prop(el.props.map[key], cx, reactive, lib, into))
	end
	local out = table.clone(el)
	out.props = props
	return out
end

-- One tree evaluation: `{ cx, library, errors }` (runtime errors go to `errors`).
function Ev.tree(cx: any, library: any, errors: { any }): any
	return { cx = cx, library = library, errors = errors }
end

-- An element with every prop evaluated (lang-core `evaluateElementProps`).
-- A failed library call inside a prop is reported as a `runtime-error`
-- naming the element and the prop.
local function evaluate_element_props(el: any, tree: any): any
	if el.dynamic == false then
		return el
	end
	local key = ""
	local cx = tree.cx
	if cx.functions ~= nil or cx.actions ~= nil then
		cx = with(cx, {
			report_error = function(message: string)
				local e = E.new(
					"runtime",
					"runtime-error",
					`Evaluating prop "{key}" on {el.type_name} failed: {message}`
				)
				e.component = el.type_name
				e.statement_id = el.statement_id
				e.hint = `Check the expression used for prop "{key}"`
				table.insert(tree.errors, e)
			end,
		})
	end
	local function into(child, _)
		return evaluate_element_props(child, tree)
	end
	local props = V.obj()
	local lib = tree.library
	for _, k in el.props.keys do
		key = k
		local reactive = lib:is_bindable(el.type_name, k)
		V.set(props, k, evaluate_prop(el.props.map[k], cx, reactive, lib, into))
	end
	local out = table.clone(el)
	out.props = props
	return out
end
Ev.evaluate_element_props = evaluate_element_props

-- The evaluated root: `root`, or the component a runtime entry picks (`root
-- = $t ? A : B`); a runtime entry that is not a component reports `no-root`.
function Ev.evaluate_root(root: any, expression: any, tree: any): any
	if root then
		return evaluate_element_props(root, tree)
	end
	if expression == nil then
		return nil
	end
	local v = evaluate(expression, tree.cx, tree.library)
	if V.is_el(v) then
		return evaluate_element_props(v, tree)
	end
	local e = E.new("runtime", "no-root", "root does not evaluate to a component")
	e.statement_id = "root"
	table.insert(tree.errors, e)
	return nil
end

-- The value a binding writes for the user's `input` (lang-core `resolveStateField` setValue).
function Ev.binding_value(assign: any, input: any, cx: any): any
	local scope = V.obj()
	V.set(scope, "$value", input)
	return evaluate(assign.expr, with(cx, { extra_scope = scope }), nil)
end

return table.freeze(Ev)
