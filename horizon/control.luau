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

-- hz-literal: a pill's radius, as round as the box allows.
local PILL = 9999

-- A radius or inset in points: a number, or a token ("$horizon.radius.card").
function M.points(v: any): number
	if type(v) == "number" then
		return v
	elseif v == "$radius.full" then
		return PILL
	end
	return (ui.theme.get(string.sub(v, 2)) :: number?) or 0 -- hz-literal: past the `$`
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

-- Controls step: what the controls share beyond corners and the ring.

-- hz-literal: the one disabled look (web lib/disabled.ts `opacity-45`, a literal
-- there too): the control dimmed as a whole, with no hover and no focus.
M.DISABLED_OPACITY = 0.45

-- Whether `v` is a state (`ui.state`, `ui.use_state`, `ui.computed`).
function M.is_state(v: any): boolean
	return type(v) == "userdata" or (type(v) == "table" and getmetatable(v) ~= nil and v.get ~= nil)
end

-- A prop that may be a value, a state or a function, as it is now:
-- read in a function property or a computed, it follows the prop.
function M.value(v: any): any
	if type(v) == "function" then
		return v()
	elseif M.is_state(v) then
		return v:get()
	end
	return v
end

-- A binding prop (native `Binding<T>`: `is_on`, `selection`, `text`) as a
-- state the control reads and writes: the caller's state, or for a plain
-- value (or none) the instance's own holding it. Call it in a component's
-- build.
function M.binding(v: any, default: any): any
	if M.is_state(v) then
		return v
	end
	return ui.use_state(if v == nil then default else v)
end

-- A tween's options from horizon tokens (`"horizon.duration.3"`,
-- `"horizon.ease.out"`), or nil under reduced motion: then nothing moves,
-- a change lands at once. Decided as the control is built.
function M.motion(duration: string, ease: string): { duration: number, ease: string }?
	if ui.prefers.reduced_motion:peek() then
		return nil
	end
	return {
		duration = ui.theme.get(duration) :: number,
		ease = ui.theme.get(ease) :: string,
	}
end

return M
