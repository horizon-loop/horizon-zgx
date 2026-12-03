--!nonstrict
-- A2UI DateTimeInput in its locale, for tests/a2ui_locale.test.luau:
-- horizon/a2ui/locale.luau's formatting and reading in a `results` state, and
-- a surface with a date, a time and a date-time input bound to `/d`, `/t` and
-- `/dt` (its data model in `model`). The `locale` state is the shared
-- `horizon.a2ui.locale` (empty: none, the app has no locale files: en-US).

local horizon = require("@horizon")
horizon.HzTheme.setup()
local a2ui = horizon.a2ui
local J = a2ui.json
local L = require("@horizon/a2ui/locale")

local KINDS = { "date", "time", "datetime" }
local ISO = { "2026-12-24", "14:30", "2026-12-24T14:30" }

-- Per tag: what each kind shows for ISO, reads back from what it shows, and
-- its placeholder; and a few typed entries.
local results = {}
for _, tag in { "en-US", "en-GB", "de-DE", "ro-RO", "en_US@rg=rozzzz", "de_DE@rg=uszzzz", "fi-FI", "ko-KR" } do
	local locale = L.for_tag(tag)
	local entry = { shown = {}, read = {}, placeholder = {} }
	for i, kind in KINDS do
		local shown = locale:format(kind, ISO[i])
		entry.shown[kind] = shown
		entry.read[kind] = shown and locale:parse(kind, shown)
		entry.placeholder[kind] = locale:placeholder(kind)
	end
	results[tag] = entry
end
local us, de = L.for_tag("en-US"), L.for_tag("de-DE")
results.typed = {
	us_date = us:parse("date", "3/4/2026"),
	us_time_pm = us:parse("time", "2:30 pm"),
	us_midnight = us:parse("time", "12:05 AM"),
	us_seconds = us:format("time", "09:05:30"),
	de_iso = de:parse("date", "2026-12-24"),
	de_two_digit_year = de:parse("date", "24.12.26") or "nil",
	de_impossible = de:parse("date", "31.02.2026") or "nil",
	de_words = de:parse("date", "morgen") or "nil",
	de_bad_hour = de:parse("time", "25:00") or "nil",
	us_bad_pm = us:parse("time", "13:00 PM") or "nil",
	not_a_date = us:format("date", "24.12.2026") or "nil",
}
ui.state("results", results)

local asked = ui.state("locale", "")
local pinned = ui.shared("horizon.a2ui.locale", "")
ui.effect(function()
	pinned:set(asked:get())
end)

local model = ui.state("model", {} :: { [string]: any })
local session = a2ui.session()
session:subscribe(function(id)
	local surface = session.processor:surface(id)
	model:set(if surface then J.to_plain(surface.data.root) else {})
end)
session:process([=[[
{"version":"1.0","createSurface":{"surfaceId":"when","catalogId":"https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json",
 "dataModel":{"d":"2026-12-24","t":"14:30","dt":"2026-12-24T14:30"}}},
{"version":"1.0","updateComponents":{"surfaceId":"when","components":[
 {"id":"root","component":"Column","children":["d","t","dt"]},
 {"id":"d","component":"DateTimeInput","label":"Day","enableDate":true,"value":{"@path":"/d"}},
 {"id":"t","component":"DateTimeInput","label":"Hour","enableTime":true,"value":{"@path":"/t"}},
 {"id":"dt","component":"DateTimeInput","label":"Moment","enableDate":true,"enableTime":true,"value":{"@path":"/dt"}}]}}
]]=])

return horizon.HzTheme {
	theme = "light",
	ui.column {
		w = 760,
		p = "$horizon.space.24",
		bg = "$horizon.color.surface",
		a2ui.HzA2uiSurface { session = session, surface = "when", w_full = true },
	},
}
