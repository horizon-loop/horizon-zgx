-- A2UI sessions across reloads (tests/fixtures/a2ui_persist.luau): an edit
-- survives a reload, a reload sends no call or error again and draws once,
-- calls made before it still settle, a hash mismatch or a short replay drops
-- the journal, the journal's cap, no id keeps nothing.

test("a2ui: sessions keep the user's edits across reloads", function()
	local app = mount("tests/fixtures/a2ui_persist.luau")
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
	expect(#names).to_be(17)
	for _, name in names do
		expect(results[name]).to_be(true)
	end
end)
