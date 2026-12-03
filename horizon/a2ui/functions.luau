--!nonstrict
-- Renderer-side functions (horizon-gpui's horizon-a2ui `functions.rs`): the
-- Basic Catalog's validators, formatters and logic, plus any the host
-- registers. `formatString`, `openUrl` and `@index` need the evaluator and live
-- in `eval.luau`. A function is `fn(args: J object, ctx: CallContext) -> J value`
-- and raises an A2uiError on failure.

local J = require("@self/json")
local E = require("@self/error")
local expression = require("@self/expression")
local regex_subset = require("@self/regex_subset")

local M = {}

local trim = expression.trim

-- Names `eval.luau` implements itself.
M.CONTEXT_FUNCTIONS = table.freeze({ "formatString", "openUrl" })

local function expr_error(message: string): never
	E.raise(E.expression(message))
end

-- `DynamicBoolean` coercion: booleans as is, a `ValidationResult` by `valid`,
-- `"true"`/`"false"` in any case, numbers other than 0; everything else is false.
function M.to_bool(value: any): boolean
	local kind = J.kind(value)
	if kind == "boolean" then
		return value
	elseif kind == "object" then
		return value.valid == true
	elseif kind == "string" then
		return string.lower(value) == "true"
	elseif kind == "number" then
		return value ~= 0
	end
	return false
end
local to_bool = M.to_bool

-- Interpolation text: `null` → empty, objects and arrays as compact JSON,
-- whole numbers below 1e21 without a fraction, other numbers in their shortest form.
function M.to_text(value: any): string
	local kind = J.kind(value)
	if kind == "null" then
		return ""
	elseif kind == "string" then
		return value
	elseif kind == "boolean" then
		return if value then "true" else "false"
	elseif kind == "number" then
		if value == math.floor(value) and math.abs(value) < 1e21 then
			return string.format("%.0f", value)
		end
		return J.number_text(value)
	end
	return J.encode(value)
end
local to_text = M.to_text

-- A number from a number, numeric string (Rust's `f64` grammar, trimmed) or boolean.
function M.to_number(value: any): number?
	local kind = J.kind(value)
	if kind == "number" then
		return value
	elseif kind == "string" then
		local text = trim(value)
		if not expression.valid_number(text) then
			return nil
		end
		local n = tonumber((string.gsub(text, "^%+", "")))
		if n == nil or n ~= n or n == math.huge or n == -math.huge then
			return nil
		end
		return n
	elseif kind == "boolean" then
		return if value then 1 else 0
	end
	return nil
end
local to_number = M.to_number

-- `number_from_f64` for function results.
function M.number(value: number): number
	return expression.number_from_f64(value)
end

local function arg(args: any, name: string): any
	local v = args[name]
	if v == nil then
		return J.NULL
	end
	return v
end

local function valid(ok: boolean): any
	return J.obj("valid", ok)
end

local function required(args)
	local value = arg(args, "value")
	local empty = J.is_null(value) or value == "" or (J.is_array(value) and #value == 0)
	return valid(not empty)
end

local function regex(args)
	local pattern = to_text(arg(args, "pattern"))
	local value = to_text(arg(args, "value"))
	local matched, err = regex_subset.regex_test(pattern, value)
	if matched == nil then
		expr_error(err)
	end
	return valid(matched)
end

local function length(args)
	local value = arg(args, "value")
	local len
	if J.is_array(value) then
		len = #value
	elseif J.is_null(value) then
		len = 0
	else
		local text = to_text(value)
		len = utf8.len(text) or #text
	end
	local min = to_number(arg(args, "min"))
	local max = to_number(arg(args, "max"))
	return valid((min == nil or len >= min) and (max == nil or len <= max))
end

local function numeric(args)
	local value = to_number(arg(args, "value"))
	if value == nil then
		return valid(false)
	end
	-- (ok, bound): a missing bound is fine, an unreadable one fails.
	local function bound(name: string): (boolean, number?)
		local v = arg(args, name)
		if J.is_null(v) then
			return true, nil
		end
		local n = to_number(v)
		return n ~= nil, n
	end
	local min_ok, min = bound("min")
	local max_ok, max = bound("max")
	if not (min_ok and max_ok) then
		return valid(false)
	end
	return valid((min == nil or value >= min) and (max == nil or value <= max))
end

-- `^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$`
local function email(args)
	local text = to_text(arg(args, "value"))
	local ok = false
	local at = string.find(text, "@", 1, true)
	if at then
		local localpart, domain = string.sub(text, 1, at - 1), string.sub(text, at + 1)
		local local_ok = string.find(localpart, "^[%w._%%+-]+$") ~= nil
		local dot = string.find(domain, "%.[^.]*$")
		local domain_ok = false
		if dot then
			local host, tld = string.sub(domain, 1, dot - 1), string.sub(domain, dot + 1)
			domain_ok = string.find(host, "^[%w.-]+$") ~= nil and string.find(tld, "^%a%a+$") ~= nil
		end
		ok = local_ok and domain_ok
	end
	if ok then
		return valid(true)
	end
	return J.obj(
		"valid",
		false,
		"code",
		"INVALID_EMAIL",
		"message",
		"Please enter a valid email address (e.g. user@example.com).",
		"severity",
		"error"
	)
end

local function decimals_arg(args): number?
	local v = arg(args, "decimals")
	if J.is_null(v) then
		return nil
	end
	local n = to_number(v)
	if n == nil or not (n >= 0 and n <= 20) then
		expr_error("decimals must be a number from 0 to 20")
	end
	return math.floor(n)
end

local function grouping_arg(args): boolean
	local v = arg(args, "grouping")
	if J.is_null(v) then
		return true
	end
	return to_bool(v)
end

-- `value` with exactly `decimals` fraction digits, ties rounded away from zero like `Intl.NumberFormat`.
function M.fixed(value: number, decimals: number): string
	local long = string.format("%." .. (decimals + 30) .. "f", math.abs(value))
	local point = string.find(long, ".", 1, true)
	local int_part, fraction = string.sub(long, 1, point - 1), string.sub(long, point + 1)
	local kept = string.sub(fraction, 1, decimals)
	local round_up = string.byte(fraction, decimals + 1) >= 53
	local digits = {}
	for i = 1, #int_part do
		table.insert(digits, string.byte(int_part, i))
	end
	for i = 1, #kept do
		table.insert(digits, string.byte(kept, i))
	end
	if round_up then
		local index = #digits
		while true do
			if index == 0 then
				table.insert(digits, 1, 49)
				break
			end
			if digits[index] == 57 then
				digits[index] = 48
				index -= 1
			else
				digits[index] += 1
				break
			end
		end
	end
	local split = #digits - decimals
	local text = string.char(table.unpack(digits, 1, split))
	if decimals > 0 then
		text ..= "." .. string.char(table.unpack(digits, split + 1, #digits))
	end
	local zero = string.find(text, "^[0.]*$") ~= nil
	if value < 0 and not zero then
		return "-" .. text
	end
	return text
end
local fixed = M.fixed

-- Inserts `,` every three integer digits.
function M.group(text: string): string
	local sign, rest = "", text
	if string.sub(text, 1, 1) == "-" then
		sign, rest = "-", string.sub(text, 2)
	end
	local int_part, fraction = rest, nil
	local point = string.find(rest, ".", 1, true)
	if point then
		int_part, fraction = string.sub(rest, 1, point - 1), string.sub(rest, point + 1)
	end
	local out = {}
	local n = #int_part
	for index = 1, n do
		if index > 1 and (n - index + 1) % 3 == 0 then
			table.insert(out, ",")
		end
		table.insert(out, string.sub(int_part, index, index))
	end
	local grouped = table.concat(out)
	if fraction then
		return `{sign}{grouped}.{fraction}`
	end
	return sign .. grouped
end
local group = M.group

local function format_number(args)
	local value = to_number(arg(args, "value"))
	if value == nil then
		expr_error("formatNumber needs a number")
	end
	local decimals = decimals_arg(args)
	local text
	if decimals ~= nil then
		text = fixed(value, decimals)
	else
		-- `Intl.NumberFormat` defaults: up to three fraction digits, trailing zeros dropped.
		text = fixed(value, 3)
		if string.find(text, ".", 1, true) then
			text = string.gsub(string.gsub(text, "0+$", ""), "%.$", "")
		end
		if text == "-0" then
			text = "0"
		end
	end
	return if grouping_arg(args) then group(text) else text
end

local CURRENCIES = {
	USD = { "$", 2 },
	EUR = { "€", 2 },
	GBP = { "£", 2 },
	JPY = { "¥", 0 },
	CNY = { "CN¥", 2 },
	INR = { "₹", 2 },
	KRW = { "₩", 0 },
	CAD = { "CA$", 2 },
	AUD = { "A$", 2 },
}

local function format_currency(args)
	local value = to_number(arg(args, "value"))
	if value == nil then
		expr_error("formatCurrency needs a number")
	end
	local c = arg(args, "currency")
	local currency = if J.is_null(c) then "USD" else string.upper(to_text(c))
	local known = CURRENCIES[currency]
	local symbol, default_decimals = "", 2
	if known then
		symbol, default_decimals = known[1], known[2]
	end
	local decimals = decimals_arg(args)
	if decimals == nil then
		decimals = default_decimals
	end
	local text = fixed(math.abs(value), decimals)
	if grouping_arg(args) then
		text = group(text)
	end
	local sign = if value < 0 and string.find(text, "[1-9]") then "-" else ""
	-- CLDR `currencySpacing`: an alphabetic symbol (a bare ISO code) is followed by a no-break space.
	if symbol == "" then
		symbol = currency .. "\u{a0}"
	end
	return sign .. symbol .. text
end

-- Date helpers ---------------------------------------------------------------

local function is_leap(year: number): boolean
	return (year % 4 == 0 and year % 100 ~= 0) or year % 400 == 0
end

local function days_in_month(year: number, month: number): number
	if month == 2 then
		return if is_leap(year) then 29 else 28
	elseif month == 4 or month == 6 or month == 9 or month == 11 then
		return 30
	end
	return 31
end

-- Howard Hinnant's `days_from_civil`.
local function days_from_civil(year: number, month: number, day: number): number
	if month <= 2 then
		year -= 1
	end
	local era = year // 400
	local yoe = year - era * 400
	local doy = (153 * (if month > 2 then month - 3 else month + 9) + 2) // 5 + day - 1
	local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
	return era * 146097 + doe - 719468
end

function M.civil_from_days(days: number): (number, number, number)
	local z = days + 719468
	local era = z // 146097
	local doe = z - era * 146097
	local yoe = (doe - doe // 1460 + doe // 36524 - doe // 146096) // 365
	local doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
	local mp = (5 * doy + 2) // 153
	local day = doy - (153 * mp + 2) // 5 + 1
	local month = if mp < 10 then mp + 3 else mp - 9
	return yoe + era * 400 + (if month <= 2 then 1 else 0), month, day
end
local civil_from_days = M.civil_from_days

local function iso(year, month, day, hour, minute, second, millis): string
	return string.format("%04d-%02d-%02dT%02d:%02d:%02d.%03dZ", year, month, day, hour, minute, second, millis)
end

-- The current UTC time as ISO 8601 with milliseconds.
function M.now_iso8601(): string
	local millis = math.floor(ui.now())
	local days, ms = millis // 86400000, millis % 86400000
	local y, m, d = civil_from_days(days)
	return iso(y, m, d, ms // 3600000, ms // 60000 % 60, ms // 1000 % 60, ms % 1000)
end

-- `text` when it is exactly `len` ASCII digits.
local function digits(text: string?, len: number): number?
	if text == nil or #text ~= len or not string.find(text, "^%d*$") then
		return nil
	end
	return tonumber(text)
end

-- A parsed ISO 8601 date or date-time, kept in the offset it was written in:
-- `{ year, month, day, hour, minute, second, millisecond, offset_minutes? }`
-- (`offset_minutes` nil for a local time, read as UTC).
local DateTime = {}
DateTime.__index = DateTime
M.DateTime = DateTime

local function split(text: string, sep: string): { string }
	local out = {}
	local start = 1
	while true do
		local at = string.find(text, sep, start, true)
		if not at then
			table.insert(out, string.sub(text, start))
			return out
		end
		table.insert(out, string.sub(text, start, at - 1))
		start = at + 1
	end
end

-- `YYYY-MM-DD`, optionally `THH:MM[:SS[.fff]]` and `Z` or `±HH:MM`. Impossible dates give nil.
function DateTime.parse(text: string)
	text = trim(text)
	local date, time = text, nil
	local cut = string.find(text, "[Tt ]")
	if cut then
		date, time = string.sub(text, 1, cut - 1), string.sub(text, cut + 1)
	end
	-- `splitn(3, '-')`: the third part keeps any further dashes.
	local d1 = string.find(date, "-", 1, true)
	if not d1 then
		return nil
	end
	local d2 = string.find(date, "-", d1 + 1, true)
	if not d2 then
		return nil
	end
	local year = digits(string.sub(date, 1, d1 - 1), 4)
	local month = digits(string.sub(date, d1 + 1, d2 - 1), 2)
	local day = digits(string.sub(date, d2 + 1), 2)
	if year == nil or month == nil or day == nil then
		return nil
	end
	if month < 1 or month > 12 or day == 0 or day > days_in_month(year, month) then
		return nil
	end
	local value = setmetatable({
		year = year,
		month = month,
		day = day,
		hour = 0,
		minute = 0,
		second = 0,
		millisecond = 0,
		offset_minutes = nil,
	}, DateTime)
	if time == nil then
		return value
	end
	local clock, offset
	local last = string.sub(time, -1)
	if last == "Z" or last == "z" then
		clock, offset = string.sub(time, 1, -2), 0
	else
		local position = nil
		for i = #time, 1, -1 do
			local c = string.sub(time, i, i)
			if c == "+" or c == "-" then
				position = i
				break
			end
		end
		if position then
			clock = string.sub(time, 1, position - 1)
			local zone = string.sub(time, position)
			local sign = if string.sub(zone, 1, 1) == "-" then -1 else 1
			local body = string.sub(zone, 2)
			local colon = string.find(body, ":", 1, true)
			local hs, ms = body, "00"
			if colon then
				hs, ms = string.sub(body, 1, colon - 1), string.sub(body, colon + 1)
			end
			local hours, minutes = digits(hs, 2), digits(ms, 2)
			if hours == nil or minutes == nil then
				return nil
			end
			offset = sign * (hours * 60 + minutes)
		else
			clock = time
		end
	end
	local fraction = nil
	local point = string.find(clock, ".", 1, true)
	if point then
		clock, fraction = string.sub(clock, 1, point - 1), string.sub(clock, point + 1)
	end
	local fields = split(clock, ":")
	local hour, minute = digits(fields[1], 2), digits(fields[2], 2)
	if hour == nil or minute == nil then
		return nil
	end
	local second = 0
	if fields[3] ~= nil then
		second = digits(fields[3], 2)
		if second == nil then
			return nil
		end
	end
	if fields[4] ~= nil or hour > 23 or minute > 59 or second > 59 then
		return nil
	end
	value.hour, value.minute, value.second = hour, minute, second
	if fraction ~= nil then
		if fraction == "" or not string.find(fraction, "^%d+$") then
			return nil
		end
		value.millisecond = tonumber(string.sub(fraction .. "000", 1, 3))
	end
	value.offset_minutes = offset
	return value
end

-- Days since 1970-01-01 of the written date (proleptic Gregorian).
function DateTime:days(): number
	return days_from_civil(self.year, self.month, self.day)
end

-- 0 = Monday.
function DateTime:weekday(): number
	return (self:days() + 3) % 7
end

-- `Date.prototype.toISOString()`: the UTC instant with milliseconds.
function DateTime:to_iso_utc(): string
	local minutes = self:days() * 1440 + self.hour * 60 + self.minute - (self.offset_minutes or 0)
	local days, minute_of_day = minutes // 1440, minutes % 1440
	local y, m, d = civil_from_days(days)
	return iso(y, m, d, minute_of_day // 60, minute_of_day % 60, self.second, self.millisecond)
end

local MONTHS = {
	"January",
	"February",
	"March",
	"April",
	"May",
	"June",
	"July",
	"August",
	"September",
	"October",
	"November",
	"December",
}
local DAYS = { "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday" }
local TOKENS = { "yyyy", "yy", "MMMM", "MMM", "MM", "M", "EEEE", "E", "dd", "d", "HH", "H", "hh", "h", "mm", "ss", "a" }

-- TR35 tokens `yyyy yy MMMM MMM MM M EEEE E dd d HH H hh h mm ss a`, in the
-- written offset; `ISO` gives the UTC instant. An unparseable or impossible
-- date formats as `""`.
local function format_date(args)
	local f = arg(args, "format")
	local format = if J.is_null(f) then "yyyy-MM-dd" else to_text(f)
	local date = DateTime.parse(to_text(arg(args, "value")))
	if date == nil then
		return ""
	end
	if format == "ISO" then
		return date:to_iso_utc()
	end
	local hour12 = if date.hour % 12 == 0 then 12 else date.hour % 12
	local month = MONTHS[date.month]
	local weekday = DAYS[date:weekday() + 1]
	local out = {}
	local i = 1
	while i <= #format do
		local token = nil
		for _, t in TOKENS do
			if string.sub(format, i, i + #t - 1) == t then
				token = t
				break
			end
		end
		if token == nil then
			-- Not a token: copied a byte at a time, which keeps any UTF-8 character whole.
			table.insert(out, string.sub(format, i, i))
			i += 1
			continue
		end
		local text
		if token == "yyyy" then
			text = tostring(date.year)
		elseif token == "yy" then
			text = string.format("%02d", date.year % 100)
		elseif token == "MMMM" then
			text = month
		elseif token == "MMM" then
			text = string.sub(month, 1, 3)
		elseif token == "MM" then
			text = string.format("%02d", date.month)
		elseif token == "M" then
			text = tostring(date.month)
		elseif token == "EEEE" then
			text = weekday
		elseif token == "E" then
			text = string.sub(weekday, 1, 3)
		elseif token == "dd" then
			text = string.format("%02d", date.day)
		elseif token == "d" then
			text = tostring(date.day)
		elseif token == "HH" then
			text = string.format("%02d", date.hour)
		elseif token == "H" then
			text = tostring(date.hour)
		elseif token == "hh" then
			text = string.format("%02d", hour12)
		elseif token == "h" then
			text = tostring(hour12)
		elseif token == "mm" then
			text = string.format("%02d", date.minute)
		elseif token == "ss" then
			text = string.format("%02d", date.second)
		else
			text = if date.hour < 12 then "AM" else "PM"
		end
		table.insert(out, text)
		i += #token
	end
	return table.concat(out)
end

-- Explicit `zero`/`one`/`two` win for 0, 1 and 2; otherwise the English plural
-- category (`one` for exactly 1), falling back to `other`.
local function pluralize(args)
	local value = to_number(arg(args, "value")) or 0
	local category
	if value == 0 and J.has(args, "zero") then
		category = "zero"
	elseif value == 1 and J.has(args, "one") then
		category = "one"
	elseif value == 2 and J.has(args, "two") then
		category = "two"
	elseif value == 1 then
		category = "one"
	else
		category = "other"
	end
	local text = args[category]
	if text == nil or J.is_null(text) then
		text = args.other
	end
	if text == nil then
		return ""
	end
	return to_text(text)
end

local function bool_list(args, name: string): { boolean }
	local values = arg(args, "values")
	if not (J.is_array(values) and #values >= 2) then
		expr_error(`{name} requires at least 2 values`)
	end
	local out = {}
	for i = 1, #values do
		out[i] = to_bool(values[i])
	end
	return out
end

local function and_(args)
	for _, v in bool_list(args, "and") do
		if not v then
			return false
		end
	end
	return true
end

local function or_(args)
	for _, v in bool_list(args, "or") do
		if v then
			return true
		end
	end
	return false
end

local function not_(args)
	return not to_bool(arg(args, "value"))
end

-- The URL `openUrl` may open: `http:`/`https:` (also `mailto:`, `tel:`), after
-- trimming; nil for a non-string or blank one. Other schemes raise an
-- expression error, so `javascript:` and `file:` never reach the platform.
function M.checked_url(url: any): string?
	if type(url) ~= "string" then
		return nil
	end
	url = trim(url)
	if url == "" then
		return nil
	end
	local colon = string.find(url, ":", 1, true)
	local scheme = if colon then string.lower(string.sub(url, 1, colon - 1)) else nil
	if (scheme == "http" or scheme == "https") and string.sub(url, colon + 1, colon + 2) == "//" then
		return url
	elseif scheme == "mailto" or scheme == "tel" then
		return url
	end
	expr_error(`Unsupported URL scheme in '{url}'`)
end

-- The registry --------------------------------------------------------------

local Functions = {}
Functions.__index = Functions

-- Adds or replaces a renderer function. The catalog must declare it for calls to run it.
function Functions:register(name: string, fn)
	self.by_name[name] = fn
end

function Functions:get(name: string)
	return self.by_name[name]
end

-- Whether `name` runs on the renderer (a registered function or one the evaluator implements).
function Functions:has(name: string): boolean
	return self.by_name[name] ~= nil or table.find(M.CONTEXT_FUNCTIONS, name) ~= nil
end

local BASIC = {
	{ "required", required },
	{ "regex", regex },
	{ "length", length },
	{ "numeric", numeric },
	{ "email", email },
	{ "formatNumber", format_number },
	{ "formatCurrency", format_currency },
	{ "formatDate", format_date },
	{ "pluralize", pluralize },
	{ "and", and_ },
	{ "or", or_ },
	{ "not", not_ },
}

-- A registry holding the Basic Catalog's functions.
function M.new()
	local functions = setmetatable({ by_name = {} }, Functions)
	for _, entry in BASIC do
		local fn = entry[2]
		functions:register(entry[1], function(args, _ctx)
			return fn(args)
		end)
	end
	return functions
end

return table.freeze(M)
