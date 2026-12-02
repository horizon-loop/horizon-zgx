-- HzBadge: soft in every tone, solid and outline, and the small size with
-- an icon. Web reference (Badge): tools/references/stories.tsx `badge`.

local horizon = require("@horizon")
local HzBadge = horizon.HzBadge

local TONES = { "neutral", "accent", "success", "warning", "danger", "info", "ai" }

local function row(variant: string, size: string?): Node
	local r: { [any]: any } = { gap = "$horizon.space.8", items = "center" }
	for _, tone in TONES do
		local name = string.upper(string.sub(tone, 1, 1)) .. string.sub(tone, 2)
		table.insert(r, HzBadge {
			text = name,
			tone = tone :: any,
			variant = variant :: any,
			size = size :: any,
			icon = if size == "sm" then "sparkles" else nil,
		})
	end
	return ui.row(r)
end

return {
	{
		id = "badge",
		component = "HzBadge",
		w = 560,
		h = 160,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				items = "start",
				row("soft"),
				row("solid"),
				row("outline"),
				row("soft", "sm"),
			}
		end,
	},
}
