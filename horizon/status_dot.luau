-- HzStatusDot: the 8-point status indicator, with an optional label (desktop
-- `HzStatusDot`, Components/Feedback/HzProgressBar.swift; web: horizon-ui
-- `StatusDot`, components/data/StatusDot.tsx).
--
--   HzStatusDot { status = "syncing", label = "Syncing" }
--
-- The dot is the status's tone fill (tone.luau `desktop`, web TONE_FILL):
-- idle a quiet fg_subtle, running accent, success, warning and syncing
-- warning, error danger, ai the ai gradient. The live statuses' pulsing ring
-- (web `hz-animate-ring-pulse`, a loop) is not drawn: idle costs nothing
-- (docs/Gaps.md); `pulse` is accepted for the API's sake. A label follows
-- 6 after in text.sm fg_muted; without one the dot names itself (role
-- image, the status).

local control = require("@self/control")
local hzDepth = require("@self/depth")
local tone = require("@self/tone")

export type Status = "idle" | "running" | "success" | "warning" | "error" | "ai" | "syncing"

export type Props = {
	status: Status?,
	label: string?,
	pulse: boolean?,
}

local TONE: { [Status]: tone.DesktopTone } = {
	idle = "neutral",
	running = "accent",
	success = "success",
	warning = "warning",
	syncing = "warning",
	error = "danger",
	ai = "ai",
}

return ui.component(function(props: Props): Node
	local status: Status = props.status or "running"
	local name = TONE[status]
	assert(name, `HzStatusDot: no status "{status}"`)
	local dot: { [any]: any } = {
		w = "$horizon.status_dot",
		h = "$horizon.status_dot",
		shrink = 0,
		rounded = "$radius.full",
		aria_hidden = true,
		class = "hz-status-dot",
	}
	if status == "idle" then
		dot.bg = "$horizon.color.fg_subtle"
	elseif status == "ai" then
		for k, v in hzDepth.ai_fill() do
			dot[k] = v
		end
	else
		dot.bg = tone.desktop(name).fill
	end
	if not props.label then
		return ui.row { shrink = 0, role = "image", label = status, ui.div(dot) }
	end
	return ui.row {
		shrink = 0,
		items = "center",
		gap = "$horizon.space.6",
		ui.div(dot),
		control.text {
			props.label,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			color = "$horizon.color.fg_muted",
		},
	}
end)
