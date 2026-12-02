-- HzStatusPill: a keycap status readout: a status icon and a mono caps
-- "LABEL · DETAIL" on a 34 tall keycap pill (web: horizon-ui `StatusPill`,
-- components/data/StatusPill.tsx, and its A2UI catalog entry; HorizonDesktop
-- has none).
--
--   HzStatusPill { status = "ok", label = "Synced", detail = "2m ago" }
--
-- Statuses: ok (success), syncing (warning, the icon turning once per
-- 2.4 s, still under reduced motion), warning, error (danger), ai (the AI
-- hue; the web's shimmering text is drawn still: docs/Gaps.md), idle.

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Status = "ok" | "syncing" | "warning" | "error" | "ai" | "idle"

export type Props = {
	status: Status?,
	label: string?,
	detail: string?,
}

local ICON: { [Status]: { glyph: icons.Name, tint: string } } = {
	ok = { glyph = "success", tint = "$horizon.color.success" },
	syncing = { glyph = "synced", tint = "$horizon.color.warning" },
	warning = { glyph = "warning", tint = "$horizon.color.warning" },
	error = { glyph = "error", tint = "$horizon.color.danger" },
	ai = { glyph = "sparkles", tint = "$horizon.color.ai_2" },
	idle = { glyph = "circle", tint = "$horizon.color.fg_subtle" },
}

-- hz-literal: the icon's 16 edge (web `size={16}`); syncing's turn, one
-- every 2.4 s (`[animation-duration:2.4s]`), literals there too.
local EDGE = 16
local TURN_MS = 2400
local TURN = 360

return ui.component(function(props: Props): Node
	local status: Status = props.status or "ok"
	local icon = ICON[status]
	assert(icon, `HzStatusPill: no status "{status}"`)
	local spin = if status == "syncing" and not ui.prefers.reduced_motion:peek()
		then ui.loop { from = 0, to = TURN, duration = TURN_MS, ease = "linear", yoyo = false }
		else nil
	local text = props.label or ""
	if props.detail ~= nil then
		text ..= ` · {props.detail}`
	end
	return ui.row(hzDepth("key", {
		shrink = 0,
		h = "$horizon.status_pill.h",
		pl = "$horizon.space.12",
		pr = "$horizon.space.16",
		gap = "$horizon.space.10",
		items = "center",
		rounded = "$radius.full",
		role = "status",
		label = text,
		icons.svg(icon.glyph, { size = EDGE, tint = icon.tint, rotate = spin, aria_hidden = true }),
		control.text {
			-- (zgx has no text-transform: the web's `hz-caps` upper-cases.)
			string.upper(text),
			literal = true,
			font = "$horizon.font.mono",
			text_size = "$horizon.status_pill.text",
			line_height = "$horizon.text.sm.line",
			letter_spacing = "$horizon.status_pill.tracking",
			weight = "$horizon.weight.caps",
			color = if status == "ai" then "$horizon.color.ai_text_2" else "$horizon.color.fg_muted",
		},
	}))
end)
