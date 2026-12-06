-- HzProgressBar: a determinate or indeterminate bar: a pill track in
-- hover_2 and the fill in the tone (ink when determinate, accent when
-- indeterminate). A determinate fill eases to a new value over
-- `horizon.duration.3`; the indeterminate fill is 2/5 of the track and
-- sweeps across it every 1.3 s, resting at the start under reduced motion
-- (desktop: HorizonDesktop `HzProgressBar`,
-- Components/Feedback/HzProgressBar.swift; web: horizon-ui `ProgressBar`
-- without its label row, components/feedback/Progress.tsx).
--
--   HzProgressBar { value = 62 }
--   HzProgressBar { value = nil, size = "xs" }      -- indeterminate
--   HzProgressBar { value = done, total = steps, tone = "success", label = "Upload" }
--
-- `value` is a number, a state or a function (nil: indeterminate); `label`
-- names the bar for assistive technology (default "Progress"). The bar is
-- as wide as its parent allows.
--
-- HzProgressRing: the circular one (web `ProgressRing`, the same file; the
-- desktop draws it only inside HzContextMeter, `HzContextRing`). A hover_2
-- track and a round-capped arc from 12 o'clock, clockwise, `stroke` wide on
-- a `size` square; the centre shows the rounded percentage.
--
--   HzProgressRing { value = 72 }
--   HzProgressRing { value = used, size = 16, stroke = 2, tone = "warning", center = false }
--   HzProgressRing { tone = "ai" }                   -- indeterminate: a turning quarter arc
--
-- `value`, `total` and `label` as the bar's; `center` nil shows the
-- percentage (nothing while indeterminate), false nothing, a string or a
-- node replaces it. The arc eases to a new value over `horizon.duration.3`
-- (never as it mounts); the indeterminate arc turns once each 0.8 s while
-- shown and rests under reduced motion or static rendering.

local control = require("@self/control")
local hzDepth = require("@self/depth")
local tone = require("@self/tone")

export type Size = "xs" | "sm" | "md"

export type Props = {
	value: any?,
	total: number?,
	tone: tone.DesktopTone?,
	size: Size?,
	label: string?,
}

-- hz-literal: the web's defaults and sweep, literals there too: max 100;
-- the indeterminate fill's 2/5 of the track, sliding from -100% to 250% of
-- its own width every 1.3 s (hz-indeterminate); percent for the reading.
local TOTAL = 100
local SWEEP = 0.4
local FROM, TO = -1, 2.5
local SWEEP_MS = 1300
local PERCENT = 100

-- Paints `p` with a fill of `fill` (a colour token), or the AI gradient for
-- the ai tone (web TONE_FILL `bg-hz-ai`). Returns `p`.
local function paint(p: { [any]: any }, fill: string, ai: boolean): { [any]: any }
	if ai then
		for k, v in hzDepth.ai_fill() do
			p[k] = v
		end
	else
		p.bg = fill
	end
	return p
end

-- The indeterminate fill: owns its sweep while it shows.
local Sweep = ui.component(function(props: { fill: string, ai: boolean }): Node
	local width = ui.use_state(0)
	local t = ui.use_state(0)
	-- Under reduced motion it rests at the track's start, in view (the web's
	-- 1 ms run drops back to no transform).
	local still = ui.prefers.reduced_motion:peek()
	if not still then
		ui.effect(function()
			local sweeping = anime.animate(t, {
				value = 1,
				duration = SWEEP_MS,
				ease = ui.theme.get("horizon.ease.in_out") :: string,
				loop = true,
			})
			ui.on_cleanup(function()
				sweeping:cancel()
			end)
		end)
	end
	return ui.div(paint({
		absolute = true,
		left = 0,
		top = 0,
		bottom = 0,
		w = `{SWEEP * PERCENT}%`,
		rounded = "$radius.full",
		on_resize = function(size)
			width:set(size.w)
		end,
		x = if still
			then 0
			else ui.map(t, {
				from = { 0, 1 },
				to = {
					function(): number
						return width:get() * FROM
					end,
					function(): number
						return width:get() * TO
					end,
				},
			}),
	}, props.fill, props.ai))
end)

