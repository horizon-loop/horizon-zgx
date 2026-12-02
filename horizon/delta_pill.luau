-- HzDeltaPill: a metric value with its change: a 20 tall pill on the hover
-- tint, the optional value in mono xs, then an arrow and the percentage in
-- xs medium tabular, coloured by `tone` or the sign (up success, down
-- danger, zero neutral with no arrow). The ai tone puts its hue on the arrow
-- and keeps the text ink (desktop: HorizonDesktop `HzDeltaPill`,
-- Components/Data/HzDeltaPill.swift; web: horizon-ui `DeltaPill`,
-- components/data/DeltaPill.tsx).
--
--   HzDeltaPill { value = "1.2k", delta = 12.4 }   -- 1.2k ↑ 12.4%
--
-- `delta` is a change in percent, not a fraction: 12.4 shows 12.4%.

local control = require("@self/control")
local icons = require("@self/icons")
local tone = require("@self/tone")

export type Props = {
	value: string?,
	delta: number?,
	tone: tone.DesktopTone?,
}

export type Direction = "up" | "down" | "flat"

local M = {}

-- Which way `delta` went.
function M.direction(delta: number): Direction
	return if delta > 0 then "up" elseif delta < 0 then "down" else "flat"
end

-- The tone a change shows when none is given.
local SIGN: { [Direction]: tone.DesktopTone } = { up = "success", down = "danger", flat = "neutral" }

-- hz-literal: one decimal, halves away from zero, as JS `toFixed(1)` prints
-- it (`Math.abs(delta).toFixed(1)%`); the arrow's 12 edge (web `size={12}`).
local function percent(delta: number): string
	return string.format("%.1f%%", math.floor(math.abs(delta) * 10 + 0.5) / 10)
end
local ARROW = 12

M.percent = percent

local function render(props: Props): Node
	local delta = props.delta or 0
	local direction = M.direction(delta)
	local colors = tone.desktop(props.tone or SIGN[direction])
	local change: { [any]: any } = {
		gap = "$horizon.space.2",
		items = "center",
		color = colors.fg,
	}
	if direction ~= "flat" then
		table.insert(
			change,
			icons.svg(if direction == "up" then "arrowUp" else "arrowDown", {
				size = ARROW,
				tint = if props.tone == "ai" then tone.desktop("ai").glyph else colors.fg,
				aria_hidden = true,
			})
		)
	end
	table.insert(
		change,
		control.text {
			percent(delta),
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			weight = "$horizon.weight.medium",
			tabular = true,
		}
	)
	local p: { [any]: any } = {
		shrink = 0,
		h = "$horizon.delta.h",
		px = "$horizon.space.8",
		gap = "$horizon.space.6",
		items = "center",
		rounded = "$radius.full",
		bg = "$horizon.color.hover",
		role = "img",
	}
	local spoken = { percent(delta) }
	if direction ~= "flat" then
		table.insert(spoken, 1, direction)
	end
	if props.value and props.value ~= "" then
		table.insert(spoken, 1, props.value)
		table.insert(
			p,
			control.text {
				props.value,
				literal = true,
				font = "$horizon.font.mono",
				text_size = "$horizon.text.xs.size",
				line_height = "$horizon.text.xs.line",
				tabular = true,
				color = "$horizon.color.fg",
			}
		)
	end
	p.label = table.concat(spoken, " ")
	table.insert(p, ui.row(change))
	return ui.row(p)
end

M.render = render

local HzDeltaPill = ui.component(render)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzDeltaPill(props)
	end,
})
