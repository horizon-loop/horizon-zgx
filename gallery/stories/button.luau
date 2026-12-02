-- HzButton: every variant, the three sizes, and the disabled and icon
-- looks. Web references: tools/references/stories.tsx `button-*`.

local horizon = require("@horizon")
local HzButton = horizon.HzButton

local function row(children: { Node }): Node
	local p: { [any]: any } = { p = "$horizon.space.20", gap = "$horizon.space.8", items = "center" }
	for i, child in children do
		p[i] = child
	end
	return ui.row(p)
end

return {
	{
		id = "button-variants",
		component = "HzButton",
		w = 680,
		h = 70,
		bg = "$horizon.color.surface",
		build = function(): Node
			return row {
				HzButton { title = "Primary", variant = "primary" },
				HzButton { title = "Accent", variant = "accent" },
				HzButton { title = "Secondary" },
				HzButton { title = "Soft", variant = "soft" },
				HzButton { title = "Ghost", variant = "ghost" },
				HzButton { title = "Danger", variant = "danger" },
				HzButton { title = "Ask AI", variant = "ai", icon = "sparkles" },
			}
		end,
	},
	{
		id = "button-sizes",
		component = "HzButton",
		w = 520,
		h = 76,
		bg = "$horizon.color.surface",
		build = function(): Node
			return row {
				HzButton { title = "Small", size = "sm", icon = "plus" },
				HzButton { title = "Medium", icon = "plus" },
				HzButton { title = "Large", size = "lg", icon = "plus" },
				HzButton { title = "Deploy", size = "lg", variant = "primary", trailing = "chevronRight" },
			}
		end,
	},
	{
		id = "button-states",
		component = "HzButton",
		w = 520,
		h = 70,
		bg = "$horizon.color.surface",
		build = function(): Node
			return row {
				HzButton { title = "Disabled", disabled = true },
				HzButton { title = "Disabled", variant = "primary", disabled = true },
				HzButton { title = "Options", trailing = "chevronDown" },
				HzButton { title = "Copy", variant = "ghost", icon = "copy" },
			}
		end,
	},
}
