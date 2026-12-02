-- HzTray: md with the tray radius, sm with the key (card) radius, and a md
-- pill, each holding three resting keycaps (the web Tray's default
-- contents). Web reference: tools/references/stories.tsx `tray`.

local horizon = require("@horizon")

local function keys(): { Node }
	local out = {}
	for _ = 1, 3 do
		table.insert(
			out,
			ui.div(horizon.hzDepth("key", { w = "$horizon.size.key", h = "$horizon.size.key" }))
		)
	end
	return out
end

local function tray(padding: string, radius: string): Node
	local props: { [any]: any } = { padding = padding, radius = radius }
	for _, k in keys() do
		table.insert(props, k)
	end
	return horizon.HzTray(props)
end

return {
	{
		id = "tray",
		component = "HzTray",
		w = 560,
		h = 96,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.24",
				items = "center",
				tray("md", "tray"),
				tray("sm", "key"),
				tray("md", "full"),
			}
		end,
	},
}
