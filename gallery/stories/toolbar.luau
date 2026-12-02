-- HzToolbar with HzKey, HzToolbarSeparator and HzToolbarSearch: the md
-- toolbar (Note toggled on with its live dot) and a sm one. Web reference:
-- tools/references/stories.tsx `toolbar`, `toolbar-sm`.

local horizon = require("@horizon")

local HzKey = horizon.HzKey

local function md(): Node
	return horizon.HzToolbar {
		HzKey { icon = "pointer", label = "Select" },
		HzKey { icon = "type", label = "Text" },
		HzKey { icon = "stickyNote", label = "Note", is_on = true, live = "live" },
		HzKey { icon = "image", label = "Image" },
		horizon.HzToolbarSeparator {},
		HzKey { icon = "grid", label = "Grid" },
		horizon.HzToolbarSeparator {},
		horizon.HzToolbarSearch { shortcut = { "⌘", "K" } },
		horizon.HzToolbarSeparator {},
		HzKey { icon = "zoomOut", label = "Zoom out" },
		HzKey { icon = "zoomIn", label = "Zoom in" },
	}
end

local function sm(): Node
	return horizon.HzToolbar {
		size = "sm",
		HzKey { icon = "pointer", label = "Select", is_on = true },
		HzKey { icon = "type", label = "Text" },
		HzKey { icon = "link", label = "Link" },
		horizon.HzToolbarSeparator {},
		horizon.HzToolbarSearch { width = 180, shortcut = { "⌘", "K" } }, -- hz-literal: a story's width
	}
end

return {
	{
		id = "toolbar",
		component = "HzToolbar",
		w = 640,
		h = 96,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row { p = "$horizon.space.20", md() }
		end,
	},
	{
		id = "toolbar-sm",
		component = "HzToolbar",
		w = 400,
		h = 82,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row { p = "$horizon.space.20", sm() }
		end,
	},
}
