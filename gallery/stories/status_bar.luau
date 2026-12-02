-- HzStatusBar: the web demo bar (breadcrumb path; position, line ending,
-- encoding, indent, branch, Apollo idle), and the same with a running task's
-- progress. Web references: tools/references/stories.tsx `status-bar`,
-- `status-bar-progress`.

local horizon = require("@horizon")
local HzStatusBar = horizon.HzStatusBar

return {
	{
		id = "status-bar",
		component = "HzStatusBar",
		w = 760,
		h = 30,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return HzStatusBar {}
		end,
	},
	{
		id = "status-bar-progress",
		component = "HzStatusBar",
		w = 960,
		h = 30,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return HzStatusBar { progress = { label = "Indexing", value = 40 } }
		end,
	},
}
