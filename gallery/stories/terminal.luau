-- HzTerminal: horizon-ui's demo test run (components/shell/fixtures.ts
-- DEMO_TERMINAL) in ~/kotlin-service. Web reference:
-- tools/references/stories.tsx `terminal`.

local horizon = require("@horizon")
local HzTerminal = horizon.HzTerminal

return {
	{
		id = "terminal",
		component = "HzTerminal",
		w = 560,
		h = 260,
		bg = "$horizon.color.inset",
		build = function(): Node
			return HzTerminal {
				cwd = "~/kotlin-service",
				lines = {
					{ text = "./build test", is_prompt = true },
					{ text = "Compiling 14 sources", tone = "muted" },
					{ text = "✓ InvoiceServiceTest › posts a converted line item  (42 ms)", tone = "success" },
					{ text = "✓ InvoiceServiceTest › rounds half up  (18 ms)", tone = "success" },
					{ text = "✗ InvoiceServiceTest › missing rate throws MissingRateException", tone = "danger" },
					{ text = "    expected MissingRateException, but nothing was thrown", tone = "danger" },
					{ text = "    at InvoiceService.post (InvoiceService.kt:10)", tone = "muted" },
					{ text = "! 1 test skipped: LegacyAdapterTest", tone = "warning" },
					{ text = "6 checks · 5 ok · 1 failed", tone = "info" },
					{ text = "Apollo can suggest a fix for the failing test", tone = "accent" },
					{ text = "" },
				},
			}
		end,
	},
}
