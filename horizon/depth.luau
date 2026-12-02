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

local KEY_DOWN: Recipe = {
	bg = "$horizon.color.key_down",
	shader_params = { "$horizon.color.key_down", "$horizon.color.key_down" },
	shadow = "$horizon.shadow.key_down",
	inset_shadow = "$horizon.inset.key_down",
}

local recipes: { [Kind]: Recipe } = {
	-- A keycap at rest (web `hz-key`): the key gradient, its ring and drop,
	-- the lit top edge. Hovered and held looks are `M.key_face` and
	-- `key_down`: zgx's `hover`/`active` styles can't restyle a fill shader,
	-- so an interactive key follows its own hover and press state.
	key = with(vertical("horizon.gradient.key"), {
		shadow = "$horizon.shadow.key",
		inset_shadow = "$horizon.inset.key",
		rounded = "$horizon.radius.key",
	}),
	-- A keycap held down or toggled on (web `hz-key` pressed): flat key-down
	-- fill, inner shadow, one press lower.
	key_down = {
		bg = KEY_DOWN.bg,
		shadow = KEY_DOWN.shadow,
		inset_shadow = KEY_DOWN.inset_shadow,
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

-- A keycap's `shader_params` for its state: hovered tints the face (web
-- `bg-hz-key-hover`); down is the flat key-down fill. For an interactive
-- key: `shader_params = function() return hzDepth.key_face(hovered:get(), down:get()) end`
-- with `key` as its recipe, and `key_down`'s shadows while down.
local FACE = {
	rest = { "$horizon.gradient.key.top", "$horizon.gradient.key.bottom" },
	hover = { "$horizon.depth.key_hover.top", "$horizon.depth.key_hover.bottom" },
	down = KEY_DOWN.shader_params,
}
function M.key_face(hovered: boolean, down: boolean?): { string }
	return if down then FACE.down elseif hovered then FACE.hover else FACE.rest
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

-- `hzDepth(kind, props)` is `M.apply`.
return setmetatable(M, {
	__call = function(_, kind: Kind, props: { [any]: any }?)
		return M.apply(kind, props)
	end,
})
