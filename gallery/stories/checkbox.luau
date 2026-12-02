-- HzCheckbox: unchecked, checked and indeterminate, one with a description,
-- and a disabled one. Web reference (Checkbox): tools/references/stories.tsx
-- `checkbox`.

local horizon = require("@horizon")
local HzCheckbox = horizon.HzCheckbox

return {
	{
		id = "checkbox",
		component = "HzCheckbox",
		w = 360,
		h = 206,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				items = "start",
				HzCheckbox { title = "Optimize imports on the fly" },
				HzCheckbox { title = "Format on save", checked = "checked" },
				HzCheckbox { title = "Select all files", checked = "indeterminate" },
				HzCheckbox {
					title = "Show whitespace",
					checked = "checked",
					description = "Draw spaces and tabs as faint marks",
				},
				HzCheckbox { title = "Sync settings", checked = "checked", disabled = true },
			}
		end,
	},
}
