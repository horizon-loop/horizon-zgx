-- HzToast: the web Toaster's three sample cards (success, ai, danger with an
-- action), stacked 8 apart. Web reference: tools/references/stories.tsx
-- `toast`.

local horizon = require("@horizon")
local HzToast = horizon.HzToast

local function none() end

return {
	{
		id = "toast",
		component = "HzToast",
		w = 392,
		h = 288,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				gap = "$horizon.space.8",
				items = "start",
				HzToast {
					message = "Pushed 3 commits",
					description = "main to origin/main",
					tone = "success",
					on_dismiss = none,
				},
				HzToast {
					message = "Apollo finished the refactor",
					description = "12 files changed. Review the diff.",
					tone = "ai",
					on_dismiss = none,
				},
				HzToast {
					message = "Build failed",
					description = "Cannot find RateTable",
					tone = "danger",
					action_title = "Open log",
					action = none,
					on_dismiss = none,
				},
			}
		end,
	},
}
