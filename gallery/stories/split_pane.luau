-- HzSplitPane: a horizontal split at 180 points (Explorer | Editor) over a
-- vertical one at 72 (Editor over Console), panes padded and muted, 1-point
-- dividers. Web reference: tools/references/stories.tsx `split-pane`.

local horizon = require("@horizon")
local HzSplitPane = horizon.HzSplitPane

local function label(text: string): Node
	return ui.text { text, literal = true }
end

return {
	{
		id = "split-pane",
		component = "HzSplitPane",
		w = 480,
		h = 220,
		bg = "$horizon.color.surface",
		build = function(): Node
			return HzSplitPane {
				default_size = 180,
				min = 120,
				max = 320,
				label = "Resize sidebar",
				first = label("Explorer"),
				second = HzSplitPane {
					axis = "vertical",
					fixed = "second",
					default_size = 72,
					min = 48,
					max = 160,
					label = "Resize console",
					first = label("Editor"),
					second = label("Console"),
				},
			}
		end,
	},
}
