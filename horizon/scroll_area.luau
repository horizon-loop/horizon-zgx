-- HzScrollArea: a scroll view with Horizon's thin overlay scrollbar (web:
-- horizon-ui `ScrollArea`, components/foundations/ScrollArea.tsx, Radix's
-- scroll area with `type="hover"`).
--
--   HzScrollArea { max_height = 140, rounded = "$horizon.radius.field", bg = "$horizon.color.inset", FileList {} }
--   HzScrollArea { horizontal = true, w_full = true, ui.row { … } }
--
-- The bar is zgx's own, drawn and timed in Rust (no script runs as it
-- scrolls): a pill thumb 6 across (the web's 10-point strip, `w-2.5`, less
-- its `p-0.5` on each side) 2 from the edge and 2 short of each end, in
-- `fg` at 20% (35% under the pointer), no track. It shows while the
-- pointer is over the area or the view scrolls, and fades out
-- (`horizon.scroll_area.fade`) 600 ms after either ends, as Radix's
-- `scrollHideDelay`. It never takes room from the content. `max_height` caps
-- the viewport (web `maxHeight`); `horizontal` scrolls sideways (zgx's
-- `scroll_x`: one axis a view, where the web has both). Every other prop is
-- the scroll view's (`rounded`, `bg`, `h`, `w_full`, `offset`, `follow`,
-- `p`, `gap`, children…): the web's root `className` and its viewport's.

local control = require("@self/control")

export type Props = { max_height: any?, horizontal: boolean?, [any]: any }

-- hz-literal: Radix ScrollArea's `scrollHideDelay` default (ms): the web
-- leaves it unset, so the library's number is the one it uses.
local HIDE_DELAY = 600

return ui.component(function(props: Props): Node
	local hovered = ui.use_state(false)
	local strip = control.points("$horizon.scroll_area.strip")
	local pad = control.points("$horizon.scroll_area.pad")
	local p = table.clone(props)
	-- (A component's props carry its children twice: in order, and as
	-- `children`, which no view takes.)
	p.children = nil
	p.max_height = nil
	p.horizontal = nil
	if props.max_height ~= nil then
		p.max_h = props.max_height
	end
	p.overflow = "hidden"
	p.on_hover = function(inside: boolean)
		hovered:set(inside)
		if props.on_hover then
			props.on_hover(inside)
		end
	end
	p.theme = {
		["scrollbar.thumb"] = "{horizon.depth.scroll_thumb}",
		["scrollbar.thumb.active"] = "{horizon.depth.scroll_thumb_hover}",
	}
	p.scrollbar = {
		platform = false,
		thickness = strip - 2 * pad, -- hz-literal: a padding on each side
		strip = strip,
		side = pad,
		inset = pad,
		linger = HIDE_DELAY,
		fade = control.points("$horizon.scroll_area.fade"),
		fade_in = true,
		active_color = true,
		track_fill = false,
		always_overlay = true,
		hint = hovered,
	}
	return if props.horizontal then ui.scroll_x(p) else ui.scroll(p)
end)
