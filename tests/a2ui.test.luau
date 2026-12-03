-- A2UI 1.0 conformance (horizon/a2ui, the protocol core): the A2UI project's
-- shared suites, the Basic Catalog's example streams, the specification's
-- contact form and HorizonUI's fixtures, replayed by
-- tests/fixtures/a2ui_conformance.luau. Every case passes or is skipped with
-- a reason; a skip that names no case fails. The counts are printed.

test("a2ui conformance suites", function()
	local app = mount("tests/fixtures/a2ui_conformance.luau")
	local results = app:state("results")
	local passed, skipped, failed = 0, 0, 0
	for _, suite in results do
		passed += suite.passed
		skipped += #suite.skipped
		failed += #suite.failed
		print(`{suite.suite}: {suite.passed} passed, {#suite.skipped} skipped, {#suite.failed} failed`)
		for _, line in suite.failed do
			print(`  FAILED {line}`)
		end
	end
	print(`a2ui conformance: {passed} passed, {skipped} skipped, {failed} failed`)
	expect(failed).to_be(0)
	expect(passed > 0).to_be(true)
end)
