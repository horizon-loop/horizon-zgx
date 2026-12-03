-- HzLoader: HorizonUI's own busy indicators with a shimmering label (web:
-- horizon-ui `Loader`, components/feedback/Loader.tsx; desktop HzLoader).
--
--   HzLoader { label = "Loading workspace" }                     -- wave, accent
--   HzLoader { variant = "orbit", tone = "ai", label = "Thinking" }
--
-- `variant`: `wave` (four 3 × 14 bars), `dots` (three 6-point dots),
-- `orbit` (two dots circling an 18-point ring in `line_strong`) or `arc` (a
-- three-quarter arc over an 18-point `hover_2` ring); `tone` `accent` (the
-- accent fill and stroke) or `ai` (the AI gradient fill, the `ai_2`
-- stroke). The label, 10 after in `text.sm`, is the web's busy text: muted
-- ink a lighter band sweeps across (`fg_subtle` under an `fg` band for
-- accent; for ai, `fg_muted` through the three AI inks). While shown the
-- bars rise and fall and the dots pulse in turn, the orbit and arc turn,
-- and the band sweeps, each at the web's period; under reduced motion or
-- static rendering (`horizon.static`: the gallery, a mock) all rest in the
-- web's reduced-motion pose (bars and dots full, unturned, the band off the
-- accent label, the ai label's gradient at its start). A `status` region,
-- named by its label.

local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Variant = "wave" | "dots" | "orbit" | "arc"
export type Tone = "accent" | "ai"
export type Props = {
	variant: Variant?,
	label: string?,
	tone: Tone?,
}

-- hz-literal: CSS's `ease-in-out` (the wave and dot keyframes' timing),
-- the wave's low pose (`scaleY(0.35)`, `opacity: 0.5`), the dots' (`opacity:
-- 0.45`, `scale(0.8)`), the orbit's trailing dot (`opacity-60`), a full
-- turn: literals in motion.css and Loader.tsx too.
local EASE = "cubicBezier(0.42, 0, 0.58, 1)"
local WAVE_LOW = { scale = 0.35, opacity = 0.5 }
local DOT_LOW = { scale = 0.8, opacity = 0.45 }
local TRAIL = 0.6
local TURN = 360
-- hz-literal: rows of each graphic (Loader.tsx BAR_DELAY, DOT_DELAY), the
-- half of a box, and a second's milliseconds.
local BARS = 4
local DOTS = 3
local HALF = 2
local MS = 1000

