-- The run widget's run: `./build test --only InvoiceServiceTest`, played
-- into the console a line at a time from what the buffers hold now (a
-- compile error while InvoiceService still reads `rates[…]`; the
-- missing-rate test failing until post() throws). The problems follow the
-- buffers and the last run. Timers live in one effect, only while running.

local S = require("./state")

local R = {}

export type Line = { text: string, tone: string?, is_prompt: boolean? }

-- What the last run found failing: `{ { test, message } }`.
R.failures = ui.state("run.failures", {} :: { { test: string, message: string } })
-- The lines still to print.
local queue = ui.state("run.queue", {} :: { Line })

-- 1-based line of the first occurrence of `needle` in `text`, or nil.
local function line_of(text: string, needle: string): number?
	local at = string.find(text, needle, 1, true)
	if not at then
		return nil
	end
	local n = 1
	for _ in string.gmatch(string.sub(text, 1, at - 1), "\n") do
		n += 1
	end
	return n
end
R.line_of = line_of

-- Whether `post()` turns a missing rate into MissingRateException.
local function throws(service: string): boolean
	return string.find(service, "?: throw MissingRateException", 1, true) ~= nil
end

-- The console lines a run prints, and its failures.
function R.plan(): ({ Line }, { { test: string, message: string } })
	local service = S.buffers.invoice:peek()
	local tests = S.buffers.test:peek()
	local out: { Line } = {
		{ text = "./build test --only InvoiceServiceTest", is_prompt = true },
		{ text = "Compiling 14 sources", tone = "muted" },
	}
	local unresolved = line_of(service, "rates[")
	if unresolved then
		table.insert(out, { text = `e: InvoiceService.kt:{unresolved}: Unresolved reference: rates`, tone = "danger" })
		table.insert(out, { text = "BUILD FAILED in 1.2s", tone = "danger" })
		return out, { { test = "compile", message = "Unresolved reference: rates" } }
	end
	local checks = {
		{ name = "posts a converted line item", ms = 42 },
		{ name = "refund reverses the ledger entry", ms = 11 },
		{ name = "rounds half up", ms = 18 },
	}
	local failures = {}
	if string.find(tests, "missing rate throws", 1, true) then
		table.insert(checks, { name = "missing rate throws MissingRateException", ms = 9, fails = not throws(service) })
	end
	for _, c in checks do
		if c.fails then
			table.insert(out, { text = `✗ InvoiceServiceTest › {c.name}`, tone = "danger" })
			table.insert(out, { text = "    expected MissingRateException, but nothing was thrown", tone = "danger" })
			table.insert(out, { text = "    at InvoiceService.post (InvoiceService.kt:5)", tone = "muted" })
			table.insert(failures, { test = c.name, message = "Expected MissingRateException, but nothing was thrown" })
		else
			table.insert(out, { text = `✓ InvoiceServiceTest › {c.name}  ({c.ms} ms)`, tone = "success" })
		end
	end
	local failed = #failures
	table.insert(out, {
		text = `{#checks} checks · {#checks - failed} ok` .. (if failed > 0 then ` · {failed} failed` else ""),
		tone = if failed > 0 then "danger" else "info",
	})
	return out, failures
end

-- Starts a run (a rerun while running starts over).
function R.start()
	local lines, failures = R.plan()
	ui.batch(function()
		S.terminal:push({ text = "", tone = "muted" })
		queue:set(lines)
		R.failures:set(failures)
		S.run_status:set("running")
		-- The console shows the run.
		S.tool_windows:set_key("bottom_open", true)
		S.tool_windows:set_key("bottom_tool", "console")
	end)
end

function R.stop()
	ui.batch(function()
		queue:set({})
		S.terminal:push({ text = "^C  stopped", tone = "warning" })
		S.run_status:set("idle")
	end)
end

-- hz-literal: the pace a build prints at (a demo's, no token).
local STEP_MS = 180

ui.effect(function()
	local pending = queue:get()
	if #pending == 0 then
		return
	end
	ui.after(STEP_MS, function()
		ui.batch(function()
			S.terminal:push(pending[1])
			queue:remove(1)
			if #pending == 1 then
				S.run_status:set("idle")
			end
		end)
	end)
end)

-- The problems the buffers and the last run show.
R.problems = ui.computed(function(): { any }
	local service = S.buffers.invoice:get()
	local out = {}
	local unresolved = line_of(service, "rates[")
	if unresolved then
		table.insert(out, {
			id = "p-rates",
			severity = "error",
			message = "Unresolved reference: rates",
			file = "InvoiceService.kt",
			line = unresolved,
			source = "compiler",
		})
	end
	local lookup = line_of(service, "rateTable.lookup(invoice.currency)")
	if lookup and not throws(service) then
		table.insert(out, {
			id = "p-null",
			severity = "warning",
			message = "Result of rateTable.lookup() may be null",
			file = "InvoiceService.kt",
			line = lookup,
			source = "compiler",
			quick_fix = "Throw MissingRateException",
		})
	end
	for i, f in R.failures:get() do
		if f.test ~= "compile" then
			table.insert(out, {
				id = `p-test-{i}`,
				severity = "error",
				message = f.message,
				file = "InvoiceServiceTest.kt",
				line = line_of(S.buffers.test:get(), f.test) or 1,
				source = "test",
			})
		end
	end
	local refund = line_of(service, "fun refund(receipt: Receipt)")
	if refund then
		table.insert(out, {
			id = "p-value",
			severity = "info",
			message = "Parameter 'receipt' could be a value class",
			file = "InvoiceService.kt",
			line = refund,
			source = "lint",
		})
	end
	return out
end)

-- The warning's quick fix: throw on a missing rate.
function R.quick_fix(problem: { id: string })
	if problem.id ~= "p-null" then
		return
	end
	local service = S.buffers.invoice:peek()
	local needle = "rateTable.lookup(invoice.currency)"
	local at, stop = string.find(service, needle, 1, true)
	if at and stop then
		S.buffers.invoice:set(
			string.sub(service, 1, stop) .. "\n            ?: throw MissingRateException(invoice.currency)" .. string.sub(service, stop + 1)
		)
	end
end

return R
