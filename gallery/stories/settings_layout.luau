-- HzSettingsLayout: the web's default tree (SettingsLayout DEFAULT_TREE) on
-- Apollo › Models, a page of switches as its content. Web reference:
-- tools/references/stories.tsx `settings-layout`.

local horizon = require("@horizon")
local HzSettingsLayout = horizon.HzSettingsLayout
local HzSwitch = horizon.HzSwitch

local TREE = {
	{
		id = "workspace",
		label = "Workspace",
		children = {
			{ id = "workspace-appearance", label = "Appearance" },
			{ id = "workspace-shortcuts", label = "Shortcuts" },
		},
	},
	{
		id = "editor",
		label = "Editor",
		children = {
			{ id = "editor-general", label = "General" },
			{ id = "editor-font", label = "Font" },
			{ id = "editor-theme", label = "Theme" },
			{ id = "editor-formatting", label = "Formatting" },
		},
	},
	{ id = "extensions", label = "Extensions", badge = "12" },
	{
		id = "source",
		label = "Source control",
		children = {
			{ id = "source-git", label = "Git" },
			{ id = "source-remotes", label = "Remotes" },
		},
	},
	{ id = "build", label = "Build" },
	{
		id = "apollo",
		label = "Apollo",
		children = {
			{ id = "apollo-models", label = "Models" },
			{ id = "apollo-context", label = "Context" },
			{ id = "apollo-permissions", label = "Permissions" },
		},
	},
}

-- The page: the web ModelsForm's switches (its Select, Slider and
-- NumberField left out, the same on both sides).
local function page(_: string): Node
	return ui.column {
		gap = "$horizon.space.12",
		items = "start",
		HzSwitch { is_on = true, title = "Include open files as context" },
		HzSwitch { is_on = true, title = "Stream responses" },
		HzSwitch { is_on = false, title = "Ask before running commands" },
	}
end

return {
	{
		id = "settings-layout",
		component = "HzSettingsLayout",
		w = 760,
		h = 460,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				w_full = true,
				h_full = true,
				p = "$horizon.space.16",
				HzSettingsLayout { tree = TREE, default_selected = "apollo-models", content = page },
			}
		end,
	},
}
