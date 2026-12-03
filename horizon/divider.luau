-- HzDivider: a 1-point hairline (web: horizon-ui `Divider`,
-- components/foundations/Divider.tsx).
--
--   HzDivider {}                                  -- across its parent, in `line`
--   HzDivider { variant = "dashed" }              -- dashed, in `line_strong`
--   HzDivider { label = "Today" }                 -- the line split round a caps label
--   HzDivider { orientation = "vertical" }        -- as tall as its row
--
-- Horizontal: the parent's width, 1 tall, `horizon.color.line`; `dashed`
-- is a dashed top border in `line_strong`. With a `label` the line runs
-- either side of it, 12 away: xs text, fg_subtle, upper-cased with the wide
-- tracking (the web's `uppercase tracking-wide`), named by the label as
-- given. Vertical: 1 wide, stretched across its row (`self-stretch`).
-- zgx has no `separator` role (docs/Gaps.md): a plain line is decorative
-- (`aria_hidden`), a labelled one reads as its label.

local control = require("@self/control")

export type Orientation = "horizontal" | "vertical"
export type Variant = "solid" | "dashed"
export type Props = { orientation: Orientation?, variant: Variant?, label: string? }

-- hz-literal: Chromium's dashes for a 1-pixel dashed border, 3 on and 3
-- off (the web's `border-dashed` sets none: the browser's pattern).
local DASH = { 3, 3 }

local function line(): Node
	return ui.div { h = 1, grow = 1, basis = 0, bg = "$horizon.color.line", aria_hidden = true }
end

return function(props: Props?): Node
	local p: Props = props or {}
	local orientation = p.orientation or "horizontal"
	local variant = p.variant or "solid"
	assert(orientation == "horizontal" or orientation == "vertical", `HzDivider: orientation is "horizontal" or "vertical", not "{orientation}"`)
	assert(variant == "solid" or variant == "dashed", `HzDivider: variant is "solid" or "dashed", not "{variant}"`)
	if orientation == "vertical" then
		return ui.div { aria_hidden = true, w = 1, self = "stretch", shrink = 0, bg = "$horizon.color.line" }
	end
	if p.label ~= nil then
		return ui.row {
			role = "group",
			label = p.label,
			w_full = true,
			items = "center",
			gap = "$horizon.space.12",
			line(),
			control.text {
				string.upper(p.label),
				literal = true,
				shrink = 0,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.xs.size",
				line_height = "$horizon.text.xs.line",
				letter_spacing = "$horizon.text.xs.wide",
				color = "$horizon.color.fg_subtle",
			},
			line(),
		}
	end
	if variant == "dashed" then
		return ui.div {
			aria_hidden = true,
			w_full = true,
			h = 1,
			shrink = 0,
			border_sides = { top = 1 },
			border_dash = DASH,
			border_color = "$horizon.color.line_strong",
		}
	end
	return ui.div { aria_hidden = true, w_full = true, h = 1, shrink = 0, bg = "$horizon.color.line" }
end
