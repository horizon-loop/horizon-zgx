-- HzDialog: the panel over the scrim, centred in a region of the window (zgx's
-- modal covers the whole window, so the gallery shows the panel alone, as
-- the sheet story does). Web reference: tools/references/stories.tsx `dialog`.

local horizon = require("@horizon")
local HzDialog = horizon.HzDialog
local HzButton = horizon.HzButton
local HzField = horizon.HzField
local HzFormField = horizon.HzFormField

return {
	{
		id = "dialog",
		component = "HzDialog",
		w = 600,
		h = 340,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				w_full = true,
				h_full = true,
				relative = true,
				items = "center",
				justify = "center",
				-- The scrim (web `bg-hz-scrim`).
				ui.div { absolute = true, left = 0, top = 0, right = 0, bottom = 0, bg = "$horizon.color.scrim" },
				HzDialog.Panel {
					title = "Rename file",
					description = "Update references in 4 files.",
					size = "sm",
					footer = {
						HzButton { title = "Cancel", variant = "ghost" },
						HzButton { title = "Rename", variant = "primary" },
					},
					HzFormField {
						label = "New name",
						HzField { placeholder = "", text = "invoice-service.ts" },
					},
				},
			}
		end,
	},
}