-- The arc (Loader.tsx: r 7.25, stroke 2 in an 18 box): the ring, and the
-- 75-of-100 dash from three o'clock round to twelve, as a path.
local RING = [[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 18 18" fill="none"><circle cx="9" cy="9" r="7.25" stroke="currentColor" stroke-width="2"/></svg>]]
local ARC = [[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 18 18" fill="none"><path d="M16.25 9A7.25 7.25 0 1 1 9 1.75" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg>]]

-- The busy text's sweep (`hz-shimmer-text`, `hz-ai-shimmer`) recolouring
-- the label's glyphs: a gradient over a multiple of the text's width whose
-- position runs 200% to -200% each period (linear). Phase-shifted so that
-- time 0 (a stopped clock, reduced motion) is the web's rest pose,
-- position 0. Built once the theme gives the period.
local SOURCE: { [Tone]: string } = {
	-- `linear-gradient(90deg, fg_muted, ai_text_1 35%, ai_text_2 50%,
	-- ai_text_3 65%, fg_muted)` at 300% of the width.
	ai = [[
fn premul(c: vec4<f32>) -> vec4<f32> { return vec4<f32>(c.rgb * c.a, c.a); }
fn layer(input: LayerInput) -> vec4<f32> {
	let w = max(input.size.x, 1.0);
	let pos = 2.0 - 4.0 * fract(input.time / PERIOD + 0.5);
	let u = fract((input.p.x + 2.0 * w * pos) / (3.0 * w));
	let m = premul(input.params[0]);
	let a = premul(input.params[1]);
	let b = premul(input.params[2]);
	let c = premul(input.params[3]);
	var p = mix(c, m, (u - 0.65) / 0.35);
	if (u < 0.35) { p = mix(m, a, u / 0.35); }
	else if (u < 0.5) { p = mix(a, b, (u - 0.35) / 0.15); }
	else if (u < 0.65) { p = mix(b, c, (u - 0.5) / 0.15); }
	return vec4<f32>(p.rgb / max(p.a, 0.00001), p.a * input.color.a);
}]],
	-- `linear-gradient(90deg, fg_subtle, fg_subtle 40%, fg 50%, fg_subtle
	-- 60%, fg_subtle)` at 250% of the width.
	accent = [[
fn premul(c: vec4<f32>) -> vec4<f32> { return vec4<f32>(c.rgb * c.a, c.a); }
fn layer(input: LayerInput) -> vec4<f32> {
	let w = max(input.size.x, 1.0);
	let pos = 2.0 - 4.0 * fract(input.time / PERIOD + 0.5);
	let u = fract((input.p.x + 1.5 * w * pos) / (2.5 * w));
	let k = clamp(1.0 - abs(u - 0.5) / 0.1, 0.0, 1.0);
	let p = mix(premul(input.params[0]), premul(input.params[1]), k);
	return vec4<f32>(p.rgb / max(p.a, 0.00001), p.a * input.color.a);
}]],
}
local shaders: { [Tone]: any } = {}

local function shader(tone: Tone): any
	local made = shaders[tone]
	if made == nil then
		local token = if tone == "ai" then "horizon.loader.ai_shimmer_ms" else "horizon.loader.shimmer_ms"
		local period = string.format("%.3f", (ui.theme.get(token) :: number) / MS)
		made = ui.layer_shader((string.gsub(SOURCE[tone], "PERIOD", period)))
		shaders[tone] = made
	end
	return made
end

-- A dot's or bar's fill in the tone (web TONE_FILL: `bg-hz-accent`,
-- `bg-hz-ai`).
local function fill(tone: Tone, p: { [any]: any }): { [any]: any }
	if tone == "ai" then
		for k, v in hzDepth.ai_fill() do
			p[k] = v
		end
	else
		p.bg = "$horizon.color.accent"
	end
	p.rounded = "$radius.full"
	p.shrink = 0
	return p
end

-- A 0-to-1 state running back and forth (`alternate`) every `ms` after
-- `delay`, from `rest` until it starts, owned by the component while it
-- shows; nil when still.
local function swing(moving: boolean, ms: number, delay: number, rest: number): any
	if not moving then
		return nil
	end
	local t = ui.use_state(rest)
	ui.effect(function()
		local running = anime.animate(t, {
			value = { 0, 1 },
			duration = ms,
			delay = delay,
			ease = EASE,
			loop = true,
			alternate = true,
		})
		ui.on_cleanup(function()
			running:cancel()
		end)
	end)
	return t
end

-- `at0` at 0 and `at1` at 1, following `t`; nil (the property's own) when
-- still.
local function between(t: any, at0: number, at1: number): any
	if t == nil then
		return nil
	end
	return ui.map(t, { from = { 0, 1 }, to = { at0, at1 } })
end

-- (The wave's keyframes run low → full, alternating: it rests full until
-- its delay passes, as the web's bars do.)
local Bar = ui.component(function(props: { tone: Tone, index: number, moving: boolean }): Node
	local t = swing(
		props.moving,
		ui.theme.get("horizon.loader.wave_ms") :: number,
		(props.index - 1) * (ui.theme.get("horizon.loader.bar_delay") :: number),
		1
	)
	return ui.div(fill(props.tone, {
		w = "$horizon.loader.bar_w",
		h = "$horizon.loader.bar_h",
		scale_y = between(t, WAVE_LOW.scale, 1),
		opacity = between(t, WAVE_LOW.opacity, 1),
	}))
end)

-- (The dot's keyframes run full → low → full over the period: a swing of
-- half the period each way, starting full.)
local Dot = ui.component(function(props: { tone: Tone, index: number, moving: boolean }): Node
	local t = swing(
		props.moving,
		(ui.theme.get("horizon.loader.dots_ms") :: number) / HALF,
		(props.index - 1) * (ui.theme.get("horizon.loader.dot_delay") :: number),
		0
	)
	return ui.div(fill(props.tone, {
		w = "$horizon.loader.dot",
		h = "$horizon.loader.dot",
		scale = between(t, 1, DOT_LOW.scale),
		opacity = between(t, 1, DOT_LOW.opacity),
	}))
end)

local function turning(moving: boolean): any
	if not moving then
		return nil
	end
	return ui.loop {
		from = 0,
		to = TURN,
		duration = ui.theme.get("horizon.loader.spin_ms") :: number,
		ease = "linear",
		yoyo = false,
	}
end

local function graphic(variant: Variant, tone: Tone, moving: boolean): Node
	if variant == "wave" then
		local row: { [any]: any } = { h = "$horizon.loader.bar_h", gap = "$horizon.loader.bar_gap", items = "center" }
		for i = 1, BARS do
			table.insert(row, Bar { tone = tone, index = i, moving = moving })
		end
		return ui.row(row)
	elseif variant == "dots" then
		local row: { [any]: any } = { gap = "$horizon.space.4", items = "center" }
		for i = 1, DOTS do
			table.insert(row, Dot { tone = tone, index = i, moving = moving })
		end
		return ui.row(row)
	elseif variant == "orbit" then
		local edge = control.points("$horizon.loader.orbit")
		local dot = control.points("$horizon.loader.dot")
		local function orbiter(top: boolean): Node
			return ui.div(fill(tone, {
				absolute = true,
				left = (edge - dot) / HALF,
				top = if top then -dot / HALF else nil,
				bottom = if top then nil else -dot / HALF,
				w = dot,
				h = dot,
				opacity = if top then nil else TRAIL,
			}))
		end
		return ui.div {
			w = edge,
			h = edge,
			shrink = 0,
			relative = true,
			rounded = "$radius.full",
			outline = 1,
			outline_color = "$horizon.color.line_strong",
			ui.div {
				absolute = true,
				left = 0,
				top = 0,
				w = edge,
				h = edge,
				rotate = turning(moving),
				orbiter(true),
				orbiter(false),
			},
		}
	end
	assert(variant == "arc", `HzLoader: variant is "wave", "dots", "orbit" or "arc", not "{variant}"`)
	local edge = control.points("$horizon.loader.arc")
	return ui.div {
		w = edge,
		h = edge,
		shrink = 0,
		relative = true,
		rotate = turning(moving),
		ui.svg { code = RING, w = edge, h = edge, tint = "$horizon.color.hover_2" },
		ui.svg {
			code = ARC,
			absolute = true,
			left = 0,
			top = 0,
			w = edge,
			h = edge,
			tint = if tone == "ai" then "$horizon.color.ai_2" else "$horizon.color.accent",
		},
	}
end

local function label(text: string, tone: Tone, moving: boolean): Node
	local p: { [any]: any } = {
		text,
		literal = true,
		wrap = false,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.sm.size",
		line_height = "$horizon.text.sm.line",
		color = if tone == "ai" then "$horizon.color.fg_muted" else "$horizon.color.fg_subtle",
	}
	-- At rest the accent label is plain fg_subtle (the band is off it); the
	-- ai label keeps its gradient.
	if moving or tone == "ai" then
		p.layer_shader = shader(tone)
		p.layer_params = if tone == "ai"
			then {
				"$horizon.color.fg_muted",
				"$horizon.color.ai_text_1",
				"$horizon.color.ai_text_2",
				"$horizon.color.ai_text_3",
			}
			else { "$horizon.color.fg_subtle", "$horizon.color.fg" }
		-- (Stopped, a drive that still binds every row's colour: Gaps.md.)
		p.layer_clock = moving
	end
	return control.text(p)
end

return ui.component(function(props: Props): Node
	local variant: Variant = props.variant or "wave"
	local tone: Tone = props.tone or "accent"
	assert(tone == "accent" or tone == "ai", `HzLoader: tone is "accent" or "ai", not "{tone}"`)
	local moving = not (ui.use_context("horizon.static", false) or ui.prefers.reduced_motion:peek())
	local row: { [any]: any } = {
		role = "status",
		label = props.label or "Loading",
		items = "center",
		gap = "$horizon.space.10",
		shrink = 0,
		ui.row { aria_hidden = true, shrink = 0, items = "center", graphic(variant, tone, moving) },
	}
	if props.label then
		table.insert(row, label(props.label, tone, moving))
	end
	return ui.row(row)
end)
