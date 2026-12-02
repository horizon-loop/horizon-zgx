-- HzFormField: a required field with a hint, an error under its field, and
-- the horizontal layout with a warning. Web reference (FormField):
-- tools/references/stories.tsx `form-field`.

local horizon = require("@horizon")
local HzFormField = horizon.HzFormField
local HzField = horizon.HzField

return {
	{
		id = "form-field",
		component = "HzFormField",
		w = 420,
		h = 284,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.20",
				HzFormField {
					label = "Branch name",
					hint = "Lowercase, words joined by dashes",
					is_required = true,
					HzField { placeholder = "feature/rate-table", text = "" },
				},
				HzFormField {
					label = "Remote",
					message = "No remote named upstream",
					validation = "error",
					HzField { placeholder = "origin", text = "upstream" },
				},
				HzFormField {
					label = "Timeout",
					hint = "Seconds",
					message = "Long timeouts slow CI down",
					validation = "warning",
					orientation = "horizontal",
					HzField { placeholder = "30", text = "600" },
				},
			}
		end,
	},
}
