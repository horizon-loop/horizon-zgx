--!nonstrict
-- The values an OpenUI Lang program evaluates to (horizon-gpui `horizon-openui`
-- lang/value.rs), with JavaScript's semantics where lang-core relies on them:
-- `undefined` beside `null`, `typeof`, truthiness, `String(v)`, `Number(v)`,
-- loose `==` and `Object.is`. Arrays, objects, elements, expressions,
-- bindings and plans are tables compared by identity where JavaScript
-- compares references.
--
--   undefined   V.UNDEF                null   V.NULL
--   boolean, number, string            Luau's own
--   array       { k = "arr", [1..n] }  (items never nil: V.UNDEF for a hole)
--   object      { k = "obj", keys = { … }, map = { … } }  (insertion order)
--   element     { k = "el", type_name, props (an object), statement_id?,
--                 component_id?, partial, dynamic? }
--   expression  { k = "ast", t = "Comp" | "Str" | … } (lang-core ASTNode)
--   binding     { k = "assign", target, expr }  (`$name = $value`)
--   plan        { k = "plan", steps = { step… } }  (lang-core ActionPlan)
--
-- A step is { s = "run" | "to_assistant" | "open_url" | "set" | "reset" |
-- "custom" | "data", … }: `data` holds a step object read from data
-- (`Action([{type: "open_url", url}])`), run by its `type`.

local J = require("../a2ui/json")

local V = {}

local UNDEF = table.freeze({ k = "undef" })
local NULL = table.freeze({ k = "null" })
V.UNDEF = UNDEF
V.NULL = NULL

local byte, sub, find, format = string.byte, string.sub, string.find, string.format

-- ---- Constructors ----

function V.arr(items: { any }?): any
	local a = items or {}
	a.k = "arr"
	return a
end

function V.obj(): any
	return { k = "obj", keys = {}, map = {} }
end

-- An object from ordered pairs: V.obj_of("a", 1, "b", 2).
function V.obj_of(...: any): any
	local o = V.obj()
	local n = select("#", ...)
	for i = 1, n, 2 do
		local k, v = select(i, ...)
		V.set(o, k, v)
	end
	return o
end

function V.plan(steps: { any }?): any
	return { k = "plan", steps = steps or {} }
end

function V.assign(target: string, expr: any): any
	return { k = "assign", target = target, expr = expr }
end

-- ---- Objects ----

-- `o[key]`, or nil when absent.
function V.get_own(o: any, key: string): any
	return o.map[key]
end

-- Sets `key`, keeping its position when it exists (JavaScript assignment).
function V.set(o: any, key: string, value: any)
	local map = o.map
	if map[key] == nil then
		table.insert(o.keys, key)
	end
	map[key] = value
end

function V.remove(o: any, key: string): any
	local map = o.map
	local old = map[key]
	if old == nil then
		return nil
	end
	map[key] = nil
	local keys = o.keys
	local at = table.find(keys, key)
	if at then
		table.remove(keys, at)
	end
	return old
end

function V.has_own(o: any, key: string): boolean
	return o.map[key] ~= nil
end

function V.clone_obj(o: any): any
	return { k = "obj", keys = table.clone(o.keys), map = table.clone(o.map) }
end

function V.clone_arr(a: any): any
	return table.clone(a)
end

-- ---- Kinds ----

function V.kind(v: any): string
	local t = type(v)
	if t == "table" then
		return v.k
	end
	return t
end

function V.is_nullish(v: any): boolean
	return v == NULL or v == UNDEF or v == nil
end

function V.is_arr(v: any): boolean
	return type(v) == "table" and v.k == "arr"
end

function V.is_obj(v: any): boolean
	return type(v) == "table" and v.k == "obj"
end

function V.is_el(v: any): boolean
	return type(v) == "table" and v.k == "el"
end

function V.is_ast(v: any): boolean
	return type(v) == "table" and v.k == "ast"
end

function V.is_plan(v: any): boolean
	return type(v) == "table" and v.k == "plan"
end

function V.is_assign(v: any): boolean
	return type(v) == "table" and v.k == "assign"
end

local function is_primitive(v: any): boolean
	local t = type(v)
	return t ~= "table" or v == NULL or v == UNDEF
end
V.is_primitive = is_primitive

