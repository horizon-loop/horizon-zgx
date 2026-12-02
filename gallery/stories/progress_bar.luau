-- HzProgressBar: the three sizes and the tones, determinate (an
-- indeterminate bar sweeps, so no story shows it). Web reference
-- (ProgressBar without its label row): tools/references/stories.tsx
-- `progress-bar`.

local horizon = require("@horizon")
local HzProgressBar = horizon.HzProgressBar

return {
	{
		id = "progress-bar",
		component = "HzProgressBar",
		w = 320,
		h = 128,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				HzProgressBar { value = 62, size = "xs" },
				HzProgressBar { value = 62 },
				HzProgressBar { value = 62, size = "md" },
				HzProgressBar { value = 40, tone = "accent" },
				HzProgressBar { value = 85, tone = "success" },
				HzProgressBar { value = 92, tone = "danger" },
				HzProgressBar { value = 30, tone = "ai" },
			}
		end,
	},
}
