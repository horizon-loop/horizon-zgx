-- HzStat: a headline metric: a caps label (xs, subtle, an optional icon 6
-- before it), the value in xxl semibold tabular with an optional unit (sm,
-- muted) and, at the trailing end, the change as an HzDeltaPill, all on the
-- value's baseline; under it a full-width trend line. Parts are 8 apart
-- (desktop: HorizonDesktop `HzStat`, Components/Data/HzStat.swift; web:
-- horizon-ui `Stat`, components/data/Stat.tsx).
--
--   HzStat { label = "Tokens today", value = "184,203", delta = 8.1, spark = series }
--
-- `delta` is percent (12.4 shows 12.4%); nil hides the pill. `tone` colours
-- the trend and the change; without one the trend follows the change's sign
-- (up or flat success, down danger). A `spark` of fewer than two points
-- shows no trend.

local HzDeltaPill = require("@self/delta_pill")
local HzSparkline = require("@self/sparkline")
local control = require("@self/control")
local icons = require("@self/icons")
local tone = require("@self/tone")

export type Props = {
	label: string?,
	value: string?,
	delta: number?,
	unit: string?,
	spark: { number }?,
	tone: tone.DesktopTone?,
	icon: icons.Name?,
}

-- hz-literal: the label icon's edge (web `[&_svg]:size-3.5`, a literal there).
local ICON = 14

local M = {}

-- The trend's tone: `tone`, else the change's sign (web `sparkTone`).
function M.spark_tone(name: tone.DesktopTone?, delta: number?): tone.DesktopTone
	return name or (if (delta or 0) >= 0 then "success" else "danger")
end

local function render(props: Props): Node
	local head: { [any]: any } = {
		gap = "$horizon.space.6",
		items = "center",
		color = "$horizon.color.fg_subtle",
	}
	if props.icon then
		table.insert(head, icons.svg(props.icon, { size = ICON, aria_hidden = true }))
	end
	table.insert(
		head,
		control.text {
			-- (zgx has no text-transform: the web's `hz-caps` upper-cases.)
			string.upper(props.label or ""),
			literal = true,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			letter_spacing = "$horizon.text.xs.caps",
			weight = "$horizon.weight.caps",
			truncate = true,
		}
	)
	local row: { [any]: any } = {
		gap = "$horizon.space.8",
		items = "baseline",
		control.text {
			props.value or "—",
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.xxl.size",
			line_height = "$horizon.text.xxl.line",
			weight = "$horizon.weight.semibold",
			color = "$horizon.color.fg",
			tabular = true,
		},
	}
	if props.unit then
		table.insert(
			row,
			control.text {
				props.unit,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_muted",
			}
		)
	end
	if props.delta ~= nil then
		table.insert(row, ui.div { ml = "auto", HzDeltaPill { delta = props.delta, tone = props.tone } })
	end
	local p: { [any]: any } = {
		gap = "$horizon.space.8",
		w_full = true,
		ui.row(head),
		ui.row(row),
	}
	if props.spark and #props.spark > 1 then
		table.insert(
			p,
			HzSparkline {
				data = props.spark,
				width = "fill",
				tone = M.spark_tone(props.tone, props.delta),
				label = false,
			}
		)
	end
	return ui.column(p)
end

M.render = render

local HzStat = ui.component(render)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzStat(props)
	end,
})
