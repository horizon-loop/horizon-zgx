-- HzCheckbox: a checkbox with a well box that turns to ink when checked, its
-- mark showing (web: horizon-ui `Checkbox`, components/inputs/Checkbox.tsx;
-- desktop HzCheckbox and HzCheckboxBox, Components/Inputs/HzCheckbox.swift).
--
--   local wrap = ui.state("wrap", "checked")
--   HzCheckbox { title = "Wrap lines", checked = wrap, description = "Soft-wrap long lines" }
--   HzCheckbox { title = "Format on save", is_on = format_on_save } -- a boolean state
--
-- `checked` is "unchecked", "checked" or "indeterminate" (native
-- HzCheckedState), a state the checkbox writes or a plain value it keeps
-- itself; `is_on` binds a boolean instead. A click on the box or its row,
-- Space or Return toggles it (indeterminate turns checked). The box is 16
-- with the chip radius, 1 below the label's top, 8 from it; a description
-- follows 2 below in sm subtle. Off: the well with a strong hairline ring,
-- darker under the pointer; on: the ink fill, brighter under the pointer;
-- pressed it shrinks to 90%; keyboard focus draws the ring.
--
-- `HzCheckbox.Box { checked, hovered? }` is the bare box (native
-- HzCheckboxBox) for rows that manage their own interaction (a grid's
-- select column): not focusable, no label, no handlers.

local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Checked = "unchecked" | "checked" | "indeterminate"

export type Props = {
	title: string?,
	checked: any?,
	is_on: any?,
	description: string?,
	disabled: any?,
	-- Accessible name where there is no title.
	label: string?,
	-- false: not a Tab stop (a parent manages focus, as a grid row).
	focusable: boolean?,
}

export type BoxProps = { checked: any, hovered: any? }

-- hz-literal: the box's 16 and the mark's 12 (web `size-4`, `size-3`), the
-- pressed scale (web `active:scale-90`), the ink's hover brightness (web
-- `hover:brightness-110`): literals there too.
local BOX = 16
local MARK = 12
local PRESS = 0.9
local BRIGHT = 1.1
-- (The mark centred in the box.)
local INSET = (BOX - MARK) / 2

