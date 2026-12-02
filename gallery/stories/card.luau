-- HzCard: the elevations side by side, and a card with a body and a footer.
-- Web references: tools/references/stories.tsx `card-elevations`,
-- `card-footer`.

local horizon = require("@horizon")
local HzCard = horizon.HzCard

local function body(text: string): Node
	return horizon.control.text {
		text,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.md.size",
		line_height = "$horizon.text.md.line",
		color = "$horizon.color.fg_muted",
		wrap = true,
	}
end

local function card(elevation: any): Node
	return ui.column {
		w = 136,
		HzCard { elevation = elevation, title = "Build #1284", description = elevation },
	}
end

return {
	{
		id = "card-elevations",
		component = "HzCard",
		w = 640,
		h = 124,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.24",
				gap = "$horizon.space.16",
				items = "start",
				card("flat"),
				card("card"),
				card("raised"),
				card("popover"),
			}
		end,
	},
	{
		id = "card-footer",
		component = "HzCard",
		w = 400,
		h = 200,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.24",
				HzCard {
					title = "Build #1284",
					description = "main · 2m 14s",
					footer = "Deployed to production",
					body("All 42 checks passed. Ready to deploy."),
				},
			}
		end,
	},
}
