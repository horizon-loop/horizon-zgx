-- HzInlineEdit: a value, two empty ones (the default placeholder and a
-- given one) and a disabled one, at rest. Web reference:
-- tools/references/web_inputs.tsx `inline-edit`.

local horizon = require("@horizon")
local HzInlineEdit = horizon.HzInlineEdit

return {
	{
		id = "inline-edit",
		component = "HzInlineEdit",
		w = 360,
		h = 180,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				items = "start",
				HzInlineEdit { text = "feature/rate-table" },
				HzInlineEdit { text = "" },
				HzInlineEdit { text = "", placeholder = "Add a description" },
				HzInlineEdit { text = "release/2.4", disabled = true },
			}
		end,
	},
}