-- The marks (web Checkbox's svg: a 16 viewBox at 12, stroke 2, round).
local CHECK = [[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3.5 8.5 6.5 11.5 12.5 4.5"/></svg>]]
local DASH = [[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 8h8"/></svg>]]

local function with(base: { [string]: any }, more: { [any]: any }): { [any]: any }
	for k, v in base do
		more[k] = v
	end
	return more
end

-- A value that eases to 1 while `on()` holds and to 0 otherwise, over
-- `duration` (at once under reduced motion; nothing moves as it appears).
local function fade(on: () -> boolean, duration: string): any
	local m = control.motion(duration, "horizon.ease.out")
	if not m then
		return function(): number
			return if on() then 1 else 0
		end
	end
	return ui.tween(ui.computed(on), { from = 0, to = 1, duration = m.duration, ease = m.ease })
end

-- The 16 box for `state()`. `live`: it follows its own hover and press
-- (zgx interaction styles); else `hovered()` gives the hover look.
local function box(state: () -> Checked, live: boolean, hovered: (() -> boolean)?, extra: { [any]: any }?): Node
	local function on(): boolean
		return state() ~= "unchecked"
	end
	local function hover(): boolean
		return hovered ~= nil and hovered()
	end
	-- On: the ink fill (web `bg-hz-ink-fill shadow-hz-fill`), a layer over
	-- the well that fades in, so its fill shader never changes.
	local ink = ui.div(with(hzDepth.fill("horizon.gradient.ink"), {
		absolute = true,
		left = 0,
		top = 0,
		right = 0,
		bottom = 0,
		rounded = "$horizon.radius.chip",
		bg = "$horizon.color.ink",
		shadow = "$horizon.shadow.fill",
		inset_shadow = "$horizon.inset.fill",
		opacity = fade(on, "horizon.duration.1"),
		-- Under the pointer, brighter (web `hover:brightness-110`).
		brightness = if live then nil else function(): number
			return if hover() then BRIGHT else 1
		end,
		hover = if live then { brightness = BRIGHT } else nil,
	}))
	-- The marks, in the on-ink colour; the web draws them in (a dash offset
	-- over 180 ms): here they fade in over the same time (docs/Gaps.md).
	local function mark(code: string, shown: () -> boolean): Node
		return ui.svg {
			code = code,
			absolute = true,
			left = INSET,
			top = INSET,
			w = MARK,
			h = MARK,
			tint = "$horizon.color.on_ink",
			pointer_events = "none",
			opacity = fade(shown, "horizon.duration.2"),
		}
	end
	local p: { [any]: any } = {
		relative = true,
		shrink = 0,
		w = BOX,
		h = BOX,
		-- (Web `mt-px`: a point lower than the label's top.)
		y = 1,
		rounded = "$horizon.radius.chip",
		-- Off: the well (web `hz-well ring-1 ring-hz-line-strong`), the ring a
		-- 1-point outline at the edge.
		bg = function(): string
			return if not live and hover() and not on() then "$horizon.depth.well_hover" else "$horizon.color.well"
		end,
		shadow = "$horizon.shadow.well",
		inset_shadow = "$horizon.inset.well",
		outline = function(): number
			return if on() then 0 else 1
		end,
		outline_offset = 0,
		outline_color = "$horizon.color.line_strong",
		ink,
		mark(CHECK, function(): boolean
			return state() == "checked"
		end),
		mark(DASH, function(): boolean
			return state() == "indeterminate"
		end),
	}
	if live then
		p.hover = { bg = "$horizon.depth.well_hover" }
		p.active = { scale = PRESS }
	end
	for k, v in extra or {} do
		p[k] = v
	end
	return ui.div(p)
end

local function read(v: any): Checked
	local c = control.value(v)
	if c == true then
		return "checked"
	elseif c == false or c == nil then
		return "unchecked"
	end
	return c :: Checked
end

local HzCheckbox = ui.component(function(props: Props): Node
	-- The binding: `is_on` (a boolean) or `checked` (a Checked), else its own.
	local state: () -> Checked
	local write: (Checked) -> ()
	if props.is_on ~= nil then
		local is_on = control.binding(props.is_on, false)
		state = function(): Checked
			return if is_on:get() then "checked" else "unchecked"
		end
		write = function(c: Checked)
			is_on:set(c ~= "unchecked")
		end
	else
		local checked = control.binding(props.checked, "unchecked")
		state = function(): Checked
			return read(checked:get())
		end
		write = function(c: Checked)
			checked:set(c)
		end
	end
	local disabled = props.disabled
	local function is_disabled(): boolean
		return control.value(disabled) == true
	end
	local function toggle()
		if not is_disabled() then
			-- (Radix: indeterminate turns checked.)
			write(if state() == "checked" then "unchecked" else "checked")
		end
	end
	local focusable = props.focusable ~= false
	local the_box = box(state, true, nil, {
		role = "checkbox",
		label = props.label or props.title,
		checked = function(): boolean
			return state() ~= "unchecked"
		end,
		focusable = function(): boolean
			return focusable and not is_disabled()
		end,
		disabled = is_disabled,
		focus = control.ring,
		on_click = toggle,
		-- (A checkbox takes Space alone; the desktop's Return toggles too.)
		on_key = function(e): boolean
			if e.key == "Enter" then
				toggle()
				return true
			end
			return false
		end,
	})

	local row: { [any]: any } = {
		items = "start",
		gap = "$horizon.space.8",
		-- A disabled box's fill shader ignores `opacity`: it paints as one
		-- layer, which the dimming fades whole.
		layer = (disabled ~= nil and disabled ~= false) or nil,
		opacity = function(): number
			return if is_disabled() then control.DISABLED_OPACITY else 1
		end,
		cursor = function(): string
			return if is_disabled() then "not_allowed" else "pointer"
		end,
		on_click = toggle,
		the_box,
	}
	if props.title or props.description then
		local text: { [any]: any } = { gap = "$horizon.space.2", min_w = 0, shrink = 1 }
		if props.title then
			table.insert(text, control.text {
				props.title,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.md.size",
				line_height = "$horizon.text.md.line",
				color = "$horizon.color.fg",
			})
		end
		if props.description then
			table.insert(text, control.text {
				props.description,
				literal = true,
				wrap = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_subtle",
			})
		end
		table.insert(row, ui.column(text))
	end
	return ui.row(row)
end)

-- The bare box (native HzCheckboxBox): `checked` a Checked or boolean
-- (value, state or function), `hovered` a boolean (value, state or function).
local Box = ui.component(function(props: BoxProps): Node
	return box(function(): Checked
		return read(props.checked)
	end, false, function(): boolean
		return control.value(props.hovered) == true
	end, { aria_hidden = true })
end)

return setmetatable({ Box = Box }, {
	__call = function(_, props: Props): Node
		return HzCheckbox(props)
	end,
})