-- `typeof v` with lang-core's `jsType`: arrays are "array".
function V.js_type(v: any): string
	local t = type(v)
	if t == "boolean" or t == "number" or t == "string" then
		return t
	end
	if v == UNDEF then
		return "undefined"
	end
	if t == "table" and v.k == "arr" then
		return "array"
	end
	return "object"
end

-- `typeof v`.
function V.type_of(v: any): string
	local t = V.js_type(v)
	return if t == "array" then "object" else t
end

-- JavaScript truthiness.
function V.truthy(v: any): boolean
	local t = type(v)
	if t == "boolean" then
		return v
	elseif t == "number" then
		return v ~= 0 and v == v
	elseif t == "string" then
		return v ~= ""
	end
	return v ~= NULL and v ~= UNDEF and v ~= nil
end

-- A plan, or a data object with a `steps` list (lang-core `isActionPlan`).
function V.is_plan_like(v: any): boolean
	if type(v) ~= "table" then
		return false
	end
	if v.k == "plan" then
		return true
	end
	if v.k == "obj" then
		local steps = v.map.steps
		return type(steps) == "table" and steps.k == "arr"
	end
	return false
end

-- ---- Strings ----

-- JavaScript's whitespace (`String.prototype.trim`, `\s`): ASCII's, NBSP,
-- the BOM and the Unicode space separators, as UTF-8.
local WIDE_SPACES = {
	"\u{a0}",
	"\u{feff}",
	"\u{1680}",
	"\u{2028}",
	"\u{2029}",
	"\u{202f}",
	"\u{205f}",
	"\u{3000}",
}
for cp = 0x2000, 0x200A do
	table.insert(WIDE_SPACES, utf8.char(cp))
end

