-- HzGroove: a vertical groove between two pairs of keycaps in a tray, and a
-- horizontal one across a 240-point column. Web reference:
-- tools/references/stories.tsx `groove`.

local horizon = require("@horizon")
local hzDepth = horizon.hzDepth
local HzGroove = horizon.HzGroove

local function key(): Node
	return ui.div(hzDepth("key", { w = "$horizon.size.key", h = "$horizon.size.key" }))
end

return {
	{
		id = "groove",
		component = "HzGroove",
		w = 320,
		h = 120,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.20",
				items = "start",
				ui.row(hzDepth("tray", {
					p = "$horizon.space.8",
					gap = "$horizon.space.8",
					items = "center",
					key(),
					key(),
					HzGroove {},
					key(),
					key(),
				})),
				ui.column { w = 240, HzGroove { orientation = "horizontal" } },
			}
		end,
	},
}
