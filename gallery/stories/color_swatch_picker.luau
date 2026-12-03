-- HzColorSwatchPicker: the eight categorical colours, Pink chosen, and a
-- disabled picker. Web reference: tools/references/web_inputs.tsx
-- `color-swatch-picker`.

local horizon = require("@horizon")
local HzColorSwatchPicker = horizon.HzColorSwatchPicker

return {
	{
		id = "color-swatch-picker",
		component = "HzColorSwatchPicker",
		w = 300,
		h = 96,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.16",
				items = "start",
				HzColorSwatchPicker { selection = "cat_3", label = "Label colour" },
				HzColorSwatchPicker { selection = "cat_1", label = "Locked colour", disabled = true },
			}
		end,
	},
}
