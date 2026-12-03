-- HzCollapsible: the web's demo open; then each variant closed (a settings
-- row with its meta, a caps group header, an inline link). Web reference:
-- tools/references/web_overlays.tsx `collapsible`, `collapsible-variants`.

local horizon = require("@horizon")
local HzCollapsible = horizon.HzCollapsible
local control = horizon.control

return {
	{
		id = "collapsible",
		component = "HzCollapsible",
		w = 360,
		h = 110,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				HzCollapsible {
					title = "Advanced options",
					is_open = true,
					control.text {
						"Timeout 30 s · Retries 3 · Verbose logging off",
						literal = true,
						wrap = true,
						px = "$horizon.space.8",
						py = "$horizon.space.4",
						font = "$horizon.font.sans",
						text_size = "$horizon.text.base.size",
						line_height = "$horizon.text.base.line",
						color = "$horizon.color.fg_muted",
					},
				},
			}
		end,
	},
	{
		id = "collapsible-variants",
		component = "HzCollapsible",
		w = 360,
		h = 150,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				HzCollapsible { title = "Workspace settings", meta = "4 settings" },
				HzCollapsible { title = "Request headers", variant = "caps" },
				HzCollapsible { title = "Show stack trace", variant = "link" },
			}
		end,
	},
}
