-- HzTitleBar: the mac bar at rest (drawn traffic lights, project and branch
-- chips, the run control idle, the default keys), and the Windows bar with
-- Apollo working, a Stop key and a building run (drawn window buttons). Web
-- references: tools/references/stories.tsx `title-bar`, `title-bar-windows`.

local horizon = require("@horizon")
local HzTitleBar = horizon.HzTitleBar
local HzRunControl = horizon.HzRunControl

local function noop() end

return {
	{
		id = "title-bar",
		component = "HzTitleBar",
		w = 900,
		h = 44,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return HzTitleBar {
				project = "kotlin-service",
				branch = "feature/rate-table",
				run_widget = HzRunControl {},
			}
		end,
	},
	{
		id = "title-bar-windows",
		component = "HzTitleBar",
		w = 900,
		h = 44,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return HzTitleBar {
				project = "kotlin-service",
				branch = "feature/rate-table",
				platform = "windows",
				ai_active = true,
				on_stop = noop,
				run_widget = HzRunControl { status = "building" },
			}
		end,
	},
}
