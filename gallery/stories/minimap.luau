-- HzMinimap: horizon-ui's design preview (Minimap.tsx `Viewports`): the
-- demo file at its top and its middle, and RateTable.kt, each in a 110-tall
-- panel under a caption. Web reference: tools/references/web_data.tsx.

local horizon = require("@horizon")
local syntax = require("@horizon/syntax")
local HzMinimap = horizon.HzMinimap
local control = horizon.control

-- horizon-ui's demo file (components/shell/fixtures.ts DEMO_CODE).
local DEMO = [[@Service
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

local RATE_TABLE = [[class RateTable(private val source: RateSource) {
    private val cache = ConcurrentHashMap<String, Rate>()

    fun lookup(currency: String): Rate? =
        cache[currency] ?: source.fetch(currency)?.also { cache[currency] = it }

    fun refresh(at: Instant) {
        cache.clear()
        source.all(at).forEach { cache[it.currency] = it }
    }

    fun factorFor(currency: String, date: LocalDate): Double {
        val rate = lookup(currency) ?: throw MissingRateException(currency)
        return rate.factorOn(date)
    }
}]]

-- fixtures.ts DEMO_CODE_LINES: the demo with its ghost line (no tokens) at 12.
local function demo_lines(): { any }
	local lines = syntax.highlight(DEMO, "kotlin")
	table.insert(lines, 12, { tokens = {} })
	return lines
end

local function panel(caption: string, minimap: Node): Node
	return ui.column {
		gap = "$horizon.space.8",
		shrink = 0,
		control.text {
			caption,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			color = "$horizon.color.fg_subtle",
		},
		ui.row {
			h = 110, -- the preview's `height: 110`
			overflow = "hidden",
			rounded = "$horizon.radius.tray",
			bg = "$horizon.color.surface",
			shadow = "$horizon.shadow.elevation2",
			inset_shadow = "$horizon.inset.elevation2",
			minimap,
		},
	}
end

return {
	{
		id = "minimap",
		component = "HzMinimap",
		w = 381,
		h = 172,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.row {
				items = "start",
				gap = "$horizon.space.24",
				p = "$horizon.space.16",
				pb = "$horizon.space.24",
				panel("Top (lines 1-12)", HzMinimap { lines = demo_lines(), viewport = { from = 1, to = 12 } }),
				panel("Middle (lines 7-14)", HzMinimap { lines = demo_lines(), viewport = { from = 7, to = 14 } }),
				panel(
					"RateTable.kt (lines 4-10)",
					HzMinimap { code = RATE_TABLE, language = "kotlin", viewport = { from = 4, to = 10 } }
				),
			}
		end,
	},
}
