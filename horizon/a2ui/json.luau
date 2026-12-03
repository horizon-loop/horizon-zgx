--!nonstrict
-- A2UI's JSON values in Luau: objects keep their keys' order (templates
-- repeat per key in order, errors name the first bad key), `null` is a value
-- (`J.NULL`) rather than a missing key, and empty arrays and objects stay
-- apart. zgx's `ui.json.decode` gives neither order nor `null`, so the
-- protocol core parses and writes its own.
--
--   null      J.NULL (a frozen sentinel; `J.is_null(v)`)
--   boolean   true / false
--   number    a Luau number (JSON makes no integer/float difference here)
--   string    a Luau string (UTF-8)
--   array     J.array { … }: a list from 1, with the array metatable
--   object    J.object(): a table with the object metatable; its key order is
--             kept beside it. Write keys with `J.set`/`J.remove` (never
--             `o[k] = v`), read with `o[k]`, walk with `J.keys(o)`.
--
-- A value never holds `nil`: absent is absent, `null` is `J.NULL`.

local J = {}

local NULL = table.freeze(setmetatable({}, {
	__tostring = function()
		return "null"
	end,
}))
J.NULL = NULL

local ObjectMT = table.freeze({ __a2ui = "object" })
local ArrayMT = table.freeze({ __a2ui = "array" })

-- Key order of every object, beside it (weak, so an object dropped is gone).
local order: { [any]: { string } } = setmetatable({}, { __mode = "k" }) :: any

function J.object(): any
	local o = setmetatable({}, ObjectMT)
	order[o] = {}
	return o
end

function J.array(list: { any }?): any
	return setmetatable(list or {}, ArrayMT)
end

function J.is_null(v: any): boolean
	return v == NULL
end

function J.is_object(v: any): boolean
	return type(v) == "table" and getmetatable(v) == ObjectMT
end

function J.is_array(v: any): boolean
	return type(v) == "table" and getmetatable(v) == ArrayMT
end

-- "null" | "boolean" | "number" | "string" | "array" | "object"
function J.kind(v: any): string
	if v == NULL then
		return "null"
	end
	local t = type(v)
	if t == "table" then
		local mt = getmetatable(v)
		if mt == ArrayMT then
			return "array"
		end
		return "object"
	end
	return t
end

function J.keys(o: any): { string }
	return order[o] or {}
end

function J.len(o: any): number
	local keys = order[o]
	return if keys then #keys else 0
end

-- A key as a JSON Pointer segment (RFC 6901: `~` as `~0`, `/` as `~1`).
function J.pointer_key(k: string): string
	return (string.gsub(string.gsub(k, "~", "~0"), "/", "~1"))
end

-- The key order of every object in `v` that has two keys or more, by JSON
-- Pointer from `v` (`""` for `v` itself, `"/call/args"`; array items from 0):
-- what `J.to_plain` drops and `J.from_plain(t, null, orders)` puts back.
function J.orders(v: any, pointer: string?, out: { [string]: { string } }?): { [string]: { string } }
	local acc = out or {}
	local at = pointer or ""
	if type(v) ~= "table" or v == NULL then
		return acc
	end
	if getmetatable(v) == ArrayMT then
		for i, item in v do
			J.orders(item, `{at}/{i - 1}`, acc)
		end
		return acc
	end
	local keys = order[v]
	if keys == nil then
		return acc
	end
	if #keys > 1 then
		acc[at] = table.clone(keys)
	end
	for _, k in keys do
		J.orders(v[k], `{at}/{J.pointer_key(k)}`, acc)
	end
	return acc
end

-- Sets `k` in object `o`, appending it to the order when new.
function J.set(o: any, k: string, v: any)
	if rawget(o, k) == nil then
		table.insert(order[o], k)
	end
	rawset(o, k, v)
end

-- Removes `k` from object `o`; returns what it held.
function J.remove(o: any, k: string): any
	local old = rawget(o, k)
	if old == nil then
		return nil
	end
	rawset(o, k, nil)
	local keys = order[o]
	local at = table.find(keys, k)
	if at then
		table.remove(keys, at)
	end
	return old
end

function J.has(o: any, k: string): boolean
	return J.is_object(o) and rawget(o, k) ~= nil
