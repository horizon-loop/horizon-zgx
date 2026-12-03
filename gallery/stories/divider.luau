-- HzDivider: horizon-ui's design previews (Divider.tsx: every kind, a
-- labelled split). Web references: tools/references/web_data.tsx.

local horizon = require("@horizon")
local HzDivider, HzStack, HzInline = horizon.HzDivider, horizon.HzStack, horizon.HzInline
local control = horizon.control

local function muted(s: string): Node
	return control.text {
		s,
		literal = true,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.sm.size",
		line_height = "$horizon.text.sm.line",
		color = "$horizon.color.fg_muted",
	}
end

return {
	{
		id = "divider",
		component = "HzDivider",
		w = 360,
		h = 120,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				w_full = true,
				p = "$horizon.space.16",
				HzStack {
					gap = 4,
					HzDivider {},
					HzDivider { variant = "dashed" },
					HzDivider { label = "Yesterday" },
					HzInline {
						gap = 3,
						h = 24, -- the preview's `h-6`
						muted("Files"),
						HzDivider { orientation = "vertical" },
						muted("Symbols"),
					},
				},
			}
		end,
	},
	{
		id = "divider-label",
		component = "HzDivider",
		w = 360,
		h = 102,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				w_full = true,
				p = "$horizon.space.16",
				HzStack {
					gap = 3,
					muted("Refactor RateTable lookup"),
					HzDivider { label = "Today" },
					muted("Extract InvoiceService totals"),
				},
			}
		end,
	},
}
