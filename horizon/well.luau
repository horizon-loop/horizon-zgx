-- The sunken field well every text input shares (web `hz-field` + `WELL_BASE`,
-- components/inputs/well.ts; desktop HzFieldWell): the well fill and inner
-- shadow, the field radius, 12 at the sides; under the pointer it darkens
-- toward the foreground (92% well), focused it lifts to the surface with the
-- focus glow; a validation colour adds a 2-point ring. HzField, HzSearchField,
-- HzTextArea, HzNumberField and HzTagInput draw in it.
--
-- Also the surrounding HzFormField's context (web `useFormField`): a field
-- without a `validation` of its own takes its form field's.

local control = require("@self/control")

local M = {}

export type Validation = "none" | "error" | "warning" | "success"

-- Well heights (web WELL_HEIGHT: `h-hz-control-sm`, `h-hz-field`, `h-hz-field-lg`).
M.HEIGHT = {
	sm = "$horizon.size.control_sm",
	md = "$horizon.size.field",
	lg = "$horizon.size.field_lg",
} :: { [control.Size]: string }

-- The text inside a well (web `text-hz-md`).
M.TEXT = {
	font = "$horizon.font.sans",
	text_size = "$horizon.text.md.size",
	line_height = "$horizon.text.md.line",
}

-- The ring colour of each validation (web WELL_VALIDATION `ring-hz-*`).
local RING: { [string]: string } = {
	error = "$horizon.color.danger",
	warning = "$horizon.color.warning",
	success = "$horizon.color.success",
}

-- hz-literal: the validation ring's width (web `ring-2`, a literal there too).
local RING_WIDTH = 2

-- What HzFormField gives the field inside it (`provide`): `validation` and
-- `required` (values or states) and `label` (its accessible name).
M.CONTEXT = "horizon.form_field"

export type Context = { validation: any?, required: any?, label: string? }

-- The surrounding form field's context, or nil; in a component's build.
function M.context(): Context?
	return ui.use_context(M.CONTEXT, nil)
end

-- The validation a field shows: its own (a value, state or function), else
-- its form field's, else none. Read in a function property, it follows both.
function M.validation(own: any, ctx: Context?): () -> Validation
	return function(): Validation
		local v = control.value(own)
		if v == nil and ctx then
			v = control.value(ctx.validation)
		end
		return (v or "none") :: Validation
	end
end

-- What a required field says to assistive technology (web `aria-required`,
-- which zgx lacks: its accessible description, read after the name), when
-- its own `required` (a value) or its form field's is true; nil otherwise.
-- Nothing is drawn: the visible `*` is HzFormField's label's.
function M.required(own: any, ctx: Context?): string?
	local v = control.value(own)
	if v == nil and ctx then
		v = control.value(ctx.required)
	end
	return if v == true then "Required" else nil
end

export type State = {
	-- States the well follows: its input's focus and the pointer over it.
	focused: any,
	hovered: any,
	disabled: () -> boolean,
	validation: () -> Validation,
}

-- Adds the well's look (and its hover tracking) to `p` and returns it.
function M.apply(p: { [any]: any }, s: State): { [any]: any }
	p.rounded = p.rounded or "$horizon.radius.field"
	p.color = p.color or "$horizon.color.fg"
	p.cursor = function(): string
		return if s.disabled() then "not_allowed" else "text"
	end
	p.opacity = function(): number
		return if s.disabled() then control.DISABLED_OPACITY else 1
	end
	-- Rest: the well (web `hz-field`); under the pointer, darker; focused,
	-- the surface with the focus glow.
	p.bg = function(): string
		if s.focused:get() then
			return "$horizon.color.surface"
		elseif s.hovered:get() and not s.disabled() then
			return "$horizon.depth.field_hover"
		end
		return "$horizon.color.well"
	end
	p.shadow = function(): string
		return if s.focused:get() then "$horizon.shadow.focus" else "$horizon.shadow.well"
	end
	p.inset_shadow = function(): string
		return if s.focused:get() then "$horizon.inset.focus" else "$horizon.inset.well"
	end
	-- The validation ring (web `ring-2`, a box-shadow outside the edge): an
	-- outline at the edge. Fields show focus by the lift, never a ring, so
	-- the outline is free for it.
	p.outline = function(): number
		return if RING[s.validation()] then RING_WIDTH else 0
	end
	p.outline_offset = 0
	p.outline_color = function(): string
		return RING[s.validation()] or "$horizon.color.line"
	end
	local hovered = s.hovered
	p.on_hover = function(inside: boolean)
		hovered:set(inside)
	end
	return p
end

-- A bare editor inside a well (web FIELD_BARE): no fill, border, padding or
-- ring of its own; the well draws them. Adds to `p` and returns it.
function M.bare(p: { [any]: any }, mono: boolean?): { [any]: any }
	p.font = if mono then "$horizon.font.mono" else M.TEXT.font
	p.text_size = M.TEXT.text_size
	p.line_height = M.TEXT.line_height
	p.color = "$horizon.color.fg"
	p.placeholder_color = "$horizon.color.fg_subtle"
	p.caret_color = "$horizon.color.accent"
	-- (Clear: the well is the field's.)
	p.bg = "$horizon.depth.clear"
	p.hover = { bg = "$horizon.depth.clear" }
	p.focus = { outline = 0, border = 0 }
	p.px = "$horizon.space.0"
	p.py = "$horizon.space.0"
	p.rounded = 0
	p.border = 0
	-- (The well dims as a whole: never twice.)
	p.dim = false
	return p
end

return M
