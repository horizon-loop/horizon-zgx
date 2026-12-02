-- HzProgressBar: the three sizes and the tones, determinate (an
-- indeterminate bar sweeps, so no story shows it). HzProgressRing: the
-- default ring, a larger one, the tones and the context meter's small ring
-- without a centre (an indeterminate ring turns, so no story shows it).
-- Web references (ProgressBar without its label row, ProgressRing):
-- tools/references/stories.tsx `progress-bar`, `progress-ring`.

local horizon = require("@horizon")
local HzProgressBar = horizon.HzProgressBar
local HzProgressRing = horizon.HzProgressRing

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
	{
		id = "progress-ring",
		component = "HzProgressRing",
		w = 320,
		h = 80,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.16",
				items = "center",
				HzProgressRing { value = 72 },
				HzProgressRing { value = 40, size = 40, tone = "accent" },
				HzProgressRing { value = 85, tone = "success" },
				HzProgressRing { value = 92, tone = "danger" },
				HzProgressRing { value = 30, tone = "ai" },
				HzProgressRing { value = 64, size = 16, stroke = 2, tone = "warning", center = false },
			}
		end,
	},
}