-- The length of the whitespace at `at` (0 when none).
local function space_at(s: string, at: number): number
	local b = byte(s, at)
	if b == nil then
		return 0
	end
	if b == 32 or (b >= 9 and b <= 13) then
		return 1
	end
	if b < 0xC2 then
		return 0
	end
	for _, w in WIDE_SPACES do
		if sub(s, at, at + #w - 1) == w then
			return #w
		end
	end
	return 0
end
V.space_at = space_at

-- The length of the whitespace ending at `at` (0 when none).
local function space_before(s: string, at: number): number
	local b = byte(s, at)
	if b == nil then
		return 0
	end
	if b == 32 or (b >= 9 and b <= 13) then
		return 1
	end
	if b < 0x80 then
		return 0
	end
	for _, w in WIDE_SPACES do
		if at - #w + 1 >= 1 and sub(s, at - #w + 1, at) == w then
			return #w
		end
	end
	return 0
end

function V.trim_start(s: string): string
	local i = 1
	while true do
		local n = space_at(s, i)
		if n == 0 then
			break
		end
		i += n
	end
	return if i == 1 then s else sub(s, i)
end

function V.trim_end(s: string): string
	local j = #s
	while j > 0 do
		local n = space_before(s, j)
		if n == 0 then
			break
		end
		j -= n
	end
	return if j == #s then s else sub(s, 1, j)
end

-- JavaScript `String.prototype.trim`.
function V.trim(s: string): string
	return V.trim_end(V.trim_start(s))
end

-- The UTF-16 length of a UTF-8 string (JavaScript's `length`).
function V.utf16_len(s: string): number
	local ok, n = pcall(function()
		local count = 0
		for _, cp in utf8.codes(s) do
			count += if cp >= 0x10000 then 2 else 1
		end
		return count
	end)
	return if ok then n else #s
end

-- ---- Numbers ----

-- `Number.prototype.toString()`: ECMAScript Number::toString with the
-- shortest round-trip digits (Luau's `tostring` finds those).
local function js_number_string(n: number): string
	if n ~= n then
		return "NaN"
	end
	if n == 0 then
		return "0"
	end
	if n == math.huge then
		return "Infinity"
	end
	if n == -math.huge then
		return "-Infinity"
	end
	local text = tostring(math.abs(n))
	local digits, point
	local mantissa, exponent = string.match(text, "^([%d.]+)[eE]([-+]?%d+)$")
	if mantissa then
		digits = string.gsub(mantissa, "%.", "")
		point = (tonumber(exponent) :: number) + 1
	else
		local int, frac = string.match(text, "^(%d*)%.?(%d*)$")
		local all = (int or "") .. (frac or "")
		local lead = #(string.match(all, "^0*") :: string)
		digits = sub(all, lead + 1)
		point = #(int or "") - lead
	end
	digits = string.gsub(digits, "^0+", "")
	digits = string.gsub(digits, "0+$", "")
	local k = #digits
	local out = if n < 0 then "-" else ""
	if k <= point and point <= 21 then
		return out .. digits .. string.rep("0", point - k)
	elseif 0 < point and point <= 21 then
		return out .. sub(digits, 1, point) .. "." .. sub(digits, point + 1)
	elseif -6 < point and point <= 0 then
		return out .. "0." .. string.rep("0", -point) .. digits
	end
	local e = point - 1
	local body = sub(digits, 1, 1)
	if k > 1 then
		body ..= "." .. sub(digits, 2)
	end
	return out .. body .. "e" .. (if e > 0 then "+" else "-") .. tostring(math.abs(e))
end
V.js_number_string = js_number_string

local function radix_number(digits: string, radix: number): number
	if digits == "" then
		return 0 / 0
	end
	local n = 0
	for i = 1, #digits do
		local d = tonumber(sub(digits, i, i), 36)
		if d == nil or d >= radix then
			return 0 / 0
		end
		n = n * radix + d
	end
	return n
end

-- JavaScript `Number(text)`: trimmed, empty is 0, decimal, `0x`/`0o`/`0b`
-- integers, `Infinity`; anything else NaN.
local function js_string_to_number(text: string): number
	local t = V.trim(text)
	if t == "" then
		return 0
	end
	local lower = string.lower(t)
	local prefix = sub(lower, 1, 2)
	if prefix == "0x" then
		return radix_number(sub(lower, 3), 16)
	elseif prefix == "0o" then
		return radix_number(sub(lower, 3), 8)
	elseif prefix == "0b" then
		return radix_number(sub(lower, 3), 2)
	end
	local sign, body = 1, t
	local first = byte(t, 1)
	if first == 45 then -- -
		sign, body = -1, sub(t, 2)
	elseif first == 43 then -- +
		body = sub(t, 2)
	end
	if body == "Infinity" then
		return sign * math.huge
	end
	-- A StrDecimalLiteral: digits, an optional fraction, an optional exponent.
	local int, frac, exp = string.match(body, "^(%d*)%.?(%d*)([eE]?[-+]?%d*)$")
	if int == nil or (int == "" and frac == "") then
		return 0 / 0
	end
	if find(body, ".", 1, true) == nil and frac ~= "" then
		return 0 / 0
	end
	if exp ~= "" and not string.match(exp, "^[eE][-+]?%d+$") then
		return 0 / 0
	end
	local normalized = (if int == "" then "0" else int) .. "." .. (if frac == "" then "0" else frac) .. exp
	local n = tonumber(normalized)
	return if n == nil then 0 / 0 else sign * n
end
V.js_string_to_number = js_string_to_number

-- lang-core's `toNumber` (builtins.ts): numbers as they are, numeric strings
-- (else 0), booleans 1/0, else 0.
function V.to_number(v: any): number
	local t = type(v)
	if t == "number" then
		return v
	elseif t == "string" then
		local n = js_string_to_number(v)
		return if n ~= n then 0 else n
	elseif t == "boolean" then
		return if v then 1 else 0
	end
	return 0
end

-- ---- String(v), Number(v) ----

local function js_string(v: any): string
	local t = type(v)
	if t == "string" then
		return v
	elseif t == "number" then
		return js_number_string(v)
	elseif t == "boolean" then
		return if v then "true" else "false"
	elseif v == UNDEF or v == nil then
		return "undefined"
	elseif v == NULL then
		return "null"
	elseif v.k == "arr" then
		local parts = table.create(#v)
		for i = 1, #v do
			local item = v[i]
			parts[i] = if V.is_nullish(item) then "" else js_string(item)
		end
		return table.concat(parts, ",")
	end
	return "[object Object]"
end
V.js_string = js_string

-- JavaScript `Number(v)`.
function V.js_number(v: any): number
	local t = type(v)
	if t == "number" then
		return v
	elseif t == "string" then
		return js_string_to_number(v)
	elseif t == "boolean" then
		return if v then 1 else 0
	elseif v == NULL then
		return 0
	elseif type(v) == "table" and v.k == "arr" then
		return js_string_to_number(js_string(v))
	end
	return 0 / 0
end

-- `String(v)` but "" for null and undefined.
function V.text(v: any): string
	if V.is_nullish(v) then
		return ""
	end
	return js_string(v)
end

-- ---- Equality ----

local function is_negative_zero(n: number): boolean
	return n == 0 and 1 / n < 0
end

-- `Object.is`: primitives by value (NaN is NaN, 0 is not -0), the rest by reference.
function V.same(a: any, b: any): boolean
	if type(a) == "number" and type(b) == "number" then
		if a ~= a and b ~= b then
			return true
		end
		return a == b and is_negative_zero(a) == is_negative_zero(b)
	end
	return rawequal(a, b)
end

-- JavaScript `===`.
function V.strict_eq(a: any, b: any): boolean
	if type(a) == "number" and type(b) == "number" then
		return a == b
	end
	return rawequal(a, b)
end

-- JavaScript loose equality `==`.
local function loose_eq(a: any, b: any): boolean
	local an, bn = V.is_nullish(a), V.is_nullish(b)
	if an or bn then
		return an and bn
	end
	local ta, tb = type(a), type(b)
	if ta == tb and ta ~= "table" then
		return V.strict_eq(a, b)
	end
	local pa, pb = is_primitive(a), is_primitive(b)
	if not pa and not pb then
		return rawequal(a, b)
	end
	if ta == "boolean" then
		return loose_eq(V.js_number(a), b)
	end
	if tb == "boolean" then
		return loose_eq(a, V.js_number(b))
	end
	if ta == "number" and tb == "string" then
		return a == V.js_number(b)
	end
	if ta == "string" and tb == "number" then
		return V.js_number(a) == b
	end
	-- An object against a primitive compares its primitive form.
	if not pa then
		return loose_eq(js_string(a), b)
	end
	return loose_eq(a, js_string(b))
end
V.loose_eq = loose_eq

-- Structural equality (key order counts); NaN equals NaN.
local function equal(a: any, b: any): boolean
	if rawequal(a, b) then
		return true
	end
	local ta, tb = type(a), type(b)
	if ta ~= tb then
		return false
	end
	if ta == "number" then
		return a == b or (a ~= a and b ~= b)
	end
	if ta ~= "table" or a.k ~= b.k then
		return false
	end
	local k = a.k
	if k == "arr" then
		if #a ~= #b then
			return false
		end
		for i = 1, #a do
			if not equal(a[i], b[i]) then
				return false
			end
		end
		return true
	elseif k == "obj" then
		local ka, kb = a.keys, b.keys
		if #ka ~= #kb then
			return false
		end
		for i, key in ka do
			if kb[i] ~= key or not equal(a.map[key], b.map[key]) then
				return false
			end
		end
		return true
	elseif k == "el" then
		return a.type_name == b.type_name
			and a.statement_id == b.statement_id
			and a.component_id == b.component_id
			and a.partial == b.partial
			and a.dynamic == b.dynamic
			and equal(a.props, b.props)
	elseif k == "assign" then
		return a.target == b.target and equal(a.expr, b.expr)
	elseif k == "plan" then
		if #a.steps ~= #b.steps then
			return false
		end
		for i, s in a.steps do
			if not equal(V.step_value(s), V.step_value(b.steps[i])) then
				return false
			end
		end
		return true
	elseif k == "ast" then
		return J.equal(V.ast_json(a), V.ast_json(b))
	end
	return false
end
V.equal = equal

-- ---- Members ----

local function array_index(key: string): number?
	if key == "" or (#key > 1 and byte(key, 1) == 48) or not string.match(key, "^%d+$") then
		return nil
	end
	return tonumber(key)
end
V.array_index = array_index

-- The UTF-16 code units of a string (lone surrogates of bad UTF-8 aside).
local function utf16_units(s: string): { number }
	local units = {}
	local ok = pcall(function()
		for _, cp in utf8.codes(s) do
			if cp >= 0x10000 then
				local c = cp - 0x10000
				table.insert(units, 0xD800 + bit32.rshift(c, 10))
				table.insert(units, 0xDC00 + bit32.band(c, 0x3FF))
			else
				table.insert(units, cp)
			end
		end
	end)
	if not ok then
		units = {}
		for i = 1, #s do
			units[i] = byte(s, i)
		end
	end
	return units
end

-- `obj[key]` for a property name: object members, array and string indexes
-- and `length`, element fields.
function V.get(v: any, key: string): any
	local t = type(v)
	if t == "string" then
		if key == "length" then
			return V.utf16_len(v)
		end
		local i = array_index(key)
		if i == nil then
			return UNDEF
		end
		local units = utf16_units(v)
		local unit = units[i + 1]
		if unit == nil then
			return UNDEF
		end
		if unit >= 0xD800 and unit <= 0xDFFF then
			return "\u{fffd}"
		end
		return utf8.char(unit)
	end
	if t ~= "table" then
		return UNDEF
	end
	local k = v.k
	if k == "obj" then
		local got = v.map[key]
		return if got == nil then UNDEF else got
	elseif k == "arr" then
		if key == "length" then
			return #v
		end
		local i = array_index(key)
		local got = i and v[i + 1]
		return if got == nil then UNDEF else got
	elseif k == "el" then
		if key == "type" then
			return "element"
		elseif key == "typeName" then
			return v.type_name
		elseif key == "props" then
			return v.props
		elseif key == "partial" then
			return v.partial
		elseif key == "statementId" then
			return v.statement_id or UNDEF
		elseif key == "componentId" then
			return v.component_id or UNDEF
		end
		return UNDEF
	elseif k == "plan" then
		if key == "steps" then
			local items = table.create(#v.steps)
			for i, s in v.steps do
				items[i] = V.step_value(s)
			end
			return V.arr(items)
		end
		return UNDEF
	elseif k == "assign" then
		if key == "__reactive" then
			return "assign"
		elseif key == "target" then
			return v.target
		end
		return UNDEF
	end
	return UNDEF
end

-- `"key" in obj` for objects and the object forms of elements and plans.
function V.has(v: any, key: string): boolean
	if type(v) ~= "table" then
		return false
	end
	local k = v.k
	if k == "obj" then
		return v.map[key] ~= nil
	elseif k == "plan" then
		return key == "steps"
	elseif k == "el" then
		return key == "type" or key == "typeName" or key == "props" or key == "partial"
	elseif k == "assign" then
		return key == "__reactive" or key == "target" or key == "expr"
	end
	return false
end

-- ---- Steps ----

-- A step as lang-core's step object (`{type: "open_url", url}`).
function V.step_value(s: any): any
	local s_ = s.s
	if s_ == "data" then
		return s.value
	end
	local o = V.obj()
	if s_ == "run" then
		V.set(o, "type", "run")
		V.set(o, "statementId", s.statement_id)
		V.set(o, "refType", s.ref_type)
	elseif s_ == "to_assistant" then
		V.set(o, "type", "continue_conversation")
		V.set(o, "message", s.message)
		if s.context ~= nil then
			V.set(o, "context", s.context)
		end
	elseif s_ == "open_url" then
		V.set(o, "type", "open_url")
		V.set(o, "url", s.url)
	elseif s_ == "set" then
		V.set(o, "type", "set")
		V.set(o, "target", s.target)
		V.set(o, "valueAST", s.value)
	elseif s_ == "reset" then
		V.set(o, "type", "reset")
		V.set(o, "targets", V.arr(table.clone(s.targets)))
	elseif s_ == "custom" then
		V.set(o, "type", "custom_action")
		V.set(o, "name", s.name)
		V.set(o, "params", s.params)
	end
	return o
end

-- ---- JSON ----

-- A JSON number: non-finite ones as null.
local function json_number(n: number): any
	if n ~= n or n == math.huge or n == -math.huge then
		return J.NULL
	end
	if n == 0 then
		return 0
	end
	return n
end
V.json_number = json_number

local to_json

-- An expression as lang-core's JSON form (`{k: "Str", v: "x"}`).
local function ast_json(a: any): any
	local t = a.t
	if t == "Comp" then
		local args = table.create(#a.args)
		for i, arg in a.args do
			args[i] = ast_json(arg)
		end
		local o = J.obj("k", "Comp", "name", a.name, "args", J.array(args))
		if a.mapped then
			local m = J.object()
			for _, pair in a.mapped do
				J.set(m, pair[1], ast_json(pair[2]))
			end
			J.set(o, "mappedProps", m)
		end
		if a.func then
			J.set(o, "fn", true)
		end
		if a.component_id then
			J.set(o, "componentId", a.component_id)
		end
		return o
	elseif t == "Str" then
		return J.obj("k", "Str", "v", a.v)
	elseif t == "Num" then
		return J.obj("k", "Num", "v", json_number(a.v))
	elseif t == "Bool" then
		return J.obj("k", "Bool", "v", a.v)
	elseif t == "Null" then
		return J.obj("k", "Null")
	elseif t == "Arr" then
		local els = table.create(#a.els)
		for i, e in a.els do
			els[i] = ast_json(e)
		end
		return J.obj("k", "Arr", "els", J.array(els))
	elseif t == "Obj" then
		local entries = table.create(#a.entries)
		for i, pair in a.entries do
			entries[i] = J.array({ pair[1], ast_json(pair[2]) })
		end
		return J.obj("k", "Obj", "entries", J.array(entries))
	elseif t == "Ref" or t == "Ph" or t == "StateRef" then
		return J.obj("k", t, "n", a.n)
	elseif t == "RuntimeRef" then
		return J.obj("k", "RuntimeRef", "n", a.n, "refType", a.ref_type)
	elseif t == "BinOp" then
		return J.obj("k", "BinOp", "op", a.op, "left", ast_json(a.left), "right", ast_json(a.right))
	elseif t == "Unary" then
		return J.obj("k", "UnaryOp", "op", a.op, "operand", ast_json(a.operand))
	elseif t == "Ternary" then
		return J.obj("k", "Ternary", "cond", ast_json(a.cond), "then", ast_json(a["then"]), "else", ast_json(a["else"]))
	elseif t == "Member" then
		return J.obj("k", "Member", "obj", ast_json(a.obj), "field", a.field)
	elseif t == "Index" then
		return J.obj("k", "Index", "obj", ast_json(a.obj), "index", ast_json(a.index))
	elseif t == "Assign" then
		return J.obj("k", "Assign", "target", a.target, "value", ast_json(a.value))
	end
	return J.NULL
end
V.ast_json = ast_json

local function obj_json(o: any): any
	local out = J.object()
	local map = o.map
	for _, key in o.keys do
		local v = map[key]
		if v ~= UNDEF then
			J.set(out, key, to_json(v))
		end
	end
	return out
end

-- `JSON.parse(JSON.stringify(v))` as an `a2ui.json` value: undefined members
-- are left out and undefined items are null, non-finite numbers are null.
function to_json(v: any): any
	local t = type(v)
	if t == "string" or t == "boolean" then
		return v
	elseif t == "number" then
		return json_number(v)
	elseif v == nil or v == UNDEF or v == NULL then
		return J.NULL
	end
	local k = v.k
	if k == "arr" then
		local items = table.create(#v)
		for i = 1, #v do
			items[i] = to_json(v[i])
		end
		return J.array(items)
	elseif k == "obj" then
		return obj_json(v)
	elseif k == "el" then
		local out = J.obj("type", "element")
		if v.statement_id then
			J.set(out, "statementId", v.statement_id)
		end
		if v.component_id then
			J.set(out, "componentId", v.component_id)
		end
		J.set(out, "typeName", v.type_name)
		J.set(out, "props", obj_json(v.props))
		J.set(out, "partial", v.partial)
		if v.dynamic ~= nil then
			J.set(out, "hasDynamicProps", v.dynamic)
		end
		return out
	elseif k == "ast" then
		return ast_json(v)
	elseif k == "assign" then
		return J.obj("__reactive", "assign", "target", v.target, "expr", ast_json(v.expr))
	elseif k == "plan" then
		local steps = table.create(#v.steps)
		for i, s in v.steps do
			steps[i] = to_json(V.step_value(s))
		end
		return J.obj("steps", J.array(steps))
	end
	return J.NULL
end
V.to_json = to_json

-- An `a2ui.json` value (or plain JSON data) as program data.
local function from_json(j: any): any
	if j == nil or j == J.NULL then
		return NULL
	end
	if type(j) ~= "table" then
		return j
	end
	if J.is_array(j) then
		local items = table.create(#j)
		for i, item in j do
			items[i] = from_json(item)
		end
		return V.arr(items)
	end
	local o = V.obj()
	for _, key in J.keys(j) do
		V.set(o, key, from_json(j[key]))
	end
	return o
end
V.from_json = from_json

-- `JSON.stringify(v)`, compact; nil for undefined.
function V.json_text(v: any): string?
	if v == UNDEF or v == nil then
		return nil
	end
	return J.encode(to_json(v))
end

-- `JSON.stringify(text)`: a JSON string literal.
function V.json_string(text: string): string
	return J.quote(text)
end

return table.freeze(V)
