-- HzBadge: a small status label, a pill of xs medium text with an optional
-- leading icon 4 before it (desktop: HorizonDesktop `HzBadge`,
-- Components/Data/HzBadge.swift; web: horizon-ui `Badge`,
-- components/data/Badge.tsx). Not interactive.
--
--   HzBadge { text = "Beta" }
--   HzBadge { text = "Failed", tone = "danger", variant = "solid", size = "sm", icon = "error" }
--
-- Variants: `soft` (the tone's tint with its text, the default), `solid`
-- (the tone's fill with the text on it; ai paints the AI gradient) and
-- `outline` (a 1-point ring in the tone with its text). The ai tone keeps
-- body text and shows its hue on the icon only. Tones are the desktop's
-- (tone.luau `desktop`); HzTag is the native's status label.

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")
local tone = require("@self/tone")

export type Variant = "solid" | "soft" | "outline"
export type Size = "sm" | "md"

export type Props = {
	text: string,
	tone: tone.DesktopTone?,
	variant: Variant?,
	size: Size?,
	icon: icons.Name?,
	-- A node in the icon's place (web Badge children before the text: the
	-- live view's LIVE dot). Web data step (ZgxWebData).
	leading: Node?,
}

-- Per size (Badge.tsx SIZE): height, side padding, icon edge.
local SIZE = {
	sm = { h = "$horizon.badge_sm.h", px = "$horizon.badge_sm.px", icon = "$horizon.badge_sm.icon" },
	md = { h = "$horizon.badge.h", px = "$horizon.badge.px", icon = "$horizon.badge_icon" },
}

return ui.component(function(props: Props): Node
	local name: tone.DesktopTone = props.tone or "accent"
	local variant: Variant = props.variant or "soft"
	local size = SIZE[props.size or "md"]
	assert(size, `HzBadge: size is "sm" or "md", not "{props.size}"`)
	local colors = tone.desktop(name)
	local fg = if variant == "solid" then colors.on_fill else colors.fg
	local p: { [any]: any } = {
		shrink = 0,
		h = size.h,
		px = size.px,
		gap = "$horizon.space.4",
		items = "center",
		rounded = "$radius.full",
		color = fg,
	}
	if variant == "solid" then
		if name == "ai" then
			for k, v in hzDepth.ai_fill() do
				p[k] = v
			end
		else
			p.bg = colors.fill
		end
	elseif variant == "soft" then
		p.bg = colors.tint
	else
		-- (CSS `border`: inside the box, as zgx's `border` is.)
		p.border = 1
		p.border_color = colors.line
	end
	if props.leading then
		table.insert(p, props.leading)
	elseif props.icon then
		table.insert(
			p,
			icons.svg(props.icon, {
				size = size.icon,
				tint = if name == "ai" and variant ~= "solid" then colors.glyph else fg,
				aria_hidden = true,
			})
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
