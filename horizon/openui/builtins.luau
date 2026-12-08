--!nonstrict
-- Built-in functions and action steps, and the reserved calls (lang-core
-- `parser/builtins.ts`, horizon-gpui lang/builtins.rs).
--
-- A call definition is `{ kind = "function" | "action", params, builtin, lazy }`;
-- a param `{ name, required, default?, schema? }` (`default` and `schema`
-- are `a2ui.json` values; a `default` of `J.NULL` is a default of null).

local V = require("./value")

local B = {}

local UNDEF, NULL = V.UNDEF, V.NULL

-- The built-in functions in prompt order: name, params, lazy.
local FUNCTIONS = {
	{ "Count", { "array" }, false },
	{ "First", { "array" }, false },
	{ "Last", { "array" }, false },
	{ "Sum", { "numbers" }, false },
	{ "Avg", { "numbers" }, false },
	{ "Min", { "numbers" }, false },
	{ "Max", { "numbers" }, false },
	{ "Sort", { "array", "field", "direction" }, false },
	{ "Filter", { "array", "field", "operator", "value" }, false },
	{ "Round", { "number", "decimals" }, false },
	{ "Abs", { "number" }, false },
	{ "Floor", { "number" }, false },
	{ "Ceil", { "number" }, false },
	{ "Each", { "array", "varName", "template" }, true },
}

-- The built-in steps: name, params, lazy.
local STEPS = {
	{ "Run", { "ref" }, true },
	{ "ToAssistant", { "message", "context" }, false },
	{ "OpenUrl", { "url" }, false },
	{ "Set", { "variable", "value" }, true },
	{ "Reset", { "variable" }, true },
}

local FUNCTION_NAMES, STEP_NAMES, PARAMS = {}, {}, {}
for _, f in FUNCTIONS do
	FUNCTION_NAMES[f[1]] = true
	PARAMS[f[1]] = f[2]
end
for _, s in STEPS do
	STEP_NAMES[s[1]] = true
	PARAMS[s[1]] = s[2]
end
PARAMS.Action = { "steps" }

