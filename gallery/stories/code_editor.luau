-- HzCodeEditor: horizon-ui's demo file (components/shell/fixtures.ts
-- DEMO_CODE_LINES: VCS markers on lines 8-10, a ghost suggestion on line
-- 12) with the caret on line 11 and a breakpoint on line 8
-- (DEMO_EDITOR_STATE). Web reference: tools/references/stories.tsx
-- `code-editor`.

local horizon = require("@horizon")
local syntax = require("@horizon/syntax")
local HzCodeEditor = horizon.HzCodeEditor

-- fixtures.ts DEMO_CODE.
local CODE = [[@Service
class InvoiceService(
    private val rates: RateTable,
    private val ledger: Ledger,
) {

    /** Converts and posts a single line item. */
    fun post(item: LineItem, currency: String): Receipt {
        val rate = rates.lookup(currency)
            ?: error("no rate for $currency")
        val amount = item.minor * rate.factor
        return ledger.record(amount, currency)
    }

    companion object {
        // hard ceiling, see billing RFC-114
        const val MAX_MINOR = 50_000_00
    }
}]]

local function demo_lines(): { any }
	local lines = {}
	for i, line in syntax.highlight(CODE, "kotlin") do
		lines[i] = {
			tokens = line.tokens,
			marker = if i == 8 or i == 9 then "modified" elseif i == 10 then "added" else nil,
		}
	end
	table.insert(lines, 12, { tokens = {}, ghost = "        require(amount <= MAX_MINOR)" })
	return lines
end

return {
	{
		id = "code-editor",
		component = "HzCodeEditor",
		w = 640,
		h = 420,
		bg = "$horizon.color.surface",
		build = function(): Node
			return HzCodeEditor {
				lines = demo_lines(),
				caret_line = 11,
				default_breakpoints = { 8 },
			}
		end,
	},
}