local function render(props: Props): Node
	local total = props.total or TOTAL
	local function value(): number?
		return control.value(props.value)
	end
	local function fraction(): number
		local v = value()
		if v == nil or total <= 0 then
			return 0
		end
		return math.clamp(v, 0, total) / total
	end
	-- The fill's width, eased to a new value as it changes (web `transition:
	-- width 260ms`); set at once as it mounts.
	local shown = ui.use_state(fraction())
	ui.effect(function()
		local target = fraction()
		if shown:peek() == target then
			return
		end
		local motion = control.motion("horizon.duration.3", "horizon.ease.out")
		if not motion then
			shown:set(target)
			return
		end
		local moving = anime.animate(shown, { value = target, duration = motion.duration, ease = motion.ease })
		ui.on_cleanup(function()
			moving:cancel()
		end)
	end)
	local function indeterminate(): boolean
		return value() == nil
	end
	-- (zgx has no `progressbar` role: an image named with its reading, as
	-- the desktop's accessibility value says it; docs/Gaps.md.)
	local name = props.label or "Progress"
	return ui.div {
		role = "img",
		label = function(): string
			if value() == nil then
				return `{name}, in progress`
			end
			return `{name}, {math.round(fraction() * PERCENT)} percent`
		end,
		relative = true,
		w_full = true,
		h = `$horizon.progress.{props.size or "sm"}`,
		rounded = "$radius.full",
		overflow = "hidden",
		bg = "$horizon.color.hover_2",
		-- (Placed against the track: `show` wraps what it shows in a box of
		-- its own, which a percentage height would measure.)
		ui.show(function(): boolean
			return not indeterminate()
		end, ui.div(paint({
			absolute = true,
			left = 0,
			top = 0,
			bottom = 0,
			w = function(): string
				return `{shown:get() * PERCENT}%`
			end,
			rounded = "$radius.full",
		}, tone.desktop(props.tone or "neutral").fill, props.tone == "ai"))),
		ui.show(indeterminate, Sweep { fill = tone.desktop(props.tone or "accent").fill, ai = props.tone == "ai" }),
	}
end

local HzProgressBar = ui.component(render)

-- hz-literal: the web ring's defaults (`size = 32`, `stroke = 3`), its
-- centre's type (`max(9, min(13, size * 0.3))` px), the indeterminate
-- arc's quarter and its turn (hz-animate-spin, 0.8 s); literals there too.
local RING_SIZE, RING_STROKE = 32, 3
local CENTER_MIN, CENTER_MAX, CENTER_SCALE = 9, 13, 0.3
local QUARTER = 0.25
local TURN_MS, TURN = 800, 360
-- hz-literal: where the AI gradient's middle colour sits (ai_2 at 55%), and
-- a stop's offset and opacity (its 1st and 2nd), as HzSparkline's.
local AI_MID = "0.55"
local AI_LAYERS: { { tint: string, stops: { { string } }? } } = {
	{ tint = "$horizon.color.ai_1", stops = nil },
	{ tint = "$horizon.color.ai_2", stops = { { "0", "0" }, { AI_MID, "1" }, { "1", "1" } } },
	{ tint = "$horizon.color.ai_3", stops = { { "0", "0" }, { AI_MID, "0" }, { "1", "1" } } },
}

-- hz-literal: SVG markup (the arc starts at 12 o'clock, rotated -90°).
-- A circle of the ring in `currentColor`: the whole track, or an arc of
-- `fraction` from 12 o'clock (round caps), its opacity along the web's
-- diagonal gradient by `stops` (nil: solid).
local function circle(size: number, stroke: number, fraction: number?, stops: { { string } }?): string
	local c = size / 2 -- hz-literal: the middle
	local r = (size - stroke) / 2 -- hz-literal: the stroke's middle
	local paint, defs, dash = "currentColor", "", ""
	if stops then
		local s = {}
		for _, stop in stops do
			table.insert(s, `<stop offset="{stop[1]}" stop-color="currentColor" stop-opacity="{stop[2]}"/>`)
		end
		defs = `<defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1">{table.concat(s)}</linearGradient></defs>`
		paint = "url(#g)"
	end
	if fraction then
		local length = 2 * math.pi * r -- hz-literal: a circle's circumference
		dash = ` stroke-linecap="round" stroke-dasharray="{fraction * length} {length}" transform="rotate(-90 {c} {c})"`
	end
	return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}" fill="none">{defs}<circle cx="{c}" cy="{c}" r="{r}" stroke="{paint}" stroke-width="{stroke}"{dash}/></svg>`
