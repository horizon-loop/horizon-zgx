-- A2UI DateTimeInput in the app's locale (horizon/a2ui/locale.luau): Chromium's
-- `<input type="date">`, `"time"` and `"datetime-local"` text for 2026-12-24
-- 14:30 in four locales (de-DE and ro-RO as Chromium shows them with
-- `--lang`; en-US and en-GB from macOS's short patterns, which Chromium
-- follows), read back to ISO, and the field writing ISO whatever the user
-- types (tests/fixtures/a2ui_locale.luau).

local FIXTURE = "tests/fixtures/a2ui_locale.luau"

test("a2ui locale: moments show as Chromium's inputs show them", function()
	local app = mount(FIXTURE)
	local results = app:state("results")
	local expected = {
		["en-US"] = { "12/24/2026", "02:30 PM", "12/24/2026, 02:30 PM" },
		["en-GB"] = { "24/12/2026", "14:30", "24/12/2026, 14:30" },
		["de-DE"] = { "24.12.2026", "14:30", "24.12.2026, 14:30" },
		["ro-RO"] = { "24.12.2026", "14:30", "24.12.2026, 14:30" },
		-- Region settings take the patterns, the language the glue and day periods.
		["en_US@rg=rozzzz"] = { "24.12.2026", "14:30", "24.12.2026, 14:30" },
		["de_DE@rg=uszzzz"] = { "12/24/2026", "02:30 PM", "12/24/2026, 02:30 PM" },
		["fi-FI"] = { "24.12.2026", "14.30", "24.12.2026 klo 14.30" },
		["ko-KR"] = { "2026. 12. 24.", "오후 02:30", "2026. 12. 24. 오후 02:30" },
	}
	local iso = { "2026-12-24", "14:30", "2026-12-24T14:30" }
	for tag, shown in expected do
		for i, kind in { "date", "time", "datetime" } do
			expect(`{tag} {kind}: {results[tag].shown[kind]}`).to_be(`{tag} {kind}: {shown[i]}`)
			expect(`{tag} {kind}: {results[tag].read[kind]}`).to_be(`{tag} {kind}: {iso[i]}`)
		end
	end
	expect(results["en-US"].placeholder.date).to_be("mm/dd/yyyy")
	expect(results["en-US"].placeholder.datetime).to_be("mm/dd/yyyy, --:-- --")
	expect(results["en-GB"].placeholder.date).to_be("dd/mm/yyyy")
	expect(results["de-DE"].placeholder.datetime).to_be("dd.mm.yyyy, --:--")
	expect(results["ro-RO"].placeholder.time).to_be("--:--")
	local typed = results.typed
	expect(typed.us_date).to_be("2026-03-04")
	expect(typed.us_time_pm).to_be("14:30")
	expect(typed.us_midnight).to_be("00:05")
	expect(typed.us_seconds).to_be("09:05:30 AM")
	expect(typed.de_iso).to_be("2026-12-24")
	for _, rejected in { "de_two_digit_year", "de_impossible", "de_words", "de_bad_hour", "us_bad_pm", "not_a_date" } do
		expect(`{rejected}: {typed[rejected]}`).to_be(`{rejected}: nil`)
	end
end)

test("a2ui locale: the field shows the locale's form and writes ISO", function()
	local app = mount(FIXTURE)
	app:frames(2)
	expect(app:text('role:textbox "Day"')).to_be("12/24/2026")
	expect(app:text('role:textbox "Hour"')).to_be("02:30 PM")
	expect(app:text('role:textbox "Moment"')).to_be("12/24/2026, 02:30 PM")
	app:set_state("locale", "de-DE")
	app:frames(3)
	expect(app:text('role:textbox "Day"')).to_be("24.12.2026")
	expect(app:text('role:textbox "Moment"')).to_be("24.12.2026, 14:30")
	app:fill('role:textbox "Day"', "25.12.2026")
	app:frames(3)
	expect(app:state("model").d).to_be("2026-12-25")
	app:fill('role:textbox "Hour"', "09:05")
	app:fill('role:textbox "Moment"', "2026-12-31T23:59")
	app:frames(3)
	expect(app:state("model").t).to_be("09:05")
	expect(app:state("model").dt).to_be("2026-12-31T23:59")
	-- What is no moment stays in the field and out of the data model.
	app:type('role:textbox "Day"', "1")
	app:frames(3)
	expect(app:text('role:textbox "Day"')).to_be("25.12.20261")
	expect(app:state("model").d).to_be("2026-12-25")
	app:fill('role:textbox "Day"', "")
	app:frames(3)
	expect(app:state("model").d).to_be("")
end)
