-- HzLiveDot: the pulsing live dot (web: horizon-ui `hz-live-dot`,
-- `hz-live-dot-ai`, styles/tactile.css; desktop HzLiveDot,
-- Actions/HzToolbar.swift), as HzKey shows it top right.
--
--   HzLiveDot {}                 -- the live colour
--   HzLiveDot { kind = "ai" }    -- ai_2
--
-- 7 across, a 2-point halo at 25% and an 8-point glow at 60% of its colour;
-- it pulses (to half opacity and 80% scale and back) every 2 s while shown,
-- and rests under reduced motion or static rendering (`horizon.static`).

export type Kind = "live" | "ai"
export type Props = { kind: Kind? }

local COLOR: { [Kind]: string } = { live = "live", ai = "ai_2" }

return ui.component(function(props: Props): Node
	local kind: Kind = props.kind or "live"
	local color = COLOR[kind]
	assert(color, `HzLiveDot: kind is "live" or "ai", not "{kind}"`)
	local still = ui.use_context("horizon.static", false) or ui.prefers.reduced_motion:peek()
	-- hz-literal: half the period (a yoyo's leg), no size.
	local half = (ui.theme.get("horizon.live_dot.period") :: number) / 2
	local ease = ui.theme.get("horizon.ease.in_out") :: string
	-- hz-literal: the web's keyframes (50%: opacity .5, scale .8), literals there too.
	local opacity = if still then 1 else ui.loop { from = 1, to = 0.5, duration = half, ease = ease, yoyo = true }
	local scale = if still then 1 else ui.loop { from = 1, to = 0.8, duration = half, ease = ease, yoyo = true }
	return ui.div {
		aria_hidden = true,
		w = "$horizon.live_dot.size",
		h = "$horizon.live_dot.size",
		shrink = 0,
		rounded = "$radius.full",
		bg = `$horizon.color.{color}`,
		shadow = `$horizon.depth.live_dot_{kind}`,
		opacity = opacity,
		scale = scale,
	}
end)
