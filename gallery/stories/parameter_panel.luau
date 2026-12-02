-- HzParameterPanel: the web's demo panel (horizon-ui ai/fixtures.ts
-- DEMO_PARAMS: three sliders, two with hints, and two switches). Web
-- reference (ParameterPanel): tools/references/stories.tsx `parameter-panel`.

local horizon = require("@horizon")
local HzParameterPanel = horizon.HzParameterPanel

local function two(v: number): string
	return string.format("%.2f", v)
end

-- `toLocaleString("en-US")`: thousands with commas.
local function grouped(v: number): string
	local s = string.format("%d", v)
	return (string.reverse((string.gsub(string.reverse(s), "(%d%d%d)(%d)", "%1,%2"))))
end

return {
	{
		id = "parameter-panel",
		component = "HzParameterPanel",
		w = 400,
		h = 344,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				HzParameterPanel {
					title = "Generation",
					fields = {
						{
							id = "temperature",
							label = "Temperature",
							min = 0,
							max = 2,
							step = 0.05,
							value = 0.7,
							format = two,
							hint = "Higher values vary the wording more.",
						},
						{ id = "top-p", label = "Top-p", min = 0, max = 1, step = 0.01, value = 0.95, format = two },
						{
							id = "max-tokens",
							label = "Max tokens",
							min = 256,
							max = 32768,
							step = 256,
							value = 4096,
							format = grouped,
							hint = "Upper bound for one reply.",
						},
					},
					options = {
						{ id = "thinking", label = "Extended thinking", is_on = true },
						{ id = "stream", label = "Stream responses", is_on = true },
					},
				},
			}
		end,
	},
}
