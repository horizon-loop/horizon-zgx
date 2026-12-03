-- HzSelectionToolbar: the web's demo above its selection, and below it with
-- shortcuts. Web reference: tools/references/web_overlays.tsx
-- `selection-toolbar`, `selection-toolbar-below`.

local horizon = require("@horizon")
local HzSelectionToolbar = horizon.HzSelectionToolbar

return {
	{
		id = "selection-toolbar",
		component = "HzSelectionToolbar",
		w = 600,
		h = 120,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				items = "start",
				HzSelectionToolbar { text = "rates.lookup(currency)", actions = HzSelectionToolbar.defaults },
			}
		end,
	},
	{
		id = "selection-toolbar-below",
		component = "HzSelectionToolbar",
		w = 520,
		h = 120,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				items = "start",
				HzSelectionToolbar {
					text = "invoice.currency",
					anchor = "below",
					actions = {
						{ id = "ask", label = "Ask", ai = true, shortcut = "⌘L" },
						{ id = "edit", label = "Edit", ai = true, shortcut = "⌘K" },
						{ id = "copy", label = "Copy", shortcut = "⌘C" },
					},
				},
			}
		end,
	},
}
