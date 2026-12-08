-- OpenUI sessions (tests/fixtures/openui_session.luau): the user's edits
-- survive a reload for a session with an `id`, a saved state restores,
-- errors are reported once (not again after a reload), and queries and
-- mutations run through the app's tools.

test("openui: sessions keep edits across reloads and call the app's tools", function()
	local app = mount("tests/fixtures/openui_session.luau")
	local results = app:state("results")
	local names = {}
	for name in results do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		if results[name] ~= true then
			print(`FAILED {name}: {results[name]}`)
		end
	end
	expect(#names).to_be(7)
	for _, name in names do
		expect(`{name}: {tostring(results[name])}`).to_be(`{name}: true`)
	end
end)
