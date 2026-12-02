-- HzSectionLabel over a line of body text. Web reference:
-- tools/references/stories.tsx `section-label`.

local horizon = require("@horizon")

return {
	{
		id = "section-label",
		component = "HzSectionLabel",
		w = 360,
		h = 96,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				px = "$horizon.space.20",
				horizon.HzSectionLabel { text = "Recent projects" },
				horizon.control.text {
					"Horizon Desktop",
					font = "$horizon.font.sans",
					text_size = "$horizon.text.base.size",
					line_height = "$horizon.text.base.line",
					color = "$horizon.color.fg",
					px = "$horizon.space.4",
				},
			}
		end,
	},
}
