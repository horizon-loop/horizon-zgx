-- HzShortcutInput: a recorded shortcut, an empty one (its placeholder) and a
-- disabled one, not recording. Web reference: tools/references/
-- web_inputs.tsx `shortcut-input`.

local horizon = require("@horizon")
local HzShortcutInput = horizon.HzShortcutInput

return {
	{
		id = "shortcut-input",
		component = "HzShortcutInput",
		w = 360,
		h = 166,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				items = "start",
				HzShortcutInput { keys = { "⌘", "⇧", "P" } },
				HzShortcutInput { keys = {} },
				HzShortcutInput { keys = { "⌘", "K" }, disabled = true },
			}
		end,
	},
}
