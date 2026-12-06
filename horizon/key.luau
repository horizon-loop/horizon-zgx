-- HzKey: the tactile toolbar key, an icon on a keycap with a tooltip and an
-- optional live dot (web: horizon-ui `Key`, components/actions/Key.tsx;
-- desktop HzKey, Actions/HzToolbar.swift).
--
--   HzKey { icon = "pointer", label = "Select", action = select }
--   HzKey { icon = "wand", label = "Assist", is_on = assisting, live = "ai", tone = "ai" }
--
-- `size` sm (`size.key_sm`, 15 icon) or md (`size.key`, 18 icon); `shape`
-- square (key radius) or round; `look` raised (a keycap that sinks while
-- held, or while on) or ghost (no surface at rest, hover and press tint in
-- place, a key that is on is raised). Inside a toolbar (a subtree
-- providing `horizon.toolbar = { size }`, as HzToolbar does) a key defaults
-- to round, ghost and the toolbar's size; outside, square, raised, md.
-- With `is_on` (a state) it is a toggle. `tone` colours the icon (fg, ai_2,
-- danger); `live` puts a pulsing HzLiveDot top right; `state` shows a
-- hover, pressed or focused look statically (mocks). Its label is its
-- accessible name and an HzTooltip below it. The toolbar moves focus
-- between its keys (each has class `hz-key`).

local HzLiveDot = require("@self/live_dot")
local HzTooltip = require("@self/tooltip")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Size = "sm" | "md"
export type Shape = "square" | "round"
export type Look = "raised" | "ghost"
export type Tone = "default" | "ai" | "danger"
export type Props = {
	icon: icons.Name,
	label: string,
	is_on: any?,
	live: ("live" | "ai")?,
	size: Size?,
	shape: Shape?,
	look: Look?,
	tone: Tone?,
	state: ("hover" | "pressed" | "focused")?,
	disabled: any?,
	action: (() -> ())?,
	id: string?,
}

local SIDE = { sm = "$horizon.size.key_sm", md = "$horizon.size.key" }
local TONE: { [Tone]: string } = {
	default = "$horizon.color.fg",
	ai = "$horizon.color.ai_2",
	danger = "$horizon.color.danger",
}

return ui.component(function(props: Props): Node
	local toolbar = ui.use_context("horizon.toolbar", nil)
	local size: Size = props.size or (toolbar and toolbar.size) or "md"
	local shape: Shape = props.shape or (if toolbar then "round" else "square")
	local look: Look = props.look or (if toolbar then "ghost" else "raised")
	assert(SIDE[size], `HzKey: size is "sm" or "md", not "{size}"`)
	local tone: Tone = props.tone or "default"
	local toggle = props.is_on
	local function on(): boolean
		return toggle ~= nil and control.value(toggle) == true
	end
	local function disabled(): boolean
		return control.value(props.disabled) == true
	end
	local state = props.state
	local radius = if shape == "round" then "$radius.full" else "$horizon.radius.key"
	local p: { [any]: any } = {
		id = props.id,
		class = "hz-key",
		role = "button",
		label = props.label,
		selected = if toggle ~= nil then on else nil,
		w = SIDE[size],
		h = SIDE[size],
		shrink = 0,
		relative = true,
		items = "center",
		justify = "center",
		rounded = radius,
		color = TONE[tone],
		focusable = function(): boolean
			return not disabled()
		end,
		focus = control.ring,
		opacity = function(): number
			return if disabled() then control.DISABLED_OPACITY else 1
		end,
		cursor = function(): string
			return if disabled() then "not_allowed" else "default"
		end,
		on_click = function()
			if disabled() then
				return
			end
			if toggle ~= nil and control.is_state(toggle) then
				toggle:set(not toggle:peek())
			end
			if props.action then
				props.action()
			end
		end,
	}
	if state == "focused" then
		for k, v in control.ring do
			p[k] = v
		end
	end
	if look == "raised" then
		hzDepth.live_key(p, {
			selected = on,
			disabled = disabled,
			hovered = if state == "hover" then true else nil,
			down = if state == "pressed" then true else nil,
		})
		p.rounded = radius
		p.layer = if props.disabled ~= nil then true else nil
	else
		-- Ghost: a tint in place; on, the raised keycap (the segmented thumb's look).
		p.bg = if state == "pressed"
			then "$horizon.color.pressed"
			elseif state == "hover" then "$horizon.color.hover"
			else "transparent"
		p.hover = { bg = "$horizon.color.hover" }
		p.active = { bg = "$horizon.color.pressed" }
		if toggle ~= nil then
			table.insert(
				p,
				ui.show(
					on,
					ui.div(hzDepth("key", {
						absolute = true,
						left = 0,
						top = 0,
						right = 0,
						bottom = 0,
						rounded = radius,
						aria_hidden = true,
						pointer_events = "none",
					}))
				)
			)
		end
	end
	table.insert(p, icons.svg(props.icon, { size = control.metric(`horizon.key_icon.{size}`) :: number }))
	if props.live then
		table.insert(
			p,
			ui.div {
				absolute = true,
				-- (Insets take no token strings: points.)
				top = control.points("$horizon.space.4"),
				right = control.points("$horizon.space.4"),
				pointer_events = "none",
				HzLiveDot { kind = props.live },
			}
		)
	end
	for k, v in HzTooltip.props(props.label, { side = "bottom" }) do
		p[k] = v
	end
	return ui.row(p)
end)
