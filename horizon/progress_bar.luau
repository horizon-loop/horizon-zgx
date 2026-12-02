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

return setmetatable({ render = render }, {
	__call = function(_, props: Props): Node
		return HzProgressBar(props)
	end,
})
