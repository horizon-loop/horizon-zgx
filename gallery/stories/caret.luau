-- HzCaret after a line of streamed text (solid: idle blinks, so no story
-- shows it). Web reference (Caret's markup): tools/references/stories.tsx
-- `caret`.

local horizon = require("@horizon")
local HzCaret = horizon.HzCaret

return {
	{
		id = "caret",
		component = "HzCaret",
		w = 320,
		h = 60,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				items = "baseline",
				horizon.control.text {
					"The build passes on main",
					font = "$horizon.font.sans",
					text_size = "$horizon.text.md.size",
					line_height = "$horizon.text.md.line",
					color = "$horizon.color.fg",
				},
				HzCaret {},
			}
		end,
	},
}
