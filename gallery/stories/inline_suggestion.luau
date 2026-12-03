-- HzInlineSuggestion: the web component's demo (ai/fixtures.ts
-- DEMO_INLINE_BEFORE, DEMO_INLINE_SUGGESTION), pending, the second of three.
-- Web reference: tools/references/web_inputs.tsx `inline-suggestion`.

local horizon = require("@horizon")
local HzInlineSuggestion = horizon.HzInlineSuggestion

local BEFORE = table.concat({
	"    fun post(invoice: Invoice): Receipt {",
	"        val rate = rateTable.lookup(invoice.currency)",
	"            ?: throw MissingRateException(invoice.currency)",
}, "\n")

local SUGGESTION = table.concat({
	"        val amount = invoice.total.convert(rate)",
	"        ledger.record(invoice, amount)",
	"        return Receipt(invoice.id, amount)",
	"    }",
}, "\n")

return {
	{
		id = "inline-suggestion",
		component = "HzInlineSuggestion",
		w = 560,
		h = 212,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				HzInlineSuggestion { before = BEFORE, suggestion = SUGGESTION, language = "kotlin", index = 2, total = 3 },
			}
		end,
	},
}
