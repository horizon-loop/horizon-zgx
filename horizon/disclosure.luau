-- A disclosure: a header button that shows or hides what follows it (web:
-- horizon-ui `Collapsible`, components/overlays/Collapsible.tsx). Not
-- exported: HzCollapsible, HzErrorCard (`link`) and HzPropertyGrid (`caps`)
-- draw through it.
--
--   disclosure.header { title = "Stack trace", open = open, variant = "link" }
--   disclosure.region(open, function() return content end)
--
-- `open` is a boolean state the header toggles. The chevron points right
-- closed and turns to point down open, over `horizon.duration.1` (at once
-- under reduced motion). `default`: a settings row (`size.control_lg`, 8
-- in, radius control, text.base medium fg, hover `hover_2`, gap 8, a 16
-- chevron in fg_subtle, the title filling the row). `link`: a small muted
-- inline toggle (text.sm fg_muted, hover fg, gap 4, a 14 chevron, radius
-- chip). `caps`: a full-width group header a row tall (`size.row`, 8 in,
-- mono caps xs fg_subtle, hover fg, gap 8, a 12 chevron, a hairline below).
-- `meta` is muted text at the header's end (text.sm regular fg_subtle).
-- `region` holds the content: the space it takes eases open and shut
-- (`horizon.duration.3`, the content cut to it), only on a change.

local control = require("@self/control")
local icons = require("@self/icons")

export type Variant = "default" | "link" | "caps"

export type HeaderProps = {
	title: string,
	-- Whether it is open: a boolean state (or a computed, with `set`).
	open: any,
	variant: Variant,
	-- Muted text at the end of the header (a count, a hint).
	meta: string?,
	-- Writes a toggle instead of `open:set` (an `open` derived from
	-- other state).
	set: ((open: boolean) -> ())?,
}

local M = {}

-- hz-literal: the chevron's box per variant (web CHEVRON `size-4`, ICON
-- `size-3.5`, `size-3`) and its quarter turn open (`rotate-90`), literals
-- there too.
local CHEVRON = { default = 16, link = 14, caps = 12 }
local TURN = 90

-- The 1-point hairline along a box's bottom (web `hz-hairline-b`).
function M.hairline(): Node
	return ui.div {
		absolute = true,
		left = 0,
		right = 0,
		bottom = 0,
		h = 1,
		bg = "$horizon.color.line",
		aria_hidden = true,
	}
end

function M.header(props: HeaderProps): Node
	local open = props.open
	local caps = props.variant == "caps"
	local row = props.variant == "default"
	local motion = control.motion("horizon.duration.1", "horizon.ease.out")
	local turn = if motion
		then ui.tween(open, { from = 0, to = TURN, duration = motion.duration, ease = motion.ease })
		else function()
			return if open:get() then TURN else 0
		end
	local ink = if row then "$horizon.color.fg" elseif caps then "$horizon.color.fg_subtle" else "$horizon.color.fg_muted"
	local p: { [any]: any } = {
		variant = "ghost",
		expanded = open,
		label = props.title,
		items = "center",
		justify = "start",
		px = if caps or row then "$horizon.space.8" else "$horizon.space.0",
		py = "$horizon.space.0",
		gap = if caps or row then "$horizon.space.8" else "$horizon.space.4",
		rounded = if caps then 0 elseif row then "$horizon.radius.control" else "$horizon.radius.chip",
		bg = "transparent",
		color = ink,
		hover = if row
			then { bg = "$horizon.color.hover_2", color = ink }
			else { bg = "transparent", color = "$horizon.color.fg" },
		active = if row
			then { bg = "$horizon.color.hover_2", color = ink }
			else { bg = "transparent", color = "$horizon.color.fg" },
		focus = control.ring,
		on_click = function()
			local now = not open:peek()
			if props.set then
				props.set(now)
			else
				open:set(now)
			end
		end,
		icons.svg("chevronRight", {
			size = CHEVRON[props.variant],
			rotate = turn,
			tint = if row then "$horizon.color.fg_subtle" else nil,
		}),
		control.text {
			if caps then string.upper(props.title) else props.title,
			literal = true,
			truncate = true,
			grow = if row or props.meta then 1 else nil,
			min_w = if row or props.meta then 0 else nil,
			font = if caps then "$horizon.font.mono" else "$horizon.font.sans",
			text_size = if caps
				then "$horizon.text.xs.size"
				elseif row then "$horizon.text.base.size"
				else "$horizon.text.sm.size",
			line_height = if caps
				then "$horizon.text.xs.line"
				elseif row then "$horizon.text.base.line"
				else "$horizon.text.sm.line",
			letter_spacing = if caps then "$horizon.text.xs.caps" else nil,
			weight = if caps then "$horizon.weight.caps" elseif row then "$horizon.weight.medium" else nil,
		},
	}
	if props.meta then
		table.insert(
			p,
			control.text {
				props.meta,
				literal = true,
				shrink = 0,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				weight = "$horizon.weight.regular",
				color = "$horizon.color.fg_subtle",
			}
		)
	end
	if caps then
		p.w_full = true
		p.h = "$horizon.size.row"
		p.relative = true
		table.insert(p, M.hairline())
	elseif row then
		p.w_full = true
		p.h = "$horizon.size.control_lg"
		p.shrink = 0
	else
		p.self = "start"
	end
	return ui.button(p)
end

-- The content's place under a header: while `open`, `body()`'s node; the
-- space eases to its height as it comes and goes, the content cut to it,
-- the content leaving staying (unchanged) while the space shuts over it.
-- Nothing moves as it mounts or reloads, nor under reduced motion. One
-- duration both ways (zgx's `layout_duration` is a number; docs/Gaps.md).
function M.region(open: any, body: () -> Node): Node
	local motion = control.motion("horizon.duration.3", "horizon.ease.out")
	return ui.column {
		w_full = true,
		layout = if motion then "height" else nil,
		layout_clip = if motion then true else nil,
		layout_duration = if motion then motion.duration else nil,
		layout_ease = if motion then motion.ease else nil,
		ui.presence(function(): string?
			return if open:get() then "open" else nil
		end, body, {
			w_full = true,
			exit = if motion then { opacity = { 1, 1 }, duration = motion.duration } else nil,
		}),
	}
end

return M
