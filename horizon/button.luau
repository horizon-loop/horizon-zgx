-- HzButton: the action control, a pill of the control height with a medium
-- label, optional leading and trailing icons, the variant's fill and its
-- hover, pressed, focused, disabled and loading looks (web: horizon-ui
-- `Button`, components/actions/Button.tsx; desktop HzButton).
--
--   HzButton { title = "Deploy", variant = "primary", icon = "rocket", action = deploy }
--
-- `secondary` (the default) is a keycap (web `hz-key`): its gradient face
-- is a fill shader, which zgx's `hover`/`active` styles can't restyle, so it
-- follows its own hover and press (docs/Gaps.md). The other fills take
-- plain interaction styles, as the web's classes do.

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Variant = "primary" | "accent" | "secondary" | "soft" | "ghost" | "danger" | "ai"
export type Icon = icons.Name | Node

export type Props = {
	title: string?,
	variant: Variant?,
	size: control.Size?,
	-- Leading icon (desktop `leading`): an icon name or a node.
	icon: Icon?,
	-- Trailing icon or node (a shortcut).
	trailing: Icon?,
	full_width: boolean?,
	-- A spinner in the leading icon's place; clicks ignored, still focusable.
	is_loading: any?,
	disabled: any?,
	action: (() -> ())?,
	-- Accessible name where there is no title (HzIconButton's `label`).
	label: string?,
	-- Names the button node (a component's own id is lost on a root with a
	-- `tooltip`, as HzIconButton's is, so the root takes it itself).
	id: string?,
}

-- The web's `bg-hz-ai`: `linear-gradient(110deg, ai-1, ai-2 55%, ai-3)`.
-- zgx's `gradient` takes no theme colours (docs/Gaps.md), so a fill shader
-- draws CSS's angled gradient line from the three tokens.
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

-- hz-literal: per size, label type and icon edge (web SIZE: `text-hz-sm
-- [&_svg]:size-3.5`, `text-hz-base [&_svg]:size-4`, `text-hz-md
-- [&_svg]:size-4`; the icon edges are literals there too).
local TYPE = {
	sm = { size = "$horizon.text.sm.size", line = "$horizon.text.sm.line", icon = 14 },
	md = { size = "$horizon.text.base.size", line = "$horizon.text.base.line", icon = 16 },
	lg = { size = "$horizon.text.md.size", line = "$horizon.text.md.line", icon = 16 },
}

-- hz-literal: interaction looks (web VARIANT/STATE): opacity, brightness
-- and the 0.97 press scale are literals there too.
local PRESS = 0.97
local LOOK: { [Variant]: { [string]: any } } = {
	primary = {
		bg = "$horizon.color.ink",
		color = "$horizon.color.on_ink",
		shadow = "$horizon.shadow.fill",
		inset_shadow = "$horizon.inset.fill",
		hover = { opacity = 0.9 },
		active = { opacity = 0.8, scale = PRESS },
	},
	accent = {
		bg = "$horizon.color.accent_solid",
		color = "$horizon.color.fg_on_accent",
		shadow = "$horizon.shadow.fill",
		inset_shadow = "$horizon.inset.fill",
		hover = { brightness = 0.95 },
		active = { brightness = 0.9, scale = PRESS },
	},
	soft = {
		bg = "$horizon.color.hover_2",
		color = "$horizon.color.fg",
		hover = { bg = "$horizon.color.pressed" },
		active = { bg = "$horizon.color.pressed", scale = PRESS },
	},
	ghost = {
		-- (Fully transparent: no fill at rest.)
		bg = "transparent",
		color = "$horizon.color.fg_muted",
		shadow = false,
		inset_shadow = false,
		hover = { bg = "$horizon.color.hover", color = "$horizon.color.fg" },
		active = { bg = "$horizon.color.pressed", color = "$horizon.color.fg", scale = PRESS },
	},
	danger = {
		bg = "$horizon.color.danger_solid",
		color = "$horizon.color.fg_on_accent",
		shadow = "$horizon.shadow.fill",
		inset_shadow = "$horizon.inset.fill",
		hover = { brightness = 0.95 },
		active = { brightness = 0.9, scale = PRESS },
	},
	ai = {
		bg = "$horizon.color.ai_2",
		color = "$horizon.color.fg_on_accent",
		shadow = "$horizon.shadow.ai_fill",
		inset_shadow = "$horizon.inset.ai_fill",
		hover = { brightness = 1.1 },
		active = { brightness = 0.95, scale = PRESS },
	},
}

-- A ghost that can be toggled on (HzIconButton `is_on`): off, the ghost
-- look; on, sunk with the key-down fill and shadows (web SELECTED_GHOST),
-- which hover and press keep.
local GHOST = ui.variants {
	base = {},
	variants = {
		selected = {
			[false] = LOOK.ghost,
			[true] = {
				bg = "$horizon.color.key_down",
				color = "$horizon.color.fg",
				shadow = "$horizon.shadow.key_down",
				inset_shadow = "$horizon.inset.key_down",
				hover = { bg = "$horizon.color.key_down", color = "$horizon.color.fg" },
				active = { bg = "$horizon.color.key_down", color = "$horizon.color.fg" },
			},
		},
	},
	defaults = { selected = false },
}

-- The fill shaders of the gradient variants.
local FILL: { [Variant]: { [string]: any } } = {
	primary = hzDepth.fill("horizon.gradient.ink"),
	accent = hzDepth.fill("horizon.gradient.accent"),
	ai = {
		bg_shader = AI,
		shader_params = { "$horizon.color.ai_1", "$horizon.color.ai_2", "$horizon.color.ai_3" },
		shader_clock = false,
	},
}

-- The indeterminate arc (web Spinner: a 20% ring and a quarter arc, stroke
-- 2 in a 16 box), in the button's text colour.
local SPINNER = [[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16" fill="none"><circle cx="8" cy="8" r="6" stroke="currentColor" stroke-opacity="0.2" stroke-width="2"/><path d="M8 2a6 6 0 0 1 6 6" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg>]]

local function spinner(edge: number): Node
	-- hz-literal: one turn each 0.8 s (web hz-animate-spin, a literal
	-- there too), only while it shows; still under reduced motion.
	local turn = if ui.prefers.reduced_motion:peek()
		then nil
		else ui.loop { from = 0, to = 360, duration = 800, ease = "linear", yoyo = false }
	return ui.svg { code = SPINNER, w = edge, h = edge, shrink = 0, tint = "currentColor", rotate = turn }
end

local function glyph(icon: Icon, edge: number): Node
	if type(icon) == "string" then
		return icons.svg(icon :: icons.Name, { size = edge })
	end
	return icon :: Node
end

export type Options = {
	-- Icon only: a square at the control height, radius control (HzIconButton).
	square: boolean?,
	-- Toggled on (HzIconButton `is_on`): a keycap or ghost sunk, an ai ring.
	selected: any?,
}

-- The button for `props`, inside a component's build (it keeps hover and
-- press state). HzIconButton draws through it.
local function render(props: Props, options: Options?): Node
	local opts = options or {}
	local variant: Variant = props.variant or "secondary"
	local size: control.Size = props.size or "md"
	local type_ = TYPE[size]
	assert(type_, `HzButton: size is "sm", "md" or "lg", not "{size}"`)
	local look = if variant == "secondary" then nil else LOOK[variant]
	assert(variant == "secondary" or look, `HzButton: no variant "{variant}"`)
	local loading = props.is_loading
	local disabled = props.disabled
	local selected = opts.selected
	local function is_loading(): boolean
		return control.value(loading) == true
	end
	local function is_disabled(): boolean
		return control.value(disabled) == true
	end
	local function is_selected(): boolean
		return control.value(selected) == true
	end

	local p: { [any]: any } = {
		role = "button",
		id = props.id,
		label = props.label or props.title,
		-- An icon button's name is its tooltip too (web IconButton).
		tooltip = if opts.square then props.label else nil,
		selected = if selected ~= nil then is_selected else nil,
		h = control.HEIGHT[size],
		px = if opts.square then 0 else `$horizon.button.px.{size}`,
		w = if opts.square then control.HEIGHT[size] else nil,
		w_full = props.full_width or nil,
		shrink = 0,
		gap = "$horizon.space.6",
		items = "center",
		justify = "center",
		rounded = if opts.square then "$horizon.radius.control" else "$radius.full",
		cursor = function(): string
			return if is_disabled() then "not_allowed" elseif is_loading() then "progress" else "default"
		end,
		focusable = function(): boolean
			return not is_disabled()
		end,
		focus = control.ring,
		disabled = function(): boolean
			return is_disabled()
		end,
		opacity = function(): number
			return if is_disabled() then control.DISABLED_OPACITY else 1
		end,
		on_click = function()
			if not is_loading() and not is_disabled() and props.action then
				props.action()
			end
		end,
	}

	if variant == "secondary" then
		-- The keycap, following its own hover and press (hzDepth.live_key).
		hzDepth.live_key(p, { selected = is_selected, disabled = is_disabled })
		p.color = "$horizon.color.fg"
		-- (Its gradient is a fill shader: see the fills below.)
		if disabled ~= nil and disabled ~= false then
			p.layer = true
		end
	else
		local fill = FILL[variant]
		if variant == "ghost" and selected ~= nil then
			-- Toggled on: sunk (web SELECTED_GHOST), and stays so on hover and
			-- press; chosen by a function, so zgx restyles it in place.
			p.variants = GHOST { selected = is_selected }
		else
			for k, v in look :: { [string]: any } do
				p[k] = v
			end
		end
		if fill then
			for k, v in fill do
				p[k] = v
			end
			-- A fill shader ignores its node's `opacity`: a button that can be
			-- disabled paints as one layer, which the dimming fades whole.
			if disabled ~= nil and disabled ~= false then
				p.layer = true
			end
		end
		if variant == "ai" and selected ~= nil then
			-- Toggled on: a 2-point ai ring a point off the edge (web
			-- `ring-2 ring-hz-ai-2 ring-offset-1`); focus draws over it.
			p.outline = function(): number
				return if is_selected() then control.points("$horizon.focus.width") else 0
			end
			p.outline_offset = "$horizon.focus.offset"
			p.outline_color = "$horizon.color.ai_2"
		end
	end

	-- No hover or press look while disabled.
	if disabled == true then
		p.hover, p.active = nil, nil
	end

	local edge = type_.icon
	local children: { Node } = {}
	if loading ~= nil and loading ~= false then
		table.insert(children, ui.show(is_loading, spinner(edge)))
		if props.icon then
			table.insert(
				children,
				ui.show(function(): boolean
					return not is_loading()
				end, glyph(props.icon, edge))
			)
		end
	elseif props.icon then
		table.insert(children, glyph(props.icon, edge))
	end
	if props.title and props.title ~= "" then
		table.insert(
			children,
			ui.text {
				props.title,
				truncate = true,
				font = "$horizon.font.sans",
				text_size = type_.size,
				line_height = type_.line,
				weight = "$horizon.weight.medium",
			}
		)
	end
	if props.trailing then
		table.insert(children, glyph(props.trailing, edge))
	end
	for _, child in children do
		table.insert(p, child)
	end
	return ui.row(p)
end

local HzButton = ui.component(function(props: Props): Node
	return render(props)
end)

return setmetatable({ render = render }, {
	__call = function(_, props: Props): Node
		return HzButton(props)
	end,
})
