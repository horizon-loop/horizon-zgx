-- HzSlider: one value on the accent, the ai tone, a range with marks, and a
-- disabled one. Web reference (Slider): tools/references/stories.tsx
-- `slider`.

local horizon = require("@horizon")
local HzSlider = horizon.HzSlider

local function whole(v: number): string
	return string.format("%d", v)
end

return {
	{
		id = "slider",
		component = "HzSlider",
		w = 360,
		h = 160,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.16",
				HzSlider { value = 0.7, label = "Temperature" },
				HzSlider { value = 1.4, tone = "ai", label = "Creativity" },
				HzSlider {
					values = { 20, 80 },
					min = 0,
					max = 100,
					step = 1,
					marks = { 25, 50, 75 },
					format = whole,
					label = "Budget",
				},
				HzSlider { value = 0.4, disabled = true, label = "Top p" },
			}
		end,
	},
}
