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
local HzSpinner = require("@self/spinner")
local HzTooltip = require("@self/tooltip")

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
	-- Agent cards (ZgxBig): the web's narrow agent-card buttons, a `size`
	-- button restyled `h-hz-control-lg text-hz-base` (Question.tsx,
	-- ReviewFinding.tsx): `tall` takes the control_lg height and base type,
	-- keeping the size's padding and icon; `px` (a space token) replaces the
	-- side padding (Question's `px-4`, `$horizon.agent.narrow_px`).
	tall: boolean?,
	px: string?,
	-- end Agent cards
}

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
	ai = hzDepth.ai_fill(),
}

-- The indeterminate arc (HzSpinner), in the button's text colour.
local function spinner(edge: number): Node
	return HzSpinner { size = edge }
end

local function glyph(icon: Icon, edge: number): Node
	if type(icon) == "string" then
		return icons.svg(icon :: icons.Name, { size = edge })
	end
	return icon :: Node
end

export type Position = { is_first: boolean, is_last: boolean, trims: boolean?, pill: boolean? }

export type Options = {
	-- Icon only: a square at the control height, radius control (HzIconButton).
	square: boolean?,
	-- Toggled on (HzIconButton `is_on`): a keycap or ghost sunk, an ai ring.
	selected: any?,
	-- A square's label as its tooltip (default true; native `tooltip:`).
	tooltip: boolean?,
	-- Its place in an attached run (native HzButtonGroupPosition); else the
	-- one an enclosing HzButtonGroup provides (`horizon.button_group`).
	position: Position?,
}

-- The button for `props`, inside a component's build (it keeps hover and
-- press state). HzIconButton draws through it.
local function render(props: Props, options: Options?): Node
	local opts = options or {}
	local variant: Variant = props.variant or "secondary"
	local size: control.Size = props.size or "md"
	local type_ = TYPE[size]
	-- Agent cards (ZgxBig): a tall button's base type, its size's icon.
	if props.tall and type_ then
		type_ = { size = TYPE.md.size, line = TYPE.md.line, icon = type_.icon }
	end
	-- end Agent cards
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
		-- An icon button's name is its tooltip too, below it (web IconButton
		-- `side="bottom"`; HzTooltip, after this table).
		selected = if selected ~= nil then is_selected else nil,
		h = if props.tall then control.HEIGHT.lg else control.HEIGHT[size],
		px = if opts.square then 0 else (props.px or `$horizon.button.px.{size}`),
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
	if opts.square and opts.tooltip ~= false and props.label then
		for k, v in HzTooltip.props(props.label, { side = "bottom" }) do
			p[k] = v
		end
	end
	-- In an attached run (HzButtonGroup `attached`, HzSplitButton): the
	-- corners that meet a neighbour squared, and every labelled button but
	-- the last moving 1 point of its padding from its start to its end (the
	-- next one's ring covers it).
	local position = opts.position or ui.use_context("horizon.button_group", nil)
	if position then
		-- (A square in a pill run, HzSplitButton's chevron, takes the pill's outer corners.)
		-- hz-literal: `corners` takes no `$radius.full`, so a pill's corner is half its height.
		local r = if position.pill or p.rounded == "$radius.full"
			then control.points(control.HEIGHT[size]) / 2
			else p.rounded
		p.rounded = 0
		p.corners = {
			tl = if position.is_first then r else 0,
			bl = if position.is_first then r else 0,
			tr = if position.is_last then r else 0,
			br = if position.is_last then r else 0,
		}
		if position.trims ~= false and not position.is_last and not opts.square then
			-- The web ButtonGroup's trim: a point from start to end (`ps-[13px] pe-[15px]` at md).
			p.px = nil
			p.pl = `$horizon.button_group.{size}.ps`
			p.pr = `$horizon.button_group.{size}.pe`
		end
	end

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
			control.text {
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
