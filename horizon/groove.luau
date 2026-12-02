-- HzGroove: the one separator line between groups inside a tray or a bar
-- (web: horizon-ui `Groove`, components/foundations/Groove.tsx; desktop
-- `HzGroove`, Foundation/HzSurfaces.swift). Vertical, a 1-point pill
-- `$horizon.groove.length` tall (the web's `h-4.5`, short of a tray's lit
-- edge); horizontal, the full width and 1 point tall. Painted with the
-- groove gradient (web `bg-hz-groove`) and hidden from accessibility, as
-- the desktop's is.
--
--   HzGroove {}                                       -- between two key groups
--   HzGroove { length = "$horizon.groove.short" }     -- the title bar's (web `h-4`)
--   HzGroove { orientation = "horizontal" }

local hzDepth = require("@self/depth")

export type Props = {
	orientation: ("vertical" | "horizontal")?,
	-- A vertical groove's height: a `horizon.*` size token or points.
	length: (string | number)?,
}

return ui.component(function(props: Props): Node
	local p: { [any]: any } = hzDepth.fill("horizon.gradient.groove")
	p.shrink = 0
	p.aria_hidden = true
	if props.orientation == "horizontal" then
		p.w_full = true
		p.h = 1
	else
		p.w = 1
		p.h = props.length or "$horizon.groove.length"
		p.rounded = "$radius.full"
	end
	return ui.div(p)
end)
