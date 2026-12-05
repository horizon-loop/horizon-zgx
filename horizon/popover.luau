-- HzPopover: an anchored panel opened from a trigger (web: horizon-ui
-- `Popover`, components/overlays/Popover.tsx; desktop `hzPopover` /
-- HzPopoverPanel, Overlays/HzPopover.swift).
--
--   HzPopover { is_presented = filtering, anchor = HzIconButton { icon = "filter", label = "Filter",
--       variant = "secondary", action = function() filtering:set(not filtering:peek()) end },
--       content… }
--   HzPopover.Panel { arrow = "bottom", content… }   -- the panel alone (mocks, stories)
--
-- The panel: the overlay fill, card radius, elevation 3, `padding` in
-- (space.12; the model picker's is space.6), `width` wide (280,
-- `horizon.popover.width`; false: its content's width), text md. Drawn by
-- zgx's `ui.popover` while `is_presented` (a state) is true: `side` of the
-- anchor (default below), lined up with its `align` edge (default start),
-- 6 away (8 with `arrow`, which points at the anchor's middle), flipping and
-- staying in the window. A click outside or Escape closes it; the anchor
-- toggles `is_presented` itself. Opened, focus moves to its first control
-- and stays inside while it is open; closed, it goes back to the anchor.

local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Side = "top" | "bottom" | "left" | "right"
export type Align = "start" | "center" | "end"
export type Props = {
	is_presented: any,
	anchor: Node,
	side: Side?,
	align: Align?,
	arrow: boolean?,
	-- Points, a size token, or false for the content's width.
	width: any?,
	padding: string?,
	label: string?,
	-- Focus its first control as it opens (zgx `autofocus`; default true).
	autofocus: boolean?,
	-- Content built each time it opens (zgx `build`), after the children.
	build: (() -> Node)?,
	[number]: Node,
}

-- The panel's look (web `bg-hz-overlay text-hz-fg rounded-hz-card shadow-hz-3 p-3 text-hz-md`),
-- glass while it is on (`hzDepth.glass`).
local function look(props: { width: any?, padding: string? }, out: { [any]: any }): { [any]: any }
	hzDepth.glass(out, "$horizon.color.overlay", "$horizon.glass.overlay")
	hzDepth("popover", out)
	out.p = props.padding or "$horizon.space.12"
	if props.width ~= false then
		out.w = props.width or "$horizon.popover.width"
	end
	out.color = "$horizon.color.fg"
	out.font = "$horizon.font.sans"
	out.text_size = "$horizon.text.md.size"
	out.line_height = "$horizon.text.md.line"
	return out
end

-- The arrow drawn inline (the panel alone): 14 × 7 in the overlay colour,
-- on the edge facing the trigger (`arrow`, the trigger's side of the panel
-- is the opposite), centred. A triangle in an SVG, tinted.
local ARROW = {
	bottom = [[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 14 7"><path d="M0 7 7 0 14 7Z" fill="currentColor"/></svg>]],
	top = [[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 14 7"><path d="M0 0 7 7 14 0Z" fill="currentColor"/></svg>]],
}

local Panel = ui.component(function(props: { width: any?, padding: string?, arrow: Side?, [number]: Node }): Node
	local out: { [any]: any } = { relative = true }
	for _, child in ipairs(props) do
		table.insert(out, child)
	end
	look(props, out)
	local arrow = props.arrow
	if arrow == "bottom" or arrow == "top" then
		-- (The panel below its trigger has the arrow on its top edge, pointing up.)
		local h = control.points("$horizon.popover.arrow_h")
		table.insert(
			out,
			ui.row {
				absolute = true,
				left = 0,
				right = 0,
				top = if arrow == "bottom" then -h else nil,
				bottom = if arrow == "top" then -h else nil,
				justify = "center",
				pointer_events = "none",
				aria_hidden = true,
				ui.svg {
					code = ARROW[arrow],
					w = "$horizon.popover.arrow_w",
					h = "$horizon.popover.arrow_h",
					tint = hzDepth.glass_fill("$horizon.color.overlay", "$horizon.glass.overlay"),
				},
			}
		)
	end
	return ui.column(out)
end)

local HzPopover = ui.component(function(props: Props): Node
	assert(props.is_presented ~= nil and props.anchor ~= nil, "HzPopover: is_presented (a state) and anchor are required")
	local arrow = props.arrow == true
	local out: { [any]: any } = {
		open = props.is_presented,
		anchor = props.anchor,
		label = props.label or "Options",
		autofocus = props.autofocus,
		build = props.build,
		placement = {
			side = props.side or "bottom",
			align = props.align or "start",
			offset = control.points(if arrow then "$horizon.popover.arrow_offset" else "$horizon.space.6"),
		},
		-- zgx's arrow reaches this far from the panel's edge, painted as the panel is.
		arrow = if arrow then control.points("$horizon.popover.arrow_h") else nil,
		border = 0,
	}
	for _, child in ipairs(props) do
		table.insert(out, child)
	end
	return ui.popover(look(props, out))
end)

return setmetatable({ Panel = Panel, look = look }, {
	__call = function(_, props: Props): Node
		return HzPopover(props)
	end,
})
