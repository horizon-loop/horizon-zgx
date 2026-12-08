-- OpenUI Lang conformance (horizon/openui, the parser and runtime): OpenUI's
-- spec 1.0 program cases and their interaction cases, and HorizonUI's
-- fixtures whole and streamed, replayed by tests/fixtures/openui_conformance.luau.
-- Every case passes; a known failure that passes or names no case fails.
-- The counts are printed.

local COUNTS = {
	pin = 1,
	["spec-1.0"] = 59,
	["spec-1.0 interactions"] = 12,
	fixtures = 36,
}

test("openui conformance suites", function()
	local app = mount("tests/fixtures/openui_conformance.luau")
	local results = app:state("results")
	local failed = 0
	for _, suite in results do
		print(`openui {suite.suite}: {suite.passed}/{suite.total} cases pass`)
		for _, line in suite.failed do
			print(`  FAILED {line}`)
		end
		failed += #suite.failed
		expect(`{suite.suite}: {suite.total}`).to_be(`{suite.suite}: {COUNTS[suite.suite]}`)
		expect(`{suite.suite}: {suite.passed}`).to_be(`{suite.suite}: {suite.total}`)
	end
	expect(#results).to_be(4)
	expect(failed).to_be(0)
end)
