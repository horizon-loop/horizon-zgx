-- HzNumberField: a count, a unit, a decimal step, and disabled. Web
-- reference (NumberField): tools/references/stories.tsx `number-field`.

local horizon = require("@horizon")
local HzNumberField = horizon.HzNumberField

return {
	{
		id = "number-field",
		component = "HzNumberField",
		w = 240,
		h = 214,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				HzNumberField { value = 4, label = "Retries" },
				HzNumberField { value = 16, unit = "px", label = "Padding" },
				HzNumberField { value = 0.5, step = 0.1, max = 1, label = "Opacity" },
				HzNumberField { value = 8, max = 8, disabled = true, label = "Workers" },
			}
		end,
	},
}
