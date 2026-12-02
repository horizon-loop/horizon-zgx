-- hzDepth's materials on the page surface: a tray of keycaps (one held
-- down) split by a groove, then a well and the raised, sunken and card
-- surfaces. Web reference: tools/references/stories.tsx `depth`.

local horizon = require("@horizon")
local hzDepth = horizon.hzDepth

local function key(kind: "key" | "key_down"): Node
	return ui.div(hzDepth(kind, { w = "$horizon.size.key", h = "$horizon.size.key" }))
end

local function surface(kind: "raised" | "sunken" | "card"): Node
	return ui.div(hzDepth(kind, { w = 120, h = 64 }))
end

return {
	{
		id = "depth",
		component = "hzDepth",
		w = 640,
		h = 184,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.24",
				items = "start",
				ui.row(hzDepth("tray", {
					p = "$horizon.space.8",
					gap = "$horizon.space.8",
					items = "center",
					key("key"),
					key("key"),
					ui.div(hzDepth("groove", { w = 1, h = 18 })),
					key("key"),
					key("key_down"),
				})),
				ui.row {
					gap = "$horizon.space.16",
					items = "center",
					ui.div(hzDepth("well", { w = 160, h = "$horizon.size.field" })),
					surface("raised"),
					surface("sunken"),
					surface("card"),
				},
			}
		end,
	},
}
