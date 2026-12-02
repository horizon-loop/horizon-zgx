-- HzTag: a status label, a capsule in its tone's tint with the text in the
-- tone's ink and an optional leading dot; not interactive (native:
-- HorizonMobile `HzTag`, Components/HzControls.swift; desktop sizes from
-- `HzBadge` md, web `Badge` soft).
--
--   HzTag { text = "Passing", tone = "ok", dot = true }
--
-- Tones: neutral ok risk warn accent ai (native), success warning danger
-- info (desktop); see tone.luau.

local control = require("@self/control")
local tone = require("@self/tone")

export type Props = {
	text: string,
	tone: tone.Tone?,
	dot: boolean?,
}

return ui.component(function(props: Props): Node
	local colors = tone.of(props.tone or "neutral")
	local p: { [any]: any } = {
		shrink = 0,
		h = "$horizon.badge.h",
		px = "$horizon.badge.px",
		gap = "$horizon.badge.gap",
		items = "center",
		rounded = "$radius.full",
		bg = colors.tint,
		color = colors.fg,
	}
	if props.dot then
		table.insert(
			p,
			ui.div {
				w = "$horizon.dot",
				h = "$horizon.dot",
				shrink = 0,
				rounded = "$radius.full",
				bg = colors.fg,
				aria_hidden = true,
			}
		)
	end
	table.insert(
		p,
		control.text {
			props.text,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			weight = "$horizon.weight.medium",
		}
	)
	return ui.row(p)
end)
