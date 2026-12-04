-- hzDepth: Horizon's soft-depth materials (the web's tactile.css and
-- surface utilities) as style recipes. `hzDepth("key", props)` adds the
-- keycap's fill, shadows and corner to `props` (what `props` sets itself
-- wins) and returns it:
--
--   ui.row(hzDepth("tray", { gap = "$horizon.space.8", key_a, key_b }))
--
-- Every value is a `horizon.*` token, so a recipe follows the scheme and any
-- `theme =` scope. How each effect is drawn in zgx:
--   - outer shadows (rings, drops): `shadow`, a stacked list (CSS order);
--   - the lit top edge and inner shadows: `inset_shadow`, cut to the corners;
--   - fills: `bg`, or a gradient token's two stops through a small fill
--     shader (`bg_shader`), since `gradient` stops can't be tokens.
-- See docs/Gaps.md for where that differs from the web.

export type Kind =
	"key"
	| "key_down"
	| "tray"
	| "well"
	| "groove"
	| "raised"
	| "sunken"
	| "card"
	| "popover"
	| "dialog"

type Recipe = { [string]: any }

-- A top-to-bottom two-stop gradient whose stops are theme tokens: zgx's
-- `gradient` takes literal colours only, while `shader_params` follow the
-- theme (and any `theme =` scope). Interpolated premultiplied, as CSS does.
-- Static: it repaints only when its tokens change.
local VERTICAL = ui.shader([[
fn fill(input: FillInput) -> vec4<f32> {
	let t = clamp(input.p.y / max(input.size.y, 1.0), 0.0, 1.0);
	let a = input.params[0];
	let b = input.params[1];
	let p = mix(vec4<f32>(a.rgb * a.a, a.a), vec4<f32>(b.rgb * b.a, b.a), t);
	return vec4<f32>(p.rgb / max(p.a, 0.00001), p.a);
}]])

-- A fill of the two stops of a gradient token group (`horizon.gradient.key`
-- gives `.top` and `.bottom`).
local function vertical(group: string): Recipe
	return {
		bg_shader = VERTICAL,
		shader_params = { `${group}.top`, `${group}.bottom` },
		-- (A drive with its clock off: at b9e744d only a driven fill binds
		-- more than one theme colour to its rows; see docs/Gaps.md.)
		shader_clock = false,
	}
end

local function with(base: Recipe, more: Recipe): Recipe
	local out = table.clone(base)
	for k, v in more do
		out[k] = v
	end
	return out
end

local recipes: { [Kind]: Recipe } = {
	-- A keycap at rest (web `hz-key`): the key gradient, its ring and drop,
	-- the lit top edge. An interactive key (hovered, held, toggled on) is
	-- `M.live_key`: a fill shader's colours can't follow state here.
	key = with(vertical("horizon.gradient.key"), {
		shadow = "$horizon.shadow.key",
		inset_shadow = "$horizon.inset.key",
		rounded = "$horizon.radius.key",
	}),
	-- A keycap held down or toggled on (web `hz-key` pressed): flat key-down
	-- fill, inner shadow, one press lower.
	key_down = {
		bg = "$horizon.color.key_down",
		shadow = "$horizon.shadow.key_down",
		inset_shadow = "$horizon.inset.key_down",
		rounded = "$horizon.radius.key",
		y = "$horizon.press.y",
	},
	-- The raised tray toolbars and action bars sit in (web `hz-tray`).
	tray = with(vertical("horizon.gradient.tray"), {
		shadow = "$horizon.shadow.tray",
		inset_shadow = "$horizon.inset.tray",
		rounded = "$horizon.radius.tray",
	}),
	-- A sunken well: choice controls' tracks, segmented tracks, search pills
	-- (web `hz-well`).
	well = {
		bg = "$horizon.color.well",
		shadow = "$horizon.shadow.well",
		inset_shadow = "$horizon.inset.well",
		rounded = "$horizon.radius.field",
	},
	-- The one separator line inside a tray (web `Groove`); the caller sizes it.
	groove = {
		bg = "$horizon.gradient.groove.top",
		rounded = "$radius.full",
	},
	-- A raised surface (web `bg-hz-raised shadow-hz-2`).
	raised = {
		bg = "$horizon.color.raised",
		shadow = "$horizon.shadow.elevation2",
		inset_shadow = "$horizon.inset.elevation2",
		rounded = "$horizon.radius.card",
	},
	-- A sunken surface (web `bg-hz-inset shadow-hz-inset`).
	sunken = {
		bg = "$horizon.color.inset",
		shadow = "$horizon.shadow.inset",
		inset_shadow = "$horizon.inset.inset",
		rounded = "$horizon.radius.card",
	},
	-- A card on the page (web `bg-hz-surface shadow-hz-1`).
	card = {
		bg = "$horizon.color.surface",
		shadow = "$horizon.shadow.elevation1",
		inset_shadow = "$horizon.inset.elevation1",
		rounded = "$horizon.radius.card",
	},
	-- Popovers and menus (web `bg-hz-overlay shadow-hz-3`).
	popover = {
		bg = "$horizon.color.overlay",
		shadow = "$horizon.shadow.elevation3",
		inset_shadow = "$horizon.inset.elevation3",
		rounded = "$horizon.radius.card",
	},
	-- Dialogs and sheets (web `bg-hz-dialog shadow-hz-4`).
	dialog = {
		bg = "$horizon.color.dialog",
		shadow = "$horizon.shadow.elevation4",
		inset_shadow = "$horizon.inset.elevation4",
		rounded = "$horizon.radius.tray",
	},
}

