-- What Horizon's controls share: concentric corners, the box that holds
-- controls, and the one focus ring. A component takes these rather than
-- numbers of its own.

local M = {}

export type Size = "sm" | "md" | "lg"

-- A control's height at each size (web `--spacing-hz-control-*`).
M.HEIGHT = {
	sm = "$horizon.size.control_sm",
	md = "$horizon.size.control_md",
	lg = "$horizon.size.control_lg",
} :: { [Size]: string }

-- A pill's radius: as round as the box allows.
local PILL = 9999

-- A radius or inset in points: a number, or a token ("$horizon.radius.card").
function M.points(v: any): number
	if type(v) == "number" then
		return v
	elseif v == "$radius.full" then
		return PILL
	end
	return (ui.theme.get(string.sub(v, 2)) :: number?) or 0
end

-- The corner inside `outer`, `...` in from its edge (a border, then
-- padding, as many as stand between): the two curves run parallel. A
-- pill's contents are pills; an inset at or past the radius is square.
function M.nest(outer: any, ...: any): number
	local r = M.points(outer)
	if r >= PILL then
		return PILL
	end
	for _, inset in { ... } do
		r -= M.points(inset)
	end
	return math.max(0, r)
end

-- A box that holds controls: its corner, the one inset on all four sides
-- (a `border` adds to it), and every control radius inside it taking the
-- nested corner, so keys, buttons and fields put in it come out concentric
-- in every state without being told. Adds them to `props` and returns it.
function M.contain(props: { [any]: any }, box: { radius: any, inset: any, border: number? }): { [any]: any }
	local inner = M.nest(box.radius, box.border or 0, box.inset)
	props.rounded = box.radius
	props.p = box.inset
	props.theme = {
		horizon = {
			radius = { chip = inner, control = inner, field = inner, key = inner },
		},
	}
	return props
end

-- The focus ring (web `hz-focus-ring`): 2 wide, 1 outside the edge, so it
-- never moves what is inside. Keyboard focus only (zgx's `focus` is
-- `:focus-visible`).
M.ring = {
	outline = "$horizon.focus.width",
	outline_offset = "$horizon.focus.offset",
	outline_color = "$horizon.color.focus_ring",
} :: { [string]: any }

return M
