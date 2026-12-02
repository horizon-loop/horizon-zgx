-- HzSheet: a right sheet over a region of the window, its scrim over the
-- rest (the panel alone, as a gallery shows it: zgx's modal covers the whole
-- window). Web reference: tools/references/stories.tsx `sheet`.

local horizon = require("@horizon")
local HzSheet = horizon.HzSheet
local HzButton = horizon.HzButton

return {
	{
		id = "sheet",
		component = "HzSheet",
		w = 640,
		h = 400,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.div {
				w_full = true,
				h_full = true,
				-- The scrim (web `bg-hz-scrim`).
				ui.div { absolute = true, left = 0, top = 0, right = 0, bottom = 0, bg = "$horizon.color.scrim" },
				ui.column {
					absolute = true,
					top = 0,
					right = 0,
					bottom = 0,
					w = "$horizon.sheet.width",
					HzSheet {
						title = "Settings",
						description = "Changes apply to this workspace.",
						footer = {
							HzButton { title = "Cancel", variant = "ghost" },
							HzButton { title = "Save", variant = "primary" },
						},
						ui.text {
							"The workspace builds with Gradle and deploys from main. Reviews need one approval.",
							wrap = true,
							color = "$horizon.color.fg_muted",
						},
					},
				},
			}
		end,
	},
}
