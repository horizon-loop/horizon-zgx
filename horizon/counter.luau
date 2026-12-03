-- HzCounter: a compact count bubble for tabs, lists and notifications (web:
-- horizon-ui `Counter`, components/data/Counter.tsx; desktop
-- `HzCountBubble`, Shell/HzShellSupport.swift, internal there).
--
--   HzCounter { count = 3 }
--   HzCounter { count = 120, tone = "danger" }     -- "99+"
--
-- A pill `horizon.counter.h` tall and at least as wide, 4 in at the sides,
-- the count in 10-point semibold tabular figures; above `max` it reads
-- `max+`. Tones (web lib/tone.ts): neutral is muted ink on the hover_2 tint,
-- accent and danger the solid fill with the on-fill text. Not interactive;
-- read as its text.

local control = require("@self/control")
local tone = require("@self/tone")

export type Tone = "neutral" | "accent" | "danger"
export type Props = { count: number?, max: number?, tone: Tone? }

-- How a host draws it beyond the web's props: `small`, the dock bar badge's
-- size (web DockBar `h-3.5 min-w-3.5 px-0.5`); `hidden`, kept from
-- assistive technology where its owner already says the count.
export type Options = { small: boolean?, hidden: boolean? }

-- hz-literal: the web Counter's default `max`, a count.
local MAX = 99

local TONES = { neutral = true, accent = true, danger = true }

local M = {}

function M.render(props: Props, opts: Options?): Node
	local o: Options = opts or {}
	local name: Tone = props.tone or "neutral"
	assert(TONES[name], `HzCounter: tone is "neutral", "accent" or "danger", not "{name}"`)
	local palette = tone.desktop(name)
	local count = props.count or 0
	local max = props.max or MAX
	local text = if count > max then `{max}+` else tostring(count)
	local side = if o.small then "$horizon.shell.counter.dock" else "$horizon.counter.h"
	return ui.row {
		aria_hidden = o.hidden or nil,
		h = side,
		min_w = side,
		px = if o.small then "$horizon.space.2" else "$horizon.space.4",
		shrink = 0,
		items = "center",
		justify = "center",
		rounded = "$radius.full",
		bg = if name == "neutral" then palette.tint else palette.fill,
		control.text {
			text,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.counter.text",
			line_height = "$horizon.counter.text",
			weight = "$horizon.weight.semibold",
			tabular = true,
			color = if name == "neutral" then palette.fg else palette.on_fill,
		},
	}
end

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return M.render(props)
	end,
})