end

export type RingProps = {
	value: any?,
	total: number?,
	size: number?,
	stroke: number?,
	tone: tone.DesktopTone?,
	label: string?,
	center: (string | Node | boolean)?,
}

local HzProgressRing = ui.component(function(props: RingProps): Node
	local total = props.total or TOTAL
	local size = props.size or RING_SIZE
	local stroke = props.stroke or RING_STROKE
	local function value(): number?
		return control.value(props.value)
	end
	local function fraction(): number
		local v = value()
		if v == nil or total <= 0 then
			return 0
		end
		return math.clamp(v, 0, total) / total
	end
	local indeterminate = value() == nil
	local name: tone.DesktopTone = props.tone or (if indeterminate then "accent" else "neutral")
	local still = ui.use_context("horizon.static", false) or ui.prefers.reduced_motion:peek()
	-- The arc's fraction, eased to a new value (web `transition:
	-- stroke-dashoffset 260ms`); set at once as it mounts.
	local shown = ui.use_state(fraction())
	ui.effect(function()
		local target = fraction()
		if shown:peek() == target then
			return
		end
		local motion = control.motion("horizon.duration.3", "horizon.ease.out")
		if not motion then
			shown:set(target)
			return
		end
		local moving = anime.animate(shown, { value = target, duration = motion.duration, ease = motion.ease })
		ui.on_cleanup(function()
			moving:cancel()
		end)
	end)
	-- (`code` takes a string; `src` follows a function: the markup as a
	-- `code:` source, rebuilt as the arc eases.)
	local function arc(stops: { { string } }?): () -> string
		return function(): string
			return "code:" .. circle(size, stroke, if value() == nil then QUARTER else shown:get(), stops)
		end
	end
	local layers = if name == "ai" then AI_LAYERS else { { tint = tone.desktop(name).fill, stops = nil } }
	local ring: { [any]: any } = {
		w = size,
		h = size,
		shrink = 0,
		rotate = if indeterminate and not still
			then ui.loop { from = 0, to = TURN, duration = TURN_MS, ease = "linear", yoyo = false }
			else nil,
		ui.svg { code = circle(size, stroke, nil, nil), w = size, h = size, tint = "$horizon.color.hover_2" },
	}
	for _, layer in layers do
		table.insert(
			ring,
			ui.show(function(): boolean
				return value() == nil or shown:get() > 0
			end, ui.svg { src = arc(layer.stops), w = size, h = size, tint = layer.tint })
		)
	end
	local box: { [any]: any } = {
		w = size,
		h = size,
		shrink = 0,
		items = "center",
		justify = "center",
		-- (zgx has no `progressbar` role: an image named with its reading,
		-- as HzProgressBar.)
		role = "img",
		label = function(): string
			local name_ = props.label or "Progress"
			if value() == nil then
				return `{name_}, in progress`
			end
			return `{name_}, {math.round(fraction() * PERCENT)} percent`
		end,
		ui.overlay(ring),
	}
	local center = props.center
	if center == nil and not indeterminate then
		center = function(): string
			return `{math.round(fraction() * PERCENT)}%`
		end
	end
	if type(center) == "string" or type(center) == "function" then
		-- The web's centre: medium, tabular, fg, at a size of the ring's own
		-- on the root's line (text.base), its baseline Chrome's.
		local px = math.max(CENTER_MIN, math.min(CENTER_MAX, size * CENTER_SCALE))
		local line = control.metric("horizon.text.base.line") :: number
		center = ui.text {
			center,
			literal = true,
			wrap = false,
			aria_hidden = true,
			font = "$horizon.font.sans",
			text_size = ui.raw(px, "ProgressRing's centre: max(9, min(13, size × 0.3)) px, the web's computed size"),
			line_height = "$horizon.text.base.line",
			weight = "$horizon.weight.medium",
			tabular = true,
			color = "$horizon.color.fg",
			y = control.baseline_shift("sans", px, line),
		}
	end
	if center and center ~= true then
		box[1] = ui.overlay { w = size, h = size, items = "center", justify = "center", box[1], center :: Node }
	end
	return ui.row(box)
end)

return setmetatable({ render = render, Ring = HzProgressRing }, {
	__call = function(_, props: Props): Node
		return HzProgressBar(props)
	end,
})
