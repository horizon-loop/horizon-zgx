-- A disclosure: a header button that shows or hides what follows it (web:
-- horizon-ui `Collapsible`, components/overlays/Collapsible.tsx, its `link`
-- and `caps` variants, the ones HzErrorCard and HzPropertyGrid use). Not
-- exported: those components draw through it.
--
--   disclosure.header { title = "Stack trace", open = open, variant = "link" }
--
-- `open` is a boolean state the header toggles. The chevron points right
-- closed and turns to point down open, over `horizon.duration.1` (at once
-- under reduced motion); the content shows and hides at once (the web's
-- height transition: docs/Gaps.md). `link`: a small muted inline toggle
-- (text.sm fg_muted, hover fg, gap 4, a 14 chevron, radius chip). `caps`:
-- a full-width group header a row tall (`size.row`, 8 in, mono caps xs
-- fg_subtle, hover fg, gap 8, a 12 chevron, a hairline below).

local control = require("@self/control")
local icons = require("@self/icons")

export type Variant = "link" | "caps"

export type HeaderProps = {
	title: string,
	-- Whether it is open: a boolean state (or a computed, with `set`).
	open: any,
	variant: Variant,
	-- Writes a toggle instead of `open:set` (an `open` derived from
	-- other state).
	set: ((open: boolean) -> ())?,
}

local M = {}

-- hz-literal: the chevron's box per variant (web ICON `size-3.5`, `size-3`)
-- and its quarter turn open (`rotate-90`), literals there too.
local CHEVRON = { link = 14, caps = 12 }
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
	local motion = control.motion("horizon.duration.1", "horizon.ease.out")
	local turn = if motion
		then ui.tween(open, { from = 0, to = TURN, duration = motion.duration, ease = motion.ease })
		else function()
			return if open:get() then TURN else 0
		end
	local p: { [any]: any } = {
		variant = "ghost",
		expanded = open,
		label = props.title,
		items = "center",
		justify = "start",
		px = if caps then "$horizon.space.8" else "$horizon.space.0",
		py = "$horizon.space.0",
		gap = if caps then "$horizon.space.8" else "$horizon.space.4",
		rounded = if caps then 0 else "$horizon.radius.chip",
		bg = "transparent",
		color = if caps then "$horizon.color.fg_subtle" else "$horizon.color.fg_muted",
		hover = { bg = "transparent", color = "$horizon.color.fg" },
		active = { bg = "transparent", color = "$horizon.color.fg" },
		focus = control.ring,
		on_click = function()
			local now = not open:peek()
			if props.set then
				props.set(now)
			else
				open:set(now)
			end
		end,
		icons.svg("chevronRight", { size = CHEVRON[props.variant], rotate = turn }),
		control.text {
			if caps then string.upper(props.title) else props.title,
			literal = true,
			truncate = true,
			font = if caps then "$horizon.font.mono" else "$horizon.font.sans",
			text_size = if caps then "$horizon.text.xs.size" else "$horizon.text.sm.size",
			line_height = if caps then "$horizon.text.xs.line" else "$horizon.text.sm.line",
			letter_spacing = if caps then "$horizon.text.xs.caps" else nil,
			weight = if caps then "$horizon.weight.caps" else nil,
		},
	}
	if caps then
		p.w_full = true
		p.h = "$horizon.size.row"
		p.relative = true
		table.insert(p, M.hairline())
	else
		p.self = "start"
	end
	return ui.button(p)
end

return M
