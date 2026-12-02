-- HzTextArea: empty (three rows of placeholder room), with text, and mono.
-- Web reference (TextArea): tools/references/stories.tsx `text-area`.

local horizon = require("@horizon")
local HzTextArea = horizon.HzTextArea

return {
	{
		id = "text-area",
		component = "HzTextArea",
		w = 360,
		h = 300,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				HzTextArea { placeholder = "Describe the change…", text = "" },
				HzTextArea {
					placeholder = "Commit message",
					text = "Fix the rate table's rounding\n\nRates now round half to even.",
				},
				HzTextArea { placeholder = "Paste a stack trace", text = "", mono = true, min_rows = 2 },
			}
		end,
	},
}
