-- HzRadioGroup: the vertical group with descriptions (the second option
-- chosen) and a horizontal one with a disabled option. Web reference
-- (RadioGroup): tools/references/stories.tsx `radio-group`.

local horizon = require("@horizon")
local HzRadioGroup = horizon.HzRadioGroup

return {
	{
		id = "radio-group",
		component = "HzRadioGroup",
		w = 400,
		h = 220,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.24",
				items = "start",
				HzRadioGroup {
					label = "Merge strategy",
					selection = 2,
					options = {
						{ value = "merge", label = "Merge", description = "Keep every commit and add a merge commit" },
						{ value = "rebase", label = "Rebase", description = "Replay commits on top of the target branch" },
						{ value = "squash", label = "Squash and merge", description = "Combine all commits into one" },
					},
				},
				HzRadioGroup {
					label = "Density",
					orientation = "horizontal",
					selection = 1,
					options = { "Comfortable", "Compact", { label = "Dense", disabled = true } },
				},
			}
		end,
	},
}
