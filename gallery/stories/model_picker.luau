-- HzModelPicker open: its trigger and the list of the three Apollo tiers
-- below it, the chosen one active. Web reference:
-- tools/references/stories.tsx `model-picker`.

local horizon = require("@horizon")
local HzModelPicker = horizon.HzModelPicker
local HzPopover = horizon.HzPopover
local HzButton = horizon.HzButton

return {
	{
		id = "model-picker",
		component = "HzModelPicker",
		w = 360,
		h = 330,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.6",
				items = "start",
				HzButton { title = "Apollo Deep", trailing = "chevronDown" },
				HzPopover.Panel {
					width = "$horizon.model_picker.width",
					padding = "$horizon.space.6",
					HzModelPicker.List {
						models = HzModelPicker.defaults,
						selection = "apollo-deep",
						choose = function() end,
					},
				},
			}
		end,
	},
}
