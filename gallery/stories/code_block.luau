-- HzCodeBlock: Kotlin source coloured with the syntax tokens, and a diff
-- (the native's diff lines: hunk header, signs, numbers, tints). Web
-- references: tools/references/stories.tsx `code-block`, `code-block-diff`.

local horizon = require("@horizon")
local HzCodeBlock = horizon.HzCodeBlock

-- horizon-ui's demo snippet (components/ai/fixtures.ts DEMO_CODE).
local CODE = [[package com.example.billing

class RateTable(private val source: RateSource) {
    private val cache = HashMap<Currency, Rate>()

    fun lookup(currency: Currency): Rate? {
        cache[currency]?.let { return it }
        val rate = source.fetch(currency) ?: return null
        cache[currency] = rate
        return rate
    }

    fun clear() = cache.clear()
}]]

return {
	{
		id = "code-block",
		component = "HzCodeBlock",
		w = 520,
		h = 360,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				HzCodeBlock { title = "RateTable.kt", code = CODE, language = "kotlin" },
			}
		end,
	},
	{
		id = "code-block-diff",
		component = "HzCodeBlock",
		w = 520,
		h = 236,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				HzCodeBlock {
					title = "RateTable.kt",
					badge = "+2 −1",
					language = "kotlin",
					show_line_numbers = true,
					lines = {
						{ hunk = "@@ -3,5 +3,6 @@ class RateTable" },
						{ text = "    private val cache = HashMap<Currency, Rate>()", kind = "remove", number = 4 },
						{ text = "    private val cache = LruCache<Currency, Rate>(64)", kind = "add", number = 4 },
						{ text = "    private val ttl = Duration.ofMinutes(5)", kind = "add", number = 5 },
						{ text = "", number = 6 },
						{ text = "    fun lookup(currency: Currency): Rate? {", number = 7 },
					},
				},
			}
		end,
	},
}