end

-- `o[k]` for objects, nil for anything else.
function J.get(o: any, k: string): any
	if J.is_object(o) then
		return rawget(o, k)
	end
	return nil
end

-- An object from ordered pairs: J.obj("a", 1, "b", 2).
function J.obj(...: any): any
	local o = J.object()
	local n = select("#", ...)
	for i = 1, n, 2 do
		local k, v = select(i, ...)
		if v ~= nil then
			J.set(o, k, v)
		end
	end
	return o
end

function J.clone(v: any): any
	if type(v) ~= "table" or v == NULL then
		return v
	end
	if getmetatable(v) == ArrayMT then
		local out = table.create(#v)
		for i, item in v do
			out[i] = J.clone(item)
		end
		return J.array(out)
	end
	local out = J.object()
	for _, k in order[v] do
		J.set(out, k, J.clone(v[k]))
	end
	return out
end

-- Deep equality; numbers by value, object keys in any order.
function J.equal(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" or a == NULL or b == NULL then
		return false
	end
	local ma, mb = getmetatable(a), getmetatable(b)
	if ma ~= mb then
		return false
	end
	if ma == ArrayMT then
		if #a ~= #b then
			return false
		end
		for i = 1, #a do
			if not J.equal(a[i], b[i]) then
				return false
			end
		end
		return true
	end
	local ka, kb = order[a], order[b]
	if #ka ~= #kb then
		return false
	end
	for _, k in ka do
		local w = rawget(b, k)
		if w == nil or not J.equal(a[k], w) then
			return false
		end
	end
	return true
end

-- ---- Decoding ----

local byte, sub, find = string.byte, string.sub, string.find

local ESCAPES = {
	[34] = '"',
	[92] = "\\",
	[47] = "/",
	[98] = "\b",
	[102] = "\f",
	[110] = "\n",
	[114] = "\r",
	[116] = "\t",
}

local function position(text: string, at: number): string
	local line, column = 1, 1
	for i = 1, at - 1 do
		if byte(text, i) == 10 then
			line += 1
			column = 1
		else
			column += 1
		end
	end
	return `line {line} column {column}`
end

local function fail(text: string, at: number, what: string): never
	error(`{what} at {position(text, at)}`, 0)
end

local decode_value

local function skip(text: string, at: number): number
	local _, e = find(text, "^[ \t\r\n]*", at)
	return (e :: number) + 1
end

local function decode_string(text: string, at: number): (string, number)
	-- `at` is just past the opening quote.
	local parts = {}
	local i = at
	while true do
		local s, e = find(text, '^[^"\\%c]+', i)
		if s then
			table.insert(parts, sub(text, s, e))
			i = (e :: number) + 1
		end
		local c = byte(text, i)
		if c == nil then
			fail(text, i, "EOF while parsing a string")
		elseif c == 34 then
			return table.concat(parts), i + 1
		elseif c == 92 then
			local n = byte(text, i + 1)
			if n == 117 then
				local hex = sub(text, i + 2, i + 5)
				if not find(hex, "^%x%x%x%x$") then
					fail(text, i, "invalid unicode escape")
				end
				local code = tonumber(hex, 16) :: number
				i += 6
				if code >= 0xD800 and code <= 0xDBFF then
					local low = if sub(text, i, i + 1) == "\\u" then tonumber(sub(text, i + 2, i + 5), 16) else nil
					if low and low >= 0xDC00 and low <= 0xDFFF then
						code = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
						i += 6
					else
						code = 0xFFFD
					end
				elseif code >= 0xDC00 and code <= 0xDFFF then
					code = 0xFFFD
				end
				table.insert(parts, utf8.char(code))
			else
				local escaped = n and ESCAPES[n]
				if not escaped then
					fail(text, i, "invalid escape")
				end
				table.insert(parts, escaped)
				i += 2
			end
		else
			fail(text, i, "control character (\\u0000-\\u001F) found while parsing a string")
		end
	end
end

local function decode_number(text: string, at: number): (number, number)
	local s, e = find(text, "^-?%d+%.?%d*[eE]?[-+]?%d*", at)
	if not s then
		fail(text, at, "expected value")
	end
	local literal = sub(text, s :: number, e :: number)
	if not find(literal, "^-?0[%.eE]") and find(literal, "^-?0%d") then
		fail(text, at, "invalid number")
	end
	if not find(literal, "^-?%d+$") and not find(literal, "^-?%d+%.%d+$") and not find(literal, "^-?%d+%.%d+[eE][-+]?%d+$")
		and not find(literal, "^-?%d+[eE][-+]?%d+$")
	then
		fail(text, at, "invalid number")
	end
	local n = tonumber(literal)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		fail(text, at, "number out of range")
	end
	return n :: number, (e :: number) + 1
end

function decode_value(text: string, at: number, depth: number): (any, number)
	if depth > 512 then
		fail(text, at, "recursion limit exceeded")
	end
	at = skip(text, at)
	local c = byte(text, at)
	if c == 123 then -- {
		local o = J.object()
		at = skip(text, at + 1)
		if byte(text, at) == 125 then
			return o, at + 1
		end
		while true do
			if byte(text, at) ~= 34 then
				fail(text, at, "key must be a string")
			end
			local key
			key, at = decode_string(text, at + 1)
			at = skip(text, at)
			if byte(text, at) ~= 58 then
				fail(text, at, "expected `:`")
			end
			local value
			value, at = decode_value(text, at + 1, depth + 1)
			J.set(o, key, value)
			at = skip(text, at)
			local d = byte(text, at)
			if d == 44 then
				at = skip(text, at + 1)
			elseif d == 125 then
				return o, at + 1
			else
				fail(text, at, "expected `,` or `}`")
			end
		end
	elseif c == 91 then -- [
		local list = {}
		at = skip(text, at + 1)
		if byte(text, at) == 93 then
			return J.array(list), at + 1
		end
		while true do
			local value
			value, at = decode_value(text, at, depth + 1)
			table.insert(list, value)
			at = skip(text, at)
			local d = byte(text, at)
			if d == 44 then
				at += 1
			elseif d == 93 then
				return J.array(list), at + 1
			else
				fail(text, at, "expected `,` or `]`")
			end
		end
	elseif c == 34 then
		return decode_string(text, at + 1)
	elseif c == 116 and sub(text, at, at + 3) == "true" then
		return true, at + 4
	elseif c == 102 and sub(text, at, at + 4) == "false" then
		return false, at + 5
	elseif c == 110 and sub(text, at, at + 3) == "null" then
		return NULL, at + 4
	elseif c == nil then
		fail(text, at, "EOF while parsing a value")
	end
	return decode_number(text, at)
end

-- Parses one JSON document; raises "<what> at line L column C" when it isn't one.
function J.decode(text: string): any
	local value, at = decode_value(text, 1, 0)
	at = skip(text, at)
	if at <= #text then
		fail(text, at, "trailing characters")
	end
	return value
end

-- `J.decode` that returns `nil, message` instead of raising.
function J.try_decode(text: string): (any, string?)
	local ok, value = pcall(J.decode, text)
	if ok then
		return value, nil
	end
	return nil, tostring(value)
end

-- ---- Encoding ----

-- The shortest text for a number, as serde_json and JavaScript write it:
-- whole numbers without a fraction, exponents without `+` or leading zeros.
function J.number_text(n: number): string
	if n ~= n then
		return "null"
	end
	if n == math.floor(n) and math.abs(n) < 1e21 then
		if n == 0 then
			return "0"
		end
		return string.format("%.0f", n)
	end
	local text = tostring(n)
	local mantissa, sign, digits = string.match(text, "^(.-)e([-+]?)0*(%d+)$")
	if mantissa then
		return mantissa .. "e" .. (if sign == "-" then "-" else "") .. digits
	end
	return text
end

local function escape_char(c: string): string
	local b = byte(c)
	if c == '"' then
		return '\\"'
	elseif c == "\\" then
		return "\\\\"
	elseif b == 10 then
		return "\\n"
	elseif b == 13 then
		return "\\r"
	elseif b == 9 then
		return "\\t"
	elseif b == 8 then
		return "\\b"
	elseif b == 12 then
		return "\\f"
	end
	return string.format("\\u%04x", b)
end

function J.quote(s: string): string
	return '"' .. string.gsub(s, '[%c"\\]', escape_char) .. '"'
end

local function encode(v: any, out: { string })
	if v == NULL or v == nil then
		table.insert(out, "null")
		return
	end
	local t = type(v)
	if t == "string" then
		table.insert(out, J.quote(v))
	elseif t == "number" then
		table.insert(out, J.number_text(v))
	elseif t == "boolean" then
		table.insert(out, if v then "true" else "false")
	elseif t == "table" then
		if getmetatable(v) == ArrayMT then
			table.insert(out, "[")
			for i, item in v do
				if i > 1 then
					table.insert(out, ",")
				end
				encode(item, out)
			end
			table.insert(out, "]")
		else
			table.insert(out, "{")
			local keys = order[v]
			if keys == nil then
				-- A plain table that isn't a JSON value: sorted keys, so the text is stable.
				keys = {}
				for k in v do
					table.insert(keys, tostring(k))
				end
				table.sort(keys)
			end
			for i, k in keys do
				if i > 1 then
					table.insert(out, ",")
				end
				table.insert(out, J.quote(k))
				table.insert(out, ":")
				encode(v[k], out)
			end
			table.insert(out, "}")
		end
	else
		table.insert(out, J.quote(tostring(v)))
	end
end

-- Compact JSON, keys in order (serde_json's `to_string`).
function J.encode(v: any): string
	local out = {}
	encode(v, out)
	return table.concat(out)
end

-- ---- Plain Luau tables ----

-- A Luau table (from `ui.json.decode` or written by hand) as a value: a table
-- with a metatable (zgx's empty-object mark, `ui.object`) or string keys is an
-- object, keys sorted; any other table a list. `null_value` (`ui.null`) is null.
-- `orders` (`J.orders` of the value `t` was made from, `pointer` where `t` sits
-- in it) puts each object's keys back in that order (keys it lacks sorted after).
function J.from_plain(t: any, null_value: any?, orders: { [string]: { string } }?, pointer: string?): any
	if t == nil or (null_value ~= nil and t == null_value) then
		return NULL
	end
	if type(t) ~= "table" or t == NULL or getmetatable(t) == ObjectMT or getmetatable(t) == ArrayMT then
		return t
	end
	local n = #t
	local keyed = getmetatable(t) ~= nil
	if not keyed then
		for k in t do
			if type(k) ~= "number" or k < 1 or k > n or k ~= math.floor(k) then
				keyed = true
				break
			end
		end
	end
	local at = pointer or ""
	if not keyed then
		local list = table.create(n)
		for i = 1, n do
			list[i] = J.from_plain(t[i], null_value, orders, if orders then `{at}/{i - 1}` else nil)
		end
		return J.array(list)
	end
	local keys = {}
	for k in t do
		table.insert(keys, tostring(k))
	end
	table.sort(keys)
	local first = orders and orders[at]
	if first then
		local placed: { [string]: boolean } = {}
		local ordered = {}
		for _, k in first do
			if t[k] ~= nil then
				table.insert(ordered, k)
				placed[k] = true
			end
		end
		for _, k in keys do
			if not placed[k] then
				table.insert(ordered, k)
			end
		end
		keys = ordered
	end
	local o = J.object()
	for _, k in keys do
		local v = t[k]
		if v == nil then
			v = t[tonumber(k)]
		end
		J.set(o, k, J.from_plain(v, null_value, orders, if orders then `{at}/{J.pointer_key(k)}` else nil))
	end
	return o
end

-- A value as plain Luau data zgx state can hold: objects as string-keyed
-- tables, arrays as lists, null as nil (as `null_value` inside a list, which
-- can't hold nil: pass `ui.null`; else `false`).
function J.to_plain(v: any, null_value: any?): any
	if v == NULL then
		return nil
	end
	if type(v) ~= "table" then
		return v
	end
	if getmetatable(v) == ArrayMT then
		local out = table.create(#v)
		for i, item in v do
			local plain = J.to_plain(item, null_value)
			if plain == nil then
				plain = if null_value ~= nil then null_value else false
			end
			out[i] = plain
		end
		return out
	end
	local out = {}
	for _, k in order[v] or {} do
		out[k] = J.to_plain(v[k], null_value)
	end
	return out
end

return table.freeze(J)
