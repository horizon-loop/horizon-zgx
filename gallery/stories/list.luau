-- HzListGroup and HzRow: a group of three rows (a lead tile with a
-- subtitle and chevron, a neutral lead with an action, a plain row with a
-- trailing value). Web reference: tools/references/stories.tsx `list-group`.

local horizon = require("@horizon")
local HzListGroup, HzRow = horizon.HzListGroup, horizon.HzRow

return {
	{
		id = "list-group",
		component = "HzListGroup",
		w = 400,
		h = 162,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				HzListGroup {
					HzRow {
						title = "Inbox",
						subtitle = "12 unread conversations",
						lead = { icon = "inbox", tone = "accent" },
						chevron = "chevronRight",
					},
					HzRow {
						title = "Settings",
						lead = { icon = "gear" },
						chevron = "chevronRight",
						action = function() end,
					},
					HzRow {
						title = "Version",
						trailing = horizon.control.text {
							"1.4.2",
							font = "$horizon.font.sans",
							text_size = "$horizon.text.base.size",
							line_height = "$horizon.text.base.line",
							color = "$horizon.color.fg_muted",
						},
					},
				},
			}
		end,
	},
}
