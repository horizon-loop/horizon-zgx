-- The per-chunk cost of a streamed OpenUI reply (tests/fixtures/openui_stream.luau):
-- the largest HorizonUI fixture streamed one token per chunk. The budget is
-- one frame at 60 Hz: a chunk's parse must take less, or a streamed reply
-- drops frames (the plan's step r4-perf; a breach blocks the release).
-- Prints the parse time per chunk and a session's whole update (parse,
-- evaluation, snapshot) per chunk: median, 95th percentile and worst of three runs.

local BUDGET_MS = 1000 / 60

local function stats(times: { number }): (number, number, number)
	local sorted = table.clone(times)
	table.sort(sorted)
	local function at(q: number): number
		return sorted[math.max(1, math.ceil(q * #sorted))]
	end
	return at(0.5), at(0.95), sorted[#sorted]
end

local function fmt(n: number): string
	return string.format("%.3f", n)
end

test("openui stream: a chunk parses within a frame", function()
	local app = mount("tests/fixtures/openui_stream.luau")
	local s = app:state("stream")
	print(`openui stream: {s.fixture}, {s.bytes} bytes, {s.chunks} chunks, budget {fmt(BUDGET_MS)} ms a chunk`)
	local worst_parse = 0
	for i, run in s.runs do
		local p50, p95, pmax = stats(run.parse)
		local u50, u95, umax = stats(run.update)
		local total = 0
		for _, t in run.parse do
			total += t
		end
		print(
			`  run {i}: parse p50 {fmt(p50)} p95 {fmt(p95)} max {fmt(pmax)} ms (total {fmt(total)} ms); `
				.. `session update p50 {fmt(u50)} p95 {fmt(u95)} max {fmt(umax)} ms; end of stream {fmt(run.finish)} ms`
		)
		worst_parse = math.max(worst_parse, pmax)
		expect(run.nodes).to_be(true)
	end
	expect(s.chunks > 500).to_be(true)
	expect(worst_parse < BUDGET_MS).to_be(true)
end)