local function named(names: { string }, required: boolean?): { any }
	local out = table.create(#names)
	for i, name in names do
		out[i] = { name = name, required = required == true }
	end
	return out
end

-- The built-in functions, steps and `Action`: every library's call registry
-- starts with these (name → definition).
function B.calls(): { [string]: any }
	local out = {}
	for _, f in FUNCTIONS do
		out[f[1]] = { kind = "function", params = named(f[2]), builtin = true, lazy = f[3] }
	end
	for _, s in STEPS do
		out[s[1]] = { kind = "action", params = named(s[2]), builtin = true, lazy = s[3] }
	end
	out.Action = { kind = "action", params = named({ "steps" }, true), builtin = true, lazy = true }
	return out
end

-- A built-in function, step or `Action` (not a component).
function B.is_builtin(name: string): boolean
	return name == "Action" or FUNCTION_NAMES[name] == true or STEP_NAMES[name] == true
end

-- A built-in function (not a step).
function B.is_builtin_function(name: string): boolean
	return FUNCTION_NAMES[name] == true
end

-- A built-in step or `Action`.
function B.is_builtin_step(name: string): boolean
	return name == "Action" or STEP_NAMES[name] == true
end

-- The param names of a built-in.
function B.param_names(name: string): { string }
	return PARAMS[name] or {}
end

-- `Query` and `Mutation`: statement-level calls only.
function B.is_reserved_call(name: string): boolean
	return name == "Query" or name == "Mutation"
end

-- ---- Running them ----

local function sum(items: any): number
	local total = 0
	for i = 1, #items do
		total += V.to_number(items[i])
	end
	return total
end

local function elementwise(value: any, f: (number) -> number): any
	if V.is_arr(value) then
		local out = table.create(#value)
		for i = 1, #value do
			out[i] = elementwise(value[i], f)
		end
		return V.arr(out)
	end
	return f(V.to_number(value))
end

-- `Math.round`: halves round up.
local function js_round(n: number): number
	if n ~= n or n == math.huge or n == -math.huge then
		return n
	end
	local floor = math.floor(n)
	return if n - floor >= 0.5 then floor + 1 else floor
end
B.js_round = js_round

-- `resolveField`: `obj[path]`, or a dot path.
local function resolve_field(obj: any, path: string): any
	if path == "" or V.is_nullish(obj) then
		return UNDEF
	end
	local cur = obj
	for _, part in string.split(path, ".") do
		if V.is_nullish(cur) then
			return UNDEF
		end
		cur = V.get(cur, part)
	end
	return cur
end

local function is_numeric(v: any): boolean
	local t = type(v)
	if t == "number" then
		return true
	elseif t == "string" then
		local n = V.js_number(v)
		return v ~= "" and n == n
	end
	return false
end

-- ---- Collation (`localeCompare`, approximated) ----

-- A Latin letter with a diacritic: its base letter and an accent id.
local FOLD = {}
for _, row in {
	{ "ÀÁÂÃÄÅĀĂĄ", "A" },
	{ "àáâãäåāăą", "a" },
	{ "ÇĆĈĊČ", "C" },
	{ "çćĉċč", "c" },
	{ "ĎĐ", "D" },
	{ "ďđ", "d" },
	{ "ÈÉÊËĒĔĖĘĚ", "E" },
	{ "èéêëēĕėęě", "e" },
	{ "ĜĞĠĢ", "G" },
	{ "ĝğġģ", "g" },
	{ "ĤĦ", "H" },
	{ "ĥħ", "h" },
	{ "ÌÍÎÏĨĪĬĮİ", "I" },
	{ "ìíîïĩīĭįı", "i" },
	{ "Ĵ", "J" },
	{ "ĵ", "j" },
	{ "Ķ", "K" },
	{ "ķ", "k" },
	{ "ĹĻĽĿŁ", "L" },
	{ "ĺļľŀł", "l" },
	{ "ÑŃŅŇ", "N" },
	{ "ñńņň", "n" },
	{ "ÒÓÔÕÖØŌŎŐ", "O" },
	{ "òóôõöøōŏő", "o" },
	{ "ŔŖŘ", "R" },
	{ "ŕŗř", "r" },
	{ "ŚŜŞŠ", "S" },
	{ "śŝşš", "s" },
	{ "ŢŤŦ", "T" },
	{ "ţťŧ", "t" },
	{ "ÙÚÛÜŨŪŬŮŰŲ", "U" },
	{ "ùúûüũūŭůűų", "u" },
	{ "Ŵ", "W" },
	{ "ŵ", "w" },
	{ "ÝŸŶ", "Y" },
	{ "ýÿŷ", "y" },
	{ "ŹŻŽ", "Z" },
	{ "źżž", "z" },
} do
	local i = 0
	for _, cp in utf8.codes(row[1]) do
		i += 1
		FOLD[cp] = { string.byte(row[2]), i }
	end
end

-- Whitespace, by code point (Unicode's White_Space).
local function is_space(cp: number): boolean
	return cp == 32
		or (cp >= 9 and cp <= 13)
		or cp == 0x85
		or cp == 0xA0
		or cp == 0x1680
		or (cp >= 0x2000 and cp <= 0x200A)
		or cp == 0x2028
		or cp == 0x2029
		or cp == 0x202F
		or cp == 0x205F
		or cp == 0x3000
end

-- A letter outside ASCII, roughly: not Latin-1's symbols, general
-- punctuation, symbols and arrows, CJK punctuation or emoji.
local function is_letter(cp: number): boolean
	if cp < 0x80 then
		return (cp >= 65 and cp <= 90) or (cp >= 97 and cp <= 122)
	end
	if cp < 0xC0 or cp == 0xD7 or cp == 0xF7 then
		return false
	end
	if (cp >= 0x2000 and cp <= 0x2BFF) or (cp >= 0x3000 and cp <= 0x303F) or cp >= 0x1F000 then
		return false
	end
	return true
end

-- Upper case and its lower form, for Latin-1, Latin Extended-A, Greek and Cyrillic.
local function case_of(cp: number): (boolean, number)
	if cp >= 65 and cp <= 90 then
		return true, cp + 32
	end
	if cp < 0x80 then
		return false, cp
	end
	if (cp >= 0xC0 and cp <= 0xDE and cp ~= 0xD7) or (cp >= 0x391 and cp <= 0x3A9) or (cp >= 0x410 and cp <= 0x42F) then
		return true, cp + 32
	end
	if cp >= 0x400 and cp <= 0x40F then
		return true, cp + 80
	end
	if cp >= 0x100 and cp <= 0x17F and cp % 2 == 0 then
		return true, cp + 1
	end
	return false, cp
end

-- Primary, secondary and tertiary weights of one character.
local function collation_key(cp: number): (number, number, number)
	local base, accent = cp, 0
	local fold = FOLD[cp]
	if fold then
		base, accent = fold[1], fold[2]
	end
	local upper, lower = case_of(base)
	local case = if upper then 2 else 1
	local primary
	-- hz-literal: weight bands (spaces, punctuation, digits, ASCII letters, other letters)
	if is_space(base) then
		primary = 0x100 + base
	elseif base >= 48 and base <= 57 then
		primary = 0x30000 + base
	elseif is_letter(lower) then
		primary = if lower < 0x80 then 0x40000 + lower else 0x50000 + lower
	else
		primary = 0x10000 + base
	end
	return primary, accent + 1, case
end

local function keys_of(s: string): { { number } }
	local out = {}
	local ok = pcall(function()
		for _, cp in utf8.codes(s) do
			local a, b, c = collation_key(cp)
			table.insert(out, { a, b, c })
		end
	end)
	if not ok then
		out = {}
		for i = 1, #s do
			local a, b, c = collation_key(string.byte(s, i))
			table.insert(out, { a, b, c })
		end
	end
	return out
end

local function compare_level(ka: { { number } }, kb: { { number } }, level: number): number
	local i, j = 1, 1
	while true do
		while ka[i] and ka[i][level] == 0 do
			i += 1
		end
		while kb[j] and kb[j][level] == 0 do
			j += 1
		end
		local a, b = ka[i], kb[j]
		if a == nil and b == nil then
			return 0
		elseif a == nil then
			return -1
		elseif b == nil then
			return 1
		end
		if a[level] ~= b[level] then
			return if a[level] < b[level] then -1 else 1
		end
		i += 1
		j += 1
	end
end

-- `String.prototype.localeCompare` approximated for the root collation
-- (ICU's default for English): spaces, then punctuation and symbols, then
-- digits, then letters by base letter; accents break ties, then case (lower
-- first). Other scripts sort after Latin by code point.
function B.locale_compare(a: string, b: string): number
	local ka, kb = keys_of(a), keys_of(b)
	for level = 1, 3 do
		local c = compare_level(ka, kb, level)
		if c ~= 0 then
			return c
		end
	end
	if a == b then
		return 0
	end
	return if a < b then -1 else 1
end

-- `Array.prototype.sort` as V8 runs it: undefined last, then an array
-- shorter than 64 as one run extended by binary insertion, a longer one by a
-- stable merge sort. A comparator result of NaN counts as 0.
function B.js_sort(items: { any }, compare: (any, any) -> number): { any }
	local a = {}
	local undefined = 0
	for _, v in items do
		if v == UNDEF then
			undefined += 1
		else
			table.insert(a, v)
		end
	end
	local function less(x, y)
		return compare(x, y) < 0
	end
	local n = #a
	-- hz-literal: V8's insertion-sort threshold
	if n >= 2 and n < 64 then
		local run = 3
		local descending = less(a[2], a[1])
		while run <= n do
			local order = compare(a[run], a[run - 1])
			if (descending and order >= 0) or (not descending and order < 0) then
				break
			end
			run += 1
		end
		if descending then
			local lo, hi = 1, run - 1
			while lo < hi do
				a[lo], a[hi] = a[hi], a[lo]
				lo += 1
				hi -= 1
			end
		end
		for start = run, n do
			local pivot = a[start]
			local left, right = 1, start
			while left < right do
				local mid = left + (right - left) // 2
				if less(pivot, a[mid]) then
					right = mid
				else
					left = mid + 1
				end
			end
			for k = start, left + 1, -1 do
				a[k] = a[k - 1]
			end
			a[left] = pivot
		end
	elseif n >= 2 then
		local width = 1
		while width < n do
			local lo = 1
			while lo <= n - width do
				local mid = lo + width
				local hi = math.min(lo + 2 * width, n + 1)
				local i, j = lo, mid
				local merged = {}
				while i < mid and j < hi do
					if less(a[j], a[i]) then
						table.insert(merged, a[j])
						j += 1
					else
						table.insert(merged, a[i])
						i += 1
					end
				end
				while i < mid do
					table.insert(merged, a[i])
					i += 1
				end
				while j < hi do
					table.insert(merged, a[j])
					j += 1
				end
				for k, v in merged do
					a[lo + k - 1] = v
				end
				lo += 2 * width
			end
			width *= 2
		end
	end
	for _ = 1, undefined do
		table.insert(a, UNDEF)
	end
	return a
end

local function sort(array: any, field: any, direction: any): any
	if not V.is_arr(array) then
		return array
	end
	local key = if V.is_nullish(field) then "" else V.js_string(field)
	local desc = (if V.is_nullish(direction) then "asc" else V.js_string(direction)) == "desc"
	local function compare(a, b): number
		local av, bv = a, b
		if key ~= "" then
			av, bv = resolve_field(a, key), resolve_field(b, key)
		end
		if is_numeric(av) and is_numeric(bv) then
			local diff = V.to_number(av) - V.to_number(bv)
			return if desc then -diff else diff
		end
		local cmp = B.locale_compare(V.text(av), V.text(bv))
		return if desc then -cmp else cmp
	end
	local items = table.create(#array)
	for i = 1, #array do
		items[i] = array[i]
	end
	return V.arr(B.js_sort(items, compare))
end

local function filter(array: any, field: any, operator: any, value: any): any
	if not V.is_arr(array) then
		return V.arr()
	end
	local key = if V.is_nullish(field) then "" else V.js_string(field)
	local op = if V.is_nullish(operator) then "==" else V.js_string(operator)
	local kept = {}
	for i = 1, #array do
		local item = array[i]
		local v = if key == "" then item else resolve_field(item, key)
		local keep
		if op == "==" then
			keep = V.loose_eq(v, value)
		elseif op == "!=" then
			keep = not V.loose_eq(v, value)
		elseif op == ">" then
			keep = V.to_number(v) > V.to_number(value)
		elseif op == "<" then
			keep = V.to_number(v) < V.to_number(value)
		elseif op == ">=" then
			keep = V.to_number(v) >= V.to_number(value)
		elseif op == "<=" then
			keep = V.to_number(v) <= V.to_number(value)
		elseif op == "contains" then
			keep = string.find(V.text(v), V.text(value), 1, true) ~= nil
		else
			keep = false
		end
		if keep then
			table.insert(kept, item)
		end
	end
	return V.arr(kept)
end

local function min_max(items: any, is_min: boolean): number
	local acc = V.to_number(items[1])
	for i = 1, #items do
		local b = V.to_number(items[i])
		if acc ~= acc or b ~= b then
			acc = 0 / 0
		elseif is_min then
			acc = math.min(acc, b)
		else
			acc = math.max(acc, b)
		end
	end
	return acc
end

-- Runs an eager built-in function on its evaluated args (an object).
function B.call(name: string, args: any): any
	local function arg(key: string): any
		local v = args.map[key]
		return if v == nil then UNDEF else v
	end
	if name == "Count" then
		local a = arg("array")
		return if V.is_arr(a) then #a else 0
	elseif name == "First" or name == "Last" then
		local a = arg("array")
		if not V.is_arr(a) then
			return NULL
		end
		local v = if name == "First" then a[1] else a[#a]
		return if V.is_nullish(v) then NULL else v
	elseif name == "Sum" then
		local a = arg("numbers")
		return if V.is_arr(a) then sum(a) else 0
	elseif name == "Avg" then
		local a = arg("numbers")
		return if V.is_arr(a) and #a > 0 then sum(a) / #a else 0
	elseif name == "Min" or name == "Max" then
		local a = arg("numbers")
		return if V.is_arr(a) and #a > 0 then min_max(a, name == "Min") else 0
	elseif name == "Sort" then
		return sort(arg("array"), arg("field"), arg("direction"))
	elseif name == "Filter" then
		return filter(arg("array"), arg("field"), arg("operator"), arg("value"))
	elseif name == "Round" then
		local decimals = arg("decimals")
		local d = if V.is_nullish(decimals) then 0 else V.to_number(decimals)
		local factor = 10 ^ d
		return elementwise(arg("number"), function(n)
			return js_round(n * factor) / factor
		end)
	elseif name == "Abs" then
		return elementwise(arg("number"), math.abs)
	elseif name == "Floor" then
		return elementwise(arg("number"), math.floor)
	elseif name == "Ceil" then
		return elementwise(arg("number"), math.ceil)
	end
	return NULL
end

return table.freeze(B)
