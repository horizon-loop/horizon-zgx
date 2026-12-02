-- HzFileIcon: the structural glyphs and a run of language monograms. Web
-- reference (FileIcon): tools/references/stories.tsx `file-icon`.

local horizon = require("@horizon")
local HzFileIcon = horizon.HzFileIcon

local KINDS = {
	"folder",
	"folder-open",
	"module",
	"test-folder",
	"image",
	"file",
	"ts",
	"kotlin",
	"html",
	"rust",
	"json",
	"python",
	"sql",
	"md",
	"swift",
	"docker",
}

return {
	{
		id = "file-icon",
		component = "HzFileIcon",
		w = 400,
		h = 56,
		bg = "$horizon.color.surface",
		build = function(): Node
			local r: { [any]: any } = {
				p = "$horizon.space.20",
				gap = "$horizon.space.8",
				items = "center",
			}
			for _, kind in KINDS do
				table.insert(r, HzFileIcon { kind = kind :: any })
			end
			return ui.row(r)
		end,
	},
}
