-- HzFileDrop: idle, uploading at 60%, and done. Web reference (FileDrop):
-- tools/references/stories.tsx `file-drop`.

local horizon = require("@horizon")
local HzFileDrop = horizon.HzFileDrop

return {
	{
		id = "file-drop",
		component = "HzFileDrop",
		w = 400,
		h = 404,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				HzFileDrop { title = "Drop files to add context", hint = "or click to browse · up to 20 MB" },
				HzFileDrop {
					title = "Uploading report.pdf",
					hint = "2.4 of 4 MB",
					status = "uploading",
					progress = 60,
				},
				HzFileDrop { title = "report.pdf added", hint = "4 MB", status = "done" },
			}
		end,
	},
}
