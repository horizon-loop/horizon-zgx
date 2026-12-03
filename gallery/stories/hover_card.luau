-- HzHoverCard: open under its trigger, as the web's demo shows it: a
-- resource chip and the service's card (description and three stats).
-- Web reference: tools/references/web_overlays.tsx `hover-card`.

local horizon = require("@horizon")
local HzHoverCard = horizon.HzHoverCard
local control = horizon.control

local STATS = { { "Uptime", "99.98%" }, { "Latency", "42 ms" }, { "Deploys", "18" } }

local function text(s: string, step: string, ink: string, weight: string?): Node
	return control.text {
		s,
		literal = true,
		wrap = true,
		tabular = true,
		font = "$horizon.font.sans",
		text_size = `$horizon.text.{step}.size`,
		line_height = `$horizon.text.{step}.line`,
		weight = weight,
		color = ink,
	}
end

return {
	{
		id = "hover-card",
		component = "HzHoverCard",
		w = 360,
		h = 230,
		bg = "$horizon.color.surface",
		build = function(): Node
			local stats: { [any]: any } = { cols = 3, gap = "$horizon.space.8" }
			for _, s in STATS do
				table.insert(stats, ui.column {
					gap = "$horizon.space.2",
					text(s[1], "xs", "$horizon.color.fg_subtle"),
					text(s[2], "md", "$horizon.color.fg", "$horizon.weight.medium"),
				})
			end
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.8",
				items = "start",
				horizon.HzResourceChip { name = "payments-service", action = function() end },
				HzHoverCard.Panel {
					ui.column {
						gap = "$horizon.space.12",
						ui.column {
							gap = "$horizon.space.2",
							text("payments-service", "md", "$horizon.color.fg", "$horizon.weight.semibold"),
							text("Handles invoices, refunds and ledger sync.", "md", "$horizon.color.fg_muted"),
						},
						ui.grid(stats),
					},
				},
			}
		end,
	},
}
