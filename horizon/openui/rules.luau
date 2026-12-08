--!nonstrict
-- Validation rules of inputs (lang-core `utils/validation.ts`; spec 1.0,
-- section 5.4; horizon-gpui lang/rules.rs). A rule is `{ kind, arg? }`.

local RX = require("../a2ui/regex_subset")
local V = require("./value")

local R = {}

-- `{required: true, minLength: 5}` as rules, in key order; `false` and null entries are skipped.
function R.parse_structured(rules: any): { any }
	local out = {}
	if not V.is_obj(rules) then
		return out
	end
	for _, k in rules.keys do
		local v = rules.map[k]
		if v == false or V.is_nullish(v) then
			continue
		end
		table.insert(out, { kind = k, arg = if v == true then nil else v })
	end
	return out
end

local function is_empty(value: any): boolean
	local k = V.kind(value)
	if value == nil or value == V.UNDEF or value == V.NULL then
		return true
	elseif k == "string" then
		return value == ""
	elseif k == "arr" then
		return #value == 0
	elseif k == "obj" then
		-- A form field `{value, componentType}`: its value.
		local v = value.map.value
		if v ~= nil then
			return is_empty(v)
		end
		return #value.keys == 0
	end
	return false
end

-- `parseFloat`: the longest decimal prefix (`"12abc"` is 12), `Infinity`, or NaN.
local function parse_float(text: string): number
	local t = V.trim_start(text)
	local sign, body = 1, t
	local first = string.sub(t, 1, 1)
	if first == "-" then
		sign, body = -1, string.sub(t, 2)
	elseif first == "+" then
		body = string.sub(t, 2)
	end
	if string.sub(body, 1, 8) == "Infinity" then
		return sign * math.huge
	end
	local int, frac = string.match(body, "^(%d*)%.?(%d*)")
	local dotted = string.match(body, "^%d*%.") ~= nil
	if (int == nil or int == "") and (frac == nil or frac == "") then
		return 0 / 0
	end
	local text_num = int .. (if dotted then "." .. frac else "")
	local rest = string.sub(body, #text_num + 1)
	local exp = string.match(rest, "^[eE][-+]?%d+")
	if exp then
		text_num ..= exp
	end
	text_num = string.gsub(text_num, "%.$", "")
	if string.sub(text_num, 1, 1) == "." then
		text_num = "0" .. text_num
	end
	local n = tonumber(text_num)
	return if n == nil then 0 / 0 else sign * n
end

local function number_arg(arg: any): number
	if arg == nil then
		return 0 / 0
	end
	return V.js_number(arg)
end

-- WHATWG `new URL(text)` succeeding, approximated: a scheme, and for the
-- special schemes a host.
function R.is_url(text: string): boolean
	local t = string.gsub(text, "^[\0- ]+", "")
	t = string.gsub(t, "[\0- ]+$", "")
	local colon = string.find(t, ":", 1, true)
	if colon == nil then
		return false
	end
	local scheme = string.sub(t, 1, colon - 1)
	if not string.match(scheme, "^%a[%w+%-.]*$") then
		return false
	end
	local rest = string.sub(t, colon + 1)
	local lower = string.lower(scheme)
	if lower == "http" or lower == "https" or lower == "ws" or lower == "wss" or lower == "ftp" then
		local host = string.gsub(rest, "^[/\\]+", "")
		host = string.match(host, "^[^/\\?#]*") or ""
		host = string.match(host, "([^@]*)$") or ""
		local h, port = string.match(host, "^(.*):([^:]*)$")
		if h and string.match(port, "^%d*$") then
			host = h
		end
		return host ~= "" and not string.find(host, "[ <>^|%%]") and not string.find(host, "%s")
	end
	return true
end

-- `/^[^\s@]+@[^\s@]+\.[^\s@]+$/`.
local function is_email(s: string): boolean
	local at = string.find(s, "@", 1, true)
	if at == nil then
		return false
	end
	local localpart, domain = string.sub(s, 1, at - 1), string.sub(s, at + 1)
	if localpart == "" or string.find(localpart, "%s") or string.find(domain, "[@%s]") then
		return false
	end
	-- `[^\s@]+\.[^\s@]+`: some dot with text on both sides.
	for i = 2, #domain - 1 do
		if string.sub(domain, i, i) == "." then
			return true
		end
	end
	return false
end

-- The first failing rule's message, or nil when `value` passes every rule (lang-core `validate`).
function R.validate(value: any, rules: { any }): string?
	for _, rule in rules do
		local kind = rule.kind
		local err = nil
		if kind == "required" then
			if is_empty(value) then
				err = "This field is required"
			elseif V.is_obj(value) then
				local all_bool = #value.keys > 0
				local any_true = false
				for _, k in value.keys do
					local v = value.map[k]
					if type(v) ~= "boolean" then
						all_bool = false
					elseif v then
						any_true = true
					end
				end
				if all_bool and not any_true then
					err = "At least one option is required"
				end
			end
		elseif is_empty(value) then
			-- An empty value passes every rule but `required`.
			err = nil
		elseif kind == "email" then
			if not (type(value) == "string" and is_email(value)) then
				err = "Please enter a valid email"
			end
		elseif kind == "url" then
			if not (type(value) == "string" and R.is_url(value)) then
				err = "Please enter a valid URL"
			end
		elseif kind == "numeric" then
			local ok = (type(value) == "number" and value == value)
				or (type(value) == "string" and parse_float(value) == parse_float(value) and V.trim(value) ~= "")
			if not ok then
				err = "Must be a number"
			end
		elseif kind == "min" or kind == "max" then
			local n = if type(value) == "number" then value else parse_float(V.js_string(value))
			local bound = number_arg(rule.arg)
			if n == n then
				-- NaN bounds fail, as `n >= NaN` is false in JavaScript.
				if kind == "min" and not (n >= bound) then
					err = `Must be at least {V.js_number_string(bound)}`
				elseif kind == "max" and not (n <= bound) then
					err = `Must be no more than {V.js_number_string(bound)}`
				end
			end
		elseif kind == "minLength" or kind == "maxLength" then
			if type(value) == "string" then
				local bound = number_arg(rule.arg)
				local len = V.utf16_len(value)
				if kind == "minLength" and not (len >= bound) then
					err = `Must be at least {V.js_number_string(bound)} characters`
				elseif kind == "maxLength" and not (len <= bound) then
					err = `Must be no more than {V.js_number_string(bound)} characters`
				end
			end
		elseif kind == "pattern" then
			-- An invalid pattern passes, as a `new RegExp` that throws does.
			if type(value) == "string" and type(rule.arg) == "string" then
				local re = RX.new(rule.arg)
				if re and not re:is_match(value) then
					err = "Invalid format"
				end
			end
		end
		if err then
			return err
		end
	end
	return nil
end

return table.freeze(R)