local control = require("@self/control")

-- Recipe props zgx reads only as numbers (a transform takes no token):
-- resolved from their token when the recipe is applied.
local NUMERIC = { y = true }

local M = {}

-- Whether a prop (a value, a state or a function) is on now; tracked where
-- read.
local function on(v: any): boolean
	return control.value(v) == true
end

-- An interactive keycap (web `hz-key` with its :hover, :active and
-- [aria-pressed] looks): adds `key`'s recipe to `props` and lays a face
-- over its gradient, as the first child, that follows the key's state:
-- the hover tint over the key gradient (the web's `linear-gradient(hover,
-- hover), key` layering), the flat key-down fill while held or toggled on.
-- The face carries the inset shadows (lit edge, key-down well) so they stay
-- over it; the key takes `key_down`'s outer shadows and sinks a press
-- while down. (zgx's `shader_params` take no function, and `hover` and
-- `active` can't restyle a fill shader: docs/Gaps.md.)
--
--   ui.row(hzDepth.live_key({ on_click = go, h = …, label }, { selected = is_on }))
--
-- `state` (each a value, a state or a function; all optional): `hovered`
-- and `down`, else the key keeps its own from the pointer (call it in a
-- component's build: it uses `ui.use_state`); `selected`, toggled on (sunk
-- whatever the pointer does); `disabled`, no hover or press look.
-- Returns `props`.
function M.live_key(props: { [any]: any }, state: { [string]: any }?): { [any]: any }
	local s = state or {}
	local hovered, down = s.hovered, s.down
	if hovered == nil then
		local own = ui.use_state(false)
		hovered = own
		local before = props.on_hover
		props.on_hover = function(inside: boolean)
			own:set(inside)
			if before then
				before(inside)
			end
		end
	end
	if down == nil then
		local own = ui.use_state(false)
		down = own
		local pressed, released, left = props.on_press, props.on_release, props.on_hover
		props.on_press = function(e)
			if not on(s.disabled) then
				own:set(true)
			end
			if pressed then
				pressed(e)
			end
		end
		props.on_release = function(e)
			own:set(false)
			if released then
				released(e)
			end
		end
		props.on_hover = function(inside: boolean)
			if not inside then
				own:set(false)
			end
			if left then
				left(inside)
			end
		end
	end
	local function sunk(): boolean
		return on(down) or on(s.selected)
	end
	M.apply("key", props)
	props.relative = true
	props.inset_shadow = false
	props.shadow = function(): string
		return if sunk() then "$horizon.shadow.key_down" else "$horizon.shadow.key"
	end
	local press = control.points("$horizon.press.y")
	props.y = function(): number
		return if sunk() then press else 0
	end
	table.insert(
		props,
		1,
		ui.div {
			absolute = true,
			left = 0,
			top = 0,
			right = 0,
			bottom = 0,
			rounded = props.rounded,
			corners = props.corners,
			pointer_events = "none",
			aria_hidden = true,
			bg = function(): string
				if sunk() then
					return "$horizon.color.key_down"
				elseif on(hovered) and not on(s.disabled) then
					return "$horizon.color.hover"
				end
				-- (Fully transparent: the key gradient shows.)
				return "transparent"
			end,
			inset_shadow = function(): string
				return if sunk() then "$horizon.inset.key_down" else "$horizon.inset.key"
			end,
		}
	)
	return props
end

-- The recipe of `kind`, to read (never change it).
function M.recipe(kind: Kind): Recipe
	local recipe = recipes[kind]
	assert(recipe, `hzDepth: no material "{kind}"`)
	return recipe
end

-- The fill props for a gradient token group: `hzDepth.fill("horizon.gradient.ink")`
-- (web `bg-hz-ink-fill`), `"horizon.gradient.accent"`, `"horizon.gradient.thumb"`.
-- The way to paint any `horizon.gradient.*`: zgx's `gradient` takes no tokens.
function M.fill(group: string): Recipe
	return vertical(group)
end

-- The web's `bg-hz-ai`: `linear-gradient(110deg, ai-1, ai-2 55%, ai-3)`.
-- zgx's `gradient` takes no theme colours (docs/Gaps.md), so a fill shader
-- draws CSS's angled gradient line from the three tokens, premultiplied.
local AI = ui.shader([[
fn fill(input: FillInput) -> vec4<f32> {
	let a = radians(110.0);
	let dir = vec2<f32>(sin(a), -cos(a));
	let len = abs(input.size.x * sin(a)) + abs(input.size.y * cos(a));
	let t = clamp(dot(input.p - input.size * 0.5, dir) / max(len, 1.0) + 0.5, 0.0, 1.0);
	let c0 = input.params[0];
	let c1 = input.params[1];
	let c2 = input.params[2];
	let p0 = vec4<f32>(c0.rgb * c0.a, c0.a);
	let p1 = vec4<f32>(c1.rgb * c1.a, c1.a);
	let p2 = vec4<f32>(c2.rgb * c2.a, c2.a);
	var p = mix(p1, p2, (t - 0.55) / 0.45);
	if (t < 0.55) {
		p = mix(p0, p1, t / 0.55);
	}
	return vec4<f32>(p.rgb / max(p.a, 0.00001), p.a);
}]])

-- The fill props of the AI gradient (web `bg-hz-ai`): the ai button, a bot
-- avatar, a solid ai badge.
function M.ai_fill(): Recipe
	return {
		bg_shader = AI,
		shader_params = { "$horizon.color.ai_1", "$horizon.color.ai_2", "$horizon.color.ai_3" },
		shader_clock = false,
	}
end

-- Adds `kind`'s recipe to `props` (its own keys win; `hover` and `active`
-- merge key by key) and returns it.
function M.apply(kind: Kind, props: { [any]: any }?): { [any]: any }
	local out = props or {}
	for key, value in M.recipe(kind) do
		local own = out[key]
		if own == nil then
			out[key] = if NUMERIC[key] then control.points(value) else value
		elseif (key == "hover" or key == "active") and type(own) == "table" then
			local merged = table.clone(value)
			for k, v in own do
				merged[k] = v
			end
			out[key] = merged
		end
	end
	return out
end

-- `kind`'s material for a panel zgx anchors (`ui.popover`'s own props: a
-- menu, a select's list, a popover), added to `props` as `M.apply` does,
-- with no border. zgx shows such a panel in a window of its own, cut to the
-- panel's box and its own shadow: a material drawn inside a clear panel
-- leaves the window's square corners and its shadow, clipped at the
-- window's edge, showing. A gradient fill goes flat, its bottom stop (a
-- popup's renderer at b9e744d draws a static fill shader only from the
-- frame after it opens, and a still popup draws no other).
function M.panel(kind: Kind, props: { [any]: any }?): { [any]: any }
	local out = props or {}
	local recipe = M.recipe(kind)
	if recipe.bg_shader and out.bg == nil then
		local stops = recipe.shader_params
		out.bg = stops[#stops]
	end
	if out.border == nil then
		out.border = 0
	end
	for key, value in recipe do
		if out[key] == nil and key ~= "bg_shader" and key ~= "shader_params" and key ~= "shader_clock" then
			out[key] = if NUMERIC[key] then control.points(value) else value
		end
	end
	return out
end

-- `hzDepth(kind, props)` is `M.apply`.
return setmetatable(M, {
	__call = function(_, kind: Kind, props: { [any]: any }?)
		return M.apply(kind, props)
	end,
})
