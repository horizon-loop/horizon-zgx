-- Settings: an HzDialog holding an HzSettingsLayout. The pages edit drafts;
-- Apply and OK commit them (the theme and glass panels switch at once, the
-- editor's type size, Apollo's model and pace), Cancel drops them.

local horizon = require("@horizon")
local S = require("./state")

local THEMES = { "system", "dark", "light" }
local SIZES = { 12, 13, 14 }

local draft = {
	theme = ui.state("settings.draft.theme", 1),
	glass = ui.state("settings.draft.glass", true),
	size = ui.state("settings.draft.size", 2),
	speed = ui.state("settings.draft.speed", 1),
	model = ui.state("settings.draft.model", "Apollo Balanced"),
}

-- The drafts from the settings, as the dialog opens.
local function load()
	ui.batch(function()
		draft.theme:set(table.find(THEMES, S.theme:peek()) or 1)
		draft.glass:set(S.glass:peek())
		draft.size:set(table.find(SIZES, S.font_size:peek()) or 2)
		draft.speed:set(S.agent_speed:peek())
		draft.model:set(S.model:peek())
	end)
end

local function modified(): boolean
	return THEMES[draft.theme:get()] ~= S.theme:get()
		or draft.glass:get() ~= S.glass:get()
		or SIZES[draft.size:get()] ~= S.font_size:get()
		or draft.speed:get() ~= S.agent_speed:get()
		or draft.model:get() ~= S.model:get()
end

local function apply()
	ui.batch(function()
		S.theme:set(THEMES[draft.theme:peek()] or "system")
		S.glass:set(draft.glass:peek())
		S.font_size:set(SIZES[draft.size:peek()] or 13)
		S.agent_speed:set(draft.speed:peek())
		S.model:set(draft.model:peek())
	end)
end

local TREE = {
	{ id = "workspace", label = "Workspace", children = { { id = "workspace-appearance", label = "Appearance" } } },
	{ id = "editor", label = "Editor", children = { { id = "editor-font", label = "Font" } } },
	{ id = "apollo", label = "Apollo", children = { { id = "apollo-models", label = "Models" } } },
}

local function row(title: string, help: string, control: Node): Node
	return ui.row {
		w_full = true,
		gap = "$horizon.space.16",
		items = "center",
		ui.column {
			grow = 1,
			min_w = 0,
			gap = "$horizon.space.2",
			ui.text {
				title,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.base.size",
				weight = "$horizon.weight.medium",
				color = "$horizon.color.fg",
			},
			ui.text {
				help,
				literal = true,
				wrap = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				color = "$horizon.color.fg_muted",
			},
		},
		control,
	}
end

local PAGES: { [string]: () -> Node } = {
	["workspace-appearance"] = function(): Node
		return ui.column {
			w_full = true,
			gap = "$horizon.space.20",
			row(
				"Theme",
				"Horizon dark or light, or follow the system.",
				horizon.HzSegmented { options = { "System", "Dark", "Light" }, selection = draft.theme, label = "Theme" }
			),
			ui.column {
				w_full = true,
				gap = "$horizon.space.4",
				horizon.HzSwitch { is_on = draft.glass, title = "Glass panels" },
				ui.text {
					"Frosted menus, popovers, tooltips and dialogs (solid with Reduce transparency).",
					literal = true,
					wrap = true,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.sm.size",
					color = "$horizon.color.fg_muted",
				},
			},
		}
	end,
	["editor-font"] = function(): Node
		return row(
			"Font size",
			"The editor's JetBrains Mono, in points.",
			horizon.HzSegmented { options = { "12", "13", "14" }, selection = draft.size, label = "Font size" }
		)
	end,
	["apollo-models"] = function(): Node
		return ui.column {
			w_full = true,
			gap = "$horizon.space.20",
			row(
				"Model",
				"Shown on Apollo's answers.",
				ui.column {
					w = "$horizon.palette.width",
					max_w = "$horizon.shell.settings.aside",
					horizon.HzSelect {
						label = "Model",
						selection = draft.model,
						options = {
							{ value = "Apollo Deep", label = "Apollo Deep", description = "Hardest refactors" },
							{ value = "Apollo Balanced", label = "Apollo Balanced", description = "Everyday edits" },
							{ value = "Apollo Fast", label = "Apollo Fast", description = "Quick questions" },
						},
					},
				}
			),
			row(
				"Pace",
				"How fast the scripted agent thinks, types and streams.",
				ui.column {
					w = "$horizon.shell.settings.aside",
					horizon.HzSlider {
						value = draft.speed,
						min = 0.5,
						max = 3,
						step = 0.5,
						show_value = true,
						label = "Pace",
						format = function(v: number): string
							return `{v}×`
						end,
					},
				}
			),
		}
	end,
}

return ui.component(function(): Node
	ui.effect(function()
		if S.settings_open:get() then
			load()
		end
	end)
	local function close()
		S.settings_open:set(false)
	end
	return horizon.HzDialog {
		is_presented = S.settings_open,
		title = "Settings",
		size = "xl",
		horizon.HzSettingsLayout {
			id = "settings",
			tree = TREE,
			default_selected = "workspace-appearance",
			is_modified = modified,
			on_cancel = close,
			on_apply = apply,
			on_ok = function()
				apply()
				close()
			end,
			content = function(id: string): Node
				local page = PAGES[id]
				return if page
					then page()
					else ui.text { "Pick a page.", literal = true, color = "$horizon.color.fg_muted" }
			end,
		},
	}
end)
