--!nonstrict
-- Dates and times as Chromium shows them in `<input type="date">`, `"time"`
-- and `"datetime-local"`, which the web renderer's DateTimeInput is
-- (horizon-gpui's horizon-a2ui `locale.rs`, the same table): the locale's
-- short patterns (Foundation's `NSDateFormatter` short styles, which
-- Chromium's `LocaleMac` reads), every number zero-padded and the year in
-- full (Blink's date-time edit fields): `24.12.2026` in de-DE,
-- `12/24/2026, 02:30 PM` in en-US. The data model keeps ISO 8601; `parse`
-- reads the shown form or ISO back.
--
-- The locale (`tag()`) is the shared `horizon.a2ui.locale` when the host sets
-- it (`ui.shared`: a host's Rust gives the system's locale, as the
-- screenshot harness pins de-DE), else the app's when it has locale files
-- (`ui.i18n`): the one it asked for (`ui.locale:set`), else the one it shows
-- (its files matched against the system's preferred languages, as Chromium
-- matches its UI language), else en-US. zgx gives scripts no other reading of
-- the system's locale.

local F = require("@self/functions")

local M = {}

export type Kind = "date" | "time" | "datetime"

-- The input `enableDate` / `enableTime` ask for (neither: a date).
function M.kind(enable_date: boolean, enable_time: boolean): Kind
	if enable_date and enable_time then
		return "datetime"
	elseif enable_time then
		return "time"
	end
	return "date"
end

-- One locale's short patterns (TR35), as macOS 15's `NSDateFormatter` gives
-- them: `glue` joins a date (`{1}`) and a time (`{0}`); `am` and `pm` are its
-- day periods. A language's first row is the one its bare tag takes (`de` is
-- `de-DE`), a region's first the one its region settings take (`rg=ch` is
-- `de-CH`). The first row is the fallback.
local ROWS = {
	{ "en-US", "M/d/yy", "h:mm a", "{1}, {0}", "AM", "PM" },
	{ "en-GB", "dd/MM/y", "HH:mm", "{1}, {0}", "am", "pm" },
	{ "en-CA", "y-MM-dd", "h:mm a", "{1}, {0}", "AM", "PM" },
	{ "en-AU", "d/M/y", "h:mm a", "{1}, {0}", "am", "pm" },
	{ "en-IN", "dd/MM/yy", "h:mm a", "{1}, {0}", "AM", "PM" },
	{ "en-IE", "dd/MM/y", "HH:mm", "{1}, {0}", "a.m.", "p.m." },
	{ "en-NZ", "dd/MM/y", "h:mm a", "{1}, {0}", "AM", "PM" },
	{ "en-ZA", "y/MM/dd", "HH:mm", "{1}, {0}", "AM", "PM" },
	{ "de-DE", "dd.MM.yy", "HH:mm", "{1}, {0}", "AM", "PM" },
	{ "de-CH", "dd.MM.yy", "HH:mm", "{1}, {0}", "AM", "PM" },
	{ "de-AT", "dd.MM.yy", "HH:mm", "{1}, {0}", "AM", "PM" },
	{ "fr-FR", "dd/MM/y", "HH:mm", "{1} {0}", "AM", "PM" },
	{ "fr-CA", "y-MM-dd", "HH:mm", "{1} {0}", "a.m.", "p.m." },
	{ "fr-CH", "dd.MM.yy", "HH:mm", "{1} {0}", "AM", "PM" },
	{ "nl-NL", "dd-MM-y", "HH:mm", "{1}, {0}", "AM", "PM" },
	{ "nl-BE", "d/MM/y", "HH:mm", "{1}, {0}", "AM", "PM" },
	{ "fr-BE", "d/MM/yy", "HH:mm", "{1} {0}", "AM", "PM" },
	{ "it-IT", "dd/MM/yy", "HH:mm", "{1}, {0}", "AM", "PM" },
	{ "it-CH", "dd.MM.yy", "HH:mm", "{1}, {0}", "AM", "PM" },
	{ "es-ES", "d/M/yy", "H:mm", "{1}, {0}", "a.\u{a0}m.", "p.\u{a0}m." },
	{ "es-MX", "dd/MM/yy", "h:mm a", "{1}, {0}", "a.m.", "p.m." },
	{ "es-US", "M/d/yy", "h:mm a", "{1}, {0}", "a.m.", "p.m." },
	{ "pt-BR", "dd/MM/y", "HH:mm", "{1}, {0}", "AM", "PM" },
	{ "pt-PT", "dd/MM/yy", "HH:mm", "{1}, {0}", "AM", "PM" },
	{ "ro-RO", "dd.MM.y", "HH:mm", "{1}, {0}", "a.m.", "p.m." },
	{ "pl-PL", "d.MM.y", "HH:mm", "{1}, {0}", "AM", "PM" },
	{ "cs-CZ", "dd.MM.y", "H:mm", "{1} {0}", "dop.", "odp." },
	{ "sk-SK", "d.M.y", "H:mm", "{1} {0}", "AM", "PM" },
	{ "hu-HU", "y. MM. dd.", "H:mm", "{1} {0}", "de.", "du." },
	{ "sl-SI", "d. M. yy", "HH:mm", "{1}, {0}", "dop.", "pop." },
	{ "hr-HR", "dd.MM.y.", "HH:mm", "{1} {0}", "AM", "PM" },
	{ "sr-RS", "d. M. y.", "HH:mm", "{1} {0}", "AM", "PM" },
	{ "bg-BG", "d.MM.yy 'г'.", "H:mm", "{1}, {0}", "AM", "PM" },
	{ "sv-SE", "y-MM-dd", "HH:mm", "{1} {0}", "fm", "em" },
	{ "da-DK", "dd.MM.y", "HH.mm", "{1}, {0}", "AM", "PM" },
	{ "nb-NO", "dd.MM.y", "HH:mm", "{1}, {0}", "am", "pm" },
	{ "fi-FI", "d.M.y", "H.mm", "{1} 'klo' {0}", "ap.", "ip." },
	{ "et-EE", "dd.MM.yy", "HH:mm", "{1}, {0}", "AM", "PM" },
	{ "lv-LV", "dd.MM.yy", "HH:mm", "{1} {0}", "priekšp.", "pēcp." },
	{ "lt-LT", "y-MM-dd", "HH:mm", "{1} {0}", "priešpiet", "popiet" },
	{ "el-GR", "d/M/yy", "h:mm a", "{1}, {0}", "πμ", "μμ" },
	{ "tr-TR", "d.MM.y", "HH:mm", "{1} {0}", "ÖÖ", "ÖS" },
	{ "ru-RU", "dd.MM.y", "HH:mm", "{1}, {0}", "AM", "PM" },
	{ "uk-UA", "dd.MM.yy", "HH:mm", "{1}, {0}", "дп", "пп" },
	{ "he-IL", "d.M.y", "H:mm", "{1}, {0}", "לפ׳", "אח׳" },
	{ "ja-JP", "y/MM/dd", "H:mm", "{1} {0}", "午前", "午後" },
	{ "zh-CN", "y/M/d", "HH:mm", "{1} {0}", "上午", "下午" },
	{ "ko-KR", "y. M. d.", "a h:mm", "{1} {0}", "오전", "오후" },
	{ "id-ID", "dd/MM/yy", "HH.mm", "{1}, {0}", "AM", "PM" },
	{ "vi-VN", "d/M/yy", "HH:mm", "{0} {1}", "SA", "CH" },
}

local function language_of(row): string
	return (string.match(row[1], "^(%a+)"))
end

local function region_of(row): string
	return (string.match(row[1], "(%a+)$"))
end

-- `rozzzz` is `RO`.
local function rg_region(value: string): string?
	local region = string.match(value, "^(%a%a)")
	return region and string.upper(region)
end

-- The language, region and region settings (`rg`: Apple's `@rg=rozzzz`,
-- BCP 47's `-u-rg-rozzzz`) a locale name gives.
local function parse_tag(text: string): (string, string?, string?)
	text = F.to_text(text)
	local base, keywords = string.match(text, "^%s*([^@]*)@?(.-)%s*$")
	base = string.match(base or "", "^([^%.]*)") or ""
	local subtags = {}
	for subtag in string.gmatch(base, "[^%-_]+") do
		table.insert(subtags, subtag)
	end
	local language = string.lower(subtags[1] or "")
	local region, format_region = nil, nil
	-- After a singleton (`u`, `x`): extensions, where only `u`'s `rg` counts.
	local extension, rg = nil, false
	for i = 2, #subtags do
		local subtag = subtags[i]
		if #subtag == 1 then
			extension = string.lower(subtag) == "u"
		elseif extension == true then
			if rg then
				format_region, rg = rg_region(subtag), false
			else
				rg = string.lower(subtag) == "rg"
			end
		elseif extension == nil and region == nil then
			if string.find(subtag, "^%a%a$") or string.find(subtag, "^%d%d%d$") then
				region = string.upper(subtag)
			end
		end
	end
	for keyword in string.gmatch(keywords or "", "[^;]+") do
		local key, value = string.match(keyword, "^%s*(%w+)%s*=%s*(.-)%s*$")
		if key and string.lower(key) == "rg" then
			format_region = rg_region(value)
		end
	end
	return language, region, format_region
end

local Locale = {}
Locale.__index = Locale

-- `tag`'s patterns: BCP 47 (`de-DE`, `en-US-u-rg-rozzzz`) or POSIX/Apple
-- (`de_DE.UTF-8`, `en_US@rg=rozzzz`). The date and time patterns follow the
-- region (its region settings, else the tag's own region when the table has
-- no row for the pair, as `en-RO` formats as Romania does on macOS); the glue
-- and day periods the language. An unknown language is en-US's.
function M.for_tag(tag: string)
	local language, region, format_region = parse_tag(tag)
	local by_language, exact = nil, nil
	for _, row in ROWS do
		if language_of(row) == language then
			by_language = by_language or row
			if region ~= nil and region_of(row) == region then
				exact = row
				break
			end
		end
	end
	local speaker = exact or by_language or ROWS[1]
	local wanted = format_region or (if exact == nil then region else nil)
	local formats = speaker
	if wanted ~= nil then
		for _, row in ROWS do
			if region_of(row) == wanted then
				formats = row
				break
			end
		end
	end
	return setmetatable({
		date = formats[2],
		time = formats[3],
		glue = speaker[4],
		am = speaker[5],
		pm = speaker[6],
	}, Locale)
end

-- The locale tag dates and times show in (tracked).
function M.tag(): string
	local pinned = ui.shared("horizon.a2ui.locale", ""):get()
	if pinned ~= "" then
		return pinned
	end
	-- `ui.locale` raises until the app loads locale files.
	local ok, tag = pcall(function()
		return ui.locale:get() or ui.locale.current
	end)
	return if ok and tag then tag else "en-US"
end

-- TR35 pattern letters as fields (a run of one letter is one field; letters a
-- short date or time does not use are dropped), quoted text (`'klo'`, `''` a
-- quote) and other characters as text: `{ field = "year" }` or `{ text = "." }`.
local FIELDS = {
	y = "year",
	Y = "year",
	u = "year",
	M = "month",
	L = "month",
	d = "day",
	H = "hour24",
	k = "hour24",
	h = "hour12",
	K = "hour12",
	m = "minute",
	s = "second",
	a = "period",
	b = "period",
	B = "period",
}

local function tokens(pattern: string)
	local out = {}
	local function push(text: string)
		local last = out[#out]
		if last and last.text then
			last.text ..= text
		else
			table.insert(out, { text = text })
		end
	end
	local i, n = 1, #pattern
	while i <= n do
		local c = string.sub(pattern, i, i)
		if c == "'" then
			if string.sub(pattern, i + 1, i + 1) == "'" then
				push("'")
				i += 2
			else
				i += 1
				while i <= n do
					local q = string.sub(pattern, i, i)
					if q ~= "'" then
						push(q)
						i += 1
					elseif string.sub(pattern, i + 1, i + 1) == "'" then
						push("'")
						i += 2
					else
						i += 1
						break
					end
				end
			end
		elseif string.find(c, "^%a$") then
			local j = i
			while string.sub(pattern, j + 1, j + 1) == c do
				j += 1
			end
			if FIELDS[c] then
				table.insert(out, { field = FIELDS[c] })
			end
			i = j + 1
		else
			push(c)
			i += 1
		end
	end
	return out
end

function Locale:pattern(kind: Kind): string
	if kind == "date" then
		return self.date
	elseif kind == "time" then
		return self.time
	end
	local glue = string.gsub(self.glue, "{1}", function()
		return self.date
	end)
	return (string.gsub(glue, "{0}", function()
		return self.time
	end))
end

-- The pattern's tokens; with `seconds`, a seconds field after the minutes, set
-- off as the minutes are from the hours (Chromium's medium time).
function Locale:tokens(kind: Kind, seconds: boolean?)
	local list = tokens(self:pattern(kind))
	if seconds then
		for i, token in list do
			if token.field == "minute" then
				local before = list[i - 1]
				local separator = if before and before.text then before.text else ":"
				table.insert(list, i + 1, { text = separator })
				table.insert(list, i + 2, { field = "second" })
				break
			end
		end
	end
	return list
end

-- A local moment, as the inputs hold it: `{ year, month, day, hour, minute,
-- second }` from the HTML input's value format for `kind` (`YYYY-MM-DD`,
-- `HH:MM[:SS[.fff]]`, both joined by `T` or a space; no offset), or nil.
local function moment(kind: Kind, text: string)
	local function clock(time: string)
		if not string.find(time, "^[%d:%.]+$") then
			return nil
		end
		return F.DateTime.parse("1970-01-01T" .. time)
	end
	local function date(day: string)
		if #day ~= 10 then
			return nil
		end
		return F.DateTime.parse(day)
	end
	local day, time
	if kind == "date" then
		day = date(text)
	elseif kind == "time" then
		time = clock(text)
		day = time
	else
		local d, t = string.match(text, "^(.-)[Tt ](.*)$")
		if d == nil then
			return nil
		end
		day, time = date(d), clock(t)
		if time == nil then
			return nil
		end
	end
	if day == nil or (kind ~= "date" and time == nil) then
		return nil
	end
	return {
		year = day.year,
		month = day.month,
		day = day.day,
		hour = if time then time.hour else 0,
		minute = if time then time.minute else 0,
		second = if time then time.second else 0,
	}
end

local function to_iso(m, kind: Kind): string
	local date = string.format("%04d-%02d-%02d", m.year, m.month, m.day)
	local time = string.format("%02d:%02d", m.hour, m.minute)
	if m.second ~= 0 then
		time ..= string.format(":%02d", m.second)
	end
	if kind == "date" then
		return date
	elseif kind == "time" then
		return time
	end
	return date .. "T" .. time
end

-- `iso` (`2026-12-24`, `14:30`, `2026-12-24T14:30`, seconds optional) as the
-- input shows it; nil when it is not a moment of that kind. Seconds show when
-- they are not zero.
function Locale:format(kind: Kind, iso: string): string?
	local m = moment(kind, iso)
	if m == nil then
		return nil
	end
	local out = {}
	for _, token in self:tokens(kind, m.second ~= 0) do
		local f = token.field
		if token.text then
			table.insert(out, token.text)
		elseif f == "year" then
			table.insert(out, string.format("%04d", m.year))
		elseif f == "month" then
			table.insert(out, string.format("%02d", m.month))
		elseif f == "day" then
			table.insert(out, string.format("%02d", m.day))
		elseif f == "hour24" then
			table.insert(out, string.format("%02d", m.hour))
		elseif f == "hour12" then
			local h = m.hour % 12
			table.insert(out, string.format("%02d", if h == 0 then 12 else h))
		elseif f == "minute" then
			table.insert(out, string.format("%02d", m.minute))
		elseif f == "second" then
			table.insert(out, string.format("%02d", m.second))
		elseif f == "period" then
			table.insert(out, if m.hour < 12 then self.am else self.pm)
		end
	end
	return table.concat(out)
end

-- Removes the first plain `needle` from `text`, leaving a space.
local function cut(text: string, needle: string): (string, boolean)
	local at = string.find(text, needle, 1, true)
	if at == nil then
		return text, false
	end
	return string.sub(text, 1, at - 1) .. " " .. string.sub(text, at + #needle), true
end

-- The shown form back into a moment: any separators, numbers in the pattern's
-- order, 1-2 digits but a 4-digit year, the day period in any case or left
-- out for a 24-hour time.
function Locale:read(kind: Kind, text: string)
	local list = self:tokens(kind)
	local rest = string.lower(text)
	local pm = nil
	local fields = {}
	for _, token in list do
		if token.field == "period" then
			for _, entry in { { self.pm, true }, { self.am, false } } do
				local found
				rest, found = cut(rest, string.lower(entry[1]))
				if found then
					pm = entry[2]
					break
				end
			end
		elseif token.field then
			table.insert(fields, token.field)
		else
			-- A pattern's words (`klo`, `г`) are separators too.
			for word in string.gmatch(token.text, "[^%s%p%d]+") do
				rest = cut(rest, string.lower(word))
			end
		end
	end
	if string.find(rest, "[^%s%p%d]") then
		return nil
	end
	local numbers = {}
	for run in string.gmatch(rest, "%d+") do
		table.insert(numbers, run)
	end
	if kind ~= "date" and #numbers == #fields + 1 then
		table.insert(fields, "second")
	end
	if #numbers ~= #fields then
		return nil
	end
	local m = { year = 1970, month = 1, day = 1, hour = 0, minute = 0, second = 0 }
	for i, field in fields do
		local number = numbers[i]
		if (field == "year" and #number ~= 4) or (field ~= "year" and #number > 2) then
			return nil
		end
		local value = tonumber(number)
		if field == "hour12" then
			if pm ~= nil then
				if value < 1 or value > 12 then
					return nil
				end
				value = value % 12 + (if pm then 12 else 0)
			end
			m.hour = value
		elseif field == "hour24" then
			m.hour = value
		else
			m[field] = value
		end
	end
	-- Range and calendar checks: through ISO.
	return moment(kind, to_iso(m, kind))
end

-- What the user typed as the data model's ISO 8601 (`2026-12-24`, `14:30`,
-- `2026-12-24T14:30`): the shown form or ISO; nil when it is neither.
function Locale:parse(kind: Kind, text: string): string?
	text = string.match(text, "^%s*(.-)%s*$")
	local m = moment(kind, text) or self:read(kind, text)
	return m and to_iso(m, kind)
end

-- The empty input's text, as Chromium's: `dd.mm.yyyy`, `--:-- --`.
function Locale:placeholder(kind: Kind): string
	local period = math.max(utf8.len(self.am) or #self.am, utf8.len(self.pm) or #self.pm)
	local out = {}
	for _, token in self:tokens(kind) do
		local f = token.field
		if token.text then
			table.insert(out, token.text)
		elseif f == "year" then
			table.insert(out, "yyyy")
		elseif f == "month" then
			table.insert(out, "mm")
		elseif f == "day" then
			table.insert(out, "dd")
		elseif f == "period" then
			table.insert(out, string.rep("-", period))
		else
			table.insert(out, "--")
		end
	end
	return table.concat(out)
end

return table.freeze(M)
