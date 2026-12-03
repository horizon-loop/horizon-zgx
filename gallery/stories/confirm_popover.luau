-- HzConfirmPopover: the panel alone (as the popover story), danger with a
-- description, and accent without one. Web reference:
-- tools/references/web_overlays.tsx `confirm-popover`, `confirm-popover-accent`.

local horizon = require("@horizon")
local HzConfirmPopover = horizon.HzConfirmPopover

return {
	{
		id = "confirm-popover",
		component = "HzConfirmPopover",
		w = 320,
		h = 150,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				items = "start",
				HzConfirmPopover.Panel {
					title = "Delete branch feature/rate-table?",
					description = "This can't be undone.",
					confirm_label = "Delete",
				},
			}
		end,
	},
	{
		id = "confirm-popover-accent",
		component = "HzConfirmPopover",
		w = 320,
		h = 120,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				items = "start",
				HzConfirmPopover.Panel { title = "Publish release 2.4.0?", confirm_label = "Publish", tone = "accent" },
			}
		end,
	},
}
