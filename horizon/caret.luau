-- HzCaret: the 2-point streaming caret: an AI-hue bar 16 tall, 2 after the
-- text, its bottom 2 below the baseline. Solid while text arrives; `idle`
-- (waiting for the first token) blinks, on for the first half of every
-- 1.05 s, unless motion is reduced. Decorative (desktop: HorizonDesktop
-- `HzCaret`, Components/AI/HzCaret.swift; web: horizon-ui `Caret`,
-- components/ai/Caret.tsx).
--
--   ui.row { ui.text { answer, text_size = "$horizon.text.md.size", … }, HzCaret {} }
--
-- It is a line box of the text it follows (`text`, a type step: default
-- "md", the desktop's), the bar placed on that line's baseline as the
-- web's inline-block is (`horizon.caret.top.*`, from Inter's metrics), so it
-- lines up beside the text in a row aligned at the start or the baseline.

local control = require("@self/control")

export type Props = {
	idle: boolean?,
	-- The type step of the text it follows: xs sm base md lg xl xxl.
	text: string?,
}

-- hz-literal: the blink, `hz-caret` 1.05 s `steps(1)`: on, then off, each
-- half (a literal there too).
local HALF_MS = 525

return ui.component(function(props: Props): Node
	local shown = ui.use_state(true)
	if props.idle and not ui.prefers.reduced_motion:peek() then
		ui.effect(function()
			local blink = anime.createTimer {
				duration = HALF_MS,
				loop = true,
				onLoop = function()
					shown:set(not shown:peek())
				end,
			}
			ui.on_cleanup(function()
				blink:cancel()
				shown:set(true)
			end)
		end)
	end
	local step = props.text or "md"
	return ui.div {
		shrink = 0,
		w = "$horizon.caret.w",
		h = `$horizon.text.{step}.line`,
		ml = "$horizon.space.2",
		aria_hidden = true,
		ui.div {
			w = "$horizon.caret.w",
			h = "$horizon.caret.h",
			y = control.points(`$horizon.caret.top.{step}`),
			bg = "$horizon.color.ai_2",
			opacity = function(): number
				return if shown:get() then 1 else 0
			end,
		},
	}
end)
