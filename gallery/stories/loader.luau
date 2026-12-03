-- HzLoader at rest (the gallery renders statically): each variant, the
-- wave and dots in accent, the orbit and arc in ai. Web reference:
-- tools/references/web_overlays.tsx `loader`.

local horizon = require("@horizon")
local HzLoader = horizon.HzLoader

return {
	{
		id = "loader",
		component = "HzLoader",
		w = 260,
		h = 150,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				items = "start",
				HzLoader { label = "Loading workspace" },
				HzLoader { variant = "dots", label = "Indexing files" },
				HzLoader { variant = "orbit", tone = "ai", label = "Connecting" },
				HzLoader { variant = "arc", tone = "ai", label = "Thinking" },
			}
		end,
	},
}
