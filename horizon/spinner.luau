-- HzSpinner: the indeterminate arc (web: horizon-ui `Spinner`,
-- components/actions/Spinner.tsx; desktop HzSpinner, Actions/HzButton.swift).
--
--   HzSpinner {}                               -- 14, the text colour around it
--   HzSpinner { size = 16, tone = "ai" }
--
-- A 20% ring and a quarter arc, stroke 2 in a 16 box, scaled to `size`; it
-- turns once each 0.8 s while shown, and rests (the arc from 12 to 3
-- o'clock) under reduced motion or static rendering (a gallery, a mock:
-- `provide = { ["horizon.static"] = true }`, the native hzStaticRendering).
-- Decorative: the busy control it sits in names itself.

local control = require("@self/control")

export type Tone = "current" | "accent" | "ai"
export type Props = { size: number?, tone: Tone? }

local TINT: { [Tone]: string } = {
	current = "currentColor",
	accent = "$horizon.color.accent",
	ai = "$horizon.color.ai_2",
}

local ARC = [[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16" fill="none"><circle cx="8" cy="8" r="6" stroke="currentColor" stroke-opacity="0.2" stroke-width="2"/><path d="M8 2a6 6 0 0 1 6 6" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg>]]

return ui.component(function(props: Props): Node
	local tone: Tone = props.tone or "current"
	assert(TINT[tone], `HzSpinner: tone is "current", "accent" or "ai", not "{tone}"`)
	local still = ui.use_context("horizon.static", false) or ui.prefers.reduced_motion:peek()
	local edge = props.size or (control.metric("horizon.spinner") :: number)
	-- hz-literal: one turn each 0.8 s (web hz-animate-spin, a literal there too).
	local turn = if still then nil else ui.loop { from = 0, to = 360, duration = 800, ease = "linear", yoyo = false }
	return ui.svg {
		code = ARC,
		w = edge,
		h = edge,
		shrink = 0,
		aria_hidden = true,
		tint = TINT[tone],
		rotate = turn,
	}
end)
