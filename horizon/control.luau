-- What Horizon's controls share: concentric corners, the box that holds
-- controls, and the one focus ring. A component takes these rather than
-- numbers of its own.

local tokens = require("@self/tokens")

local M = {}

-- The UI scale (`small`, `regular`, `large`) an `HzTheme { scale }` gives its
-- subtree, as a context: its `theme` scope sets the tokens a style names, and
-- what a component computes from tokens (`metric`, `points`) reads it here.
M.SCALE = "horizon.scale"
-- Set once a subtree has a scale of its own: until then every metric is the
-- declared one (`HzTheme.setup { scale }`, `HzTheme.scale`).
M.scoped = false

-- A metric token's value now ("horizon.size.row"): the nearest
-- `HzTheme { scale }`'s where a component's build can read it, else the
-- declared one.
function M.metric(name: string): any
	if M.scoped then
		local ok, scale = pcall(ui.use_context, M.SCALE, nil)
		local path = string.match(name, "^horizon%.(.+)$")
		if ok and scale and path then
			local v: any = tokens.scales[scale]
			for part in string.gmatch(path, "[^.]+") do
				v = if type(v) == "table" then v[part] else nil
			end
			if v ~= nil and type(v) ~= "table" then
				return v
			end
		end
	end
	return ui.theme.get(name)
end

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
	return (M.metric(string.sub(v, 2)) :: number?) or 0 -- hz-literal: past the `$`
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

-- Text on Chrome's baseline. Blink rounds a font's ascent and descent to
-- whole pixels and floors the half-leading above the ascent, so a line's
-- baseline sits on a whole point; zgx (cosmic-text) centres the exact
-- ascent and descent in the line. For Inter at 2x that is half a point
-- lower at text.sm and xl and higher at text.base, a device pixel either
-- way (docs/Gaps.md, Type). The difference, from the faces' metrics
-- (`horizon.font.metrics.*`, generated from the harness fonts), is laid on
-- the text as `y`, which moves the glyphs and not the layout.

-- A text size, line height or family as a value: a token or a number;
-- nil for anything that follows state.
local function resolved(v: any): any
	if type(v) == "string" and string.sub(v, 1, 1) == "$" then
		return M.metric(string.sub(v, 2)) -- hz-literal: past the `$`
	end
	return if type(v) == "function" or M.is_state(v) then nil else v
end

-- Which of the two families `font` names ("sans" when unset), or nil.
local function family(font: any): string?
	if font == nil then
		return "sans"
	end
	local name = resolved(font)
	for _, role in { "sans", "mono" } do
		if name == ui.theme.get(`horizon.font.{role}`) then
			return role
		end
	end
	return nil
end

-- How far down zgx's glyphs move to sit on Chrome's baseline for a line of
-- `line` at `size` in `role`'s family (0: already there).
function M.baseline_shift(role: string, size: number, line: number): number
	local em = ui.theme.get(`horizon.font.metrics.{role}.em`) :: number?
	if not em then
		return 0
	end
	local a = (ui.theme.get(`horizon.font.metrics.{role}.ascent`) :: number) / em * size
	local d = (ui.theme.get(`horizon.font.metrics.{role}.descent`) :: number) / em * size
	-- hz-literal: Blink's rounding (half up) and halving of the leading.
	local ra, rd = math.floor(a + 0.5), math.floor(d + 0.5)
	local chrome = math.floor((line - ra - rd) / 2) + ra
	local zgx = (line - a - d) / 2 + a -- hz-literal: the leading's half
	return chrome - zgx
end

-- `props` for a text or rich node, its glyphs moved onto Chrome's baseline
-- when its family, size and line height are known; returns `props`.
function M.on_baseline(props: { [any]: any }): { [any]: any }
	local role = family(props.font)
	local size, line = resolved(props.text_size), resolved(props.line_height)
	if not role or type(size) ~= "number" or type(line) ~= "number" then
		return props
	end
	local shift = M.baseline_shift(role, size, line)
	if shift ~= 0 and (props.y == nil or type(props.y) == "number") then
		props.y = (props.y or 0) + shift
	end
	return props
end

-- `ui.text` and `ui.rich` on Chrome's baseline: the library's text.
function M.text(props: any): Node
	return ui.text(if type(props) == "table" then M.on_baseline(props) else props)
end

function M.rich(props: any): Node
	return ui.rich(if type(props) == "table" then M.on_baseline(props) else props)
end

return M
