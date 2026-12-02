-- HzSelect: the trigger with its placeholder and with a value, and the list
-- open under a trigger (the chosen option highlighted, a disabled one
-- dimmed). Web reference: tools/references/stories.tsx `select`,
-- `select-open`.

local horizon = require("@horizon")
local HzSelect = horizon.HzSelect

local OPTIONS = {
	{ value = "runtime-21", label = "Runtime 21 · LTS" },
	{ value = "runtime-17", label = "Runtime 17 · LTS" },
	{ value = "native-image", label = "Native image" },
	{ value = "native-preview", label = "Native preview", disabled = true },
}

return {
	{
		id = "select",
		component = "HzSelect",
		w = 520,
		h = 74,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				ui.column { w = 220, HzSelect { options = OPTIONS, selection = "", placeholder = "Select SDK" } },
				ui.column { w = 220, HzSelect { options = OPTIONS, selection = "runtime-21" } },
			}
		end,
	},
	{
		id = "select-open",
		component = "HzSelect",
		w = 300,
		h = 250,
		bg = "$horizon.color.surface",
		build = function(): Node
			-- (The list alone reads states; shared by both themes' boxes.)
			local selection = ui.state("story.select_open.selection", "runtime-21")
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.6",
				w = 300,
				ui.column { w = 260, HzSelect { options = OPTIONS, selection = selection } },
				ui.column {
					w = 260,
					HzSelect.List {
						options = OPTIONS,
						selection = selection,
						highlighted = ui.state("story.select_open.highlighted", "runtime-21"),
						pick = function() end,
					},
				},
			}
		end,
	},
}
