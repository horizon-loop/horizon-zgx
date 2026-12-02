-- HzRadioGroup: an exclusive choice among a few options that all stay in
-- view, each a 16 well circle beside its label (and description) that turns
-- to ink with a dot when chosen (web: horizon-ui `RadioGroup` and `Radio`,
-- components/inputs/Radio.tsx; A2UI `RadioGroup`; no HorizonDesktop file).
--
--   local strategy = ui.state("strategy", 1)
--   HzRadioGroup {
--   	options = {
--   		{ value = "merge", label = "Merge", description = "Keep every commit" },
--   		{ value = "squash", label = "Squash and merge" },
--   	},
--   	selection = strategy,
--   	label = "Merge strategy",
--   }
--
-- `options` are strings or `{ value?, label, description?, disabled? }`;
-- `selection` the chosen option's index (1-based, a state the group writes,
-- or a plain value it keeps itself; 0 or nil for none). One Tab stop (the
-- chosen radio); the arrows move to the next option and choose it, as
-- Radix's do; a click on a radio or its label, or Space, chooses.
-- `orientation = "horizontal"` lays them in a wrapping row.

local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Option = string | { value: string?, label: string, description: string?, disabled: boolean? }

export type Props = {
	options: { Option },
	selection: any?,
	orientation: ("vertical" | "horizontal")?,
	disabled: any?,
	label: string?,
}

-- hz-literal: the radio's 16 and its 6 dot (web `size-4`, `size-1.5`), the
-- pressed scale (web `active:scale-90`) and the ink's hover brightness
-- (web `hover:brightness-110`): literals there too.
local BOX = 16
local DOT = 6
local PRESS = 0.9
local BRIGHT = 1.1
-- (The dot centred in the circle.)
local INSET = (BOX - DOT) / 2

local function with(base: { [string]: any }, more: { [any]: any }): { [any]: any }
	for k, v in base do
		more[k] = v
	end
	return more
end

-- 1 while `on()` holds, else 0, eased (at once under reduced motion).
local function ease(on: () -> boolean, duration: string, curve: string): any
	local m = control.motion(duration, curve)
	if not m then
		return function(): number
			return if on() then 1 else 0
		end
	end
	return ui.tween(ui.computed(on), { from = 0, to = 1, duration = m.duration, ease = m.ease })
end

return ui.component(function(props: Props): Node
	local orientation = props.orientation or "vertical"
	assert(
		orientation == "vertical" or orientation == "horizontal",
		`HzRadioGroup: orientation is "vertical" or "horizontal", not "{orientation}"`
	)
	local selection = control.binding(props.selection, 0)
	local function group_disabled(): boolean
		return control.value(props.disabled) == true
	end

	local group: { [any]: any } = {
		role = "radiogroup",
		label = props.label,
		focus_group = if orientation == "vertical" then "vertical" else "horizontal",
		items = "start",
	}
	if orientation == "vertical" then
		group.gap = "$horizon.space.12"
	else
		group.flex_wrap = true
		group.gap_x = "$horizon.space.24"
		group.gap_y = "$horizon.space.12"
	end

	for i, option in props.options do
		local text: string = if type(option) == "string" then option else option.label
		local description: string? = if type(option) == "table" then option.description else nil
		local own_disabled = type(option) == "table" and option.disabled == true
		local function is_disabled(): boolean
			return own_disabled or group_disabled()
		end
		local function chosen(): boolean
			return selection:get() == i
		end
		local function choose()
			if not is_disabled() and selection:peek() ~= i then
				selection:set(i)
			end
		end

		-- Chosen: the ink fill (web `data-[state=checked]:bg-hz-ink-fill
		-- shadow-hz-fill`), a layer over the well that fades in.
		local ink = ui.div(with(hzDepth.fill("horizon.gradient.ink"), {
			absolute = true,
			left = 0,
			top = 0,
			right = 0,
			bottom = 0,
			rounded = "$radius.full",
			bg = "$horizon.color.ink",
			shadow = "$horizon.shadow.fill",
			inset_shadow = "$horizon.inset.fill",
			opacity = ease(chosen, "horizon.duration.1", "horizon.ease.out"),
			hover = { brightness = BRIGHT },
		}))
		-- The dot (web `size-1.5 bg-current`, in the on-ink colour) scales in
		-- with the spring over 180 ms.
		local dot = ui.div {
			absolute = true,
			left = INSET,
			top = INSET,
			w = DOT,
			h = DOT,
			rounded = "$radius.full",
			bg = "$horizon.color.on_ink",
			pointer_events = "none",
			scale = ease(chosen, "horizon.duration.2", "horizon.ease.spring"),
		}
		local radio = ui.div {
			role = "radio",
			label = text,
			checked = chosen,
			selected = chosen,
			focusable = function(): boolean
				return not is_disabled()
			end,
			disabled = is_disabled,
			focus = control.ring,
			relative = true,
			shrink = 0,
			w = BOX,
			h = BOX,
			-- (Web `mt-px`.)
			y = 1,
			rounded = "$radius.full",
			-- Off: the well with a strong hairline ring (web CHOICE_OFF_ATTR).
			bg = "$horizon.color.well",
			shadow = "$horizon.shadow.well",
			inset_shadow = "$horizon.inset.well",
			outline = function(): number
				return if chosen() then 0 else 1
			end,
			outline_offset = 0,
			outline_color = "$horizon.color.line_strong",
			hover = { bg = "$horizon.depth.well_hover" },
			active = { scale = PRESS },
			on_click = choose,
			-- Arrows that move focus here choose it (Radix).
			on_focus = choose,
			ink,
			dot,
		}

		local labels: { [any]: any } = {
			gap = "$horizon.space.2",
			min_w = 0,
			shrink = 1,
			control.text {
				text,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.md.size",
				line_height = "$horizon.text.md.line",
				color = "$horizon.color.fg",
			},
		}
		if description then
			table.insert(labels, control.text {
				description,
				literal = true,
				wrap = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_subtle",
			})
		end
		local dims = own_disabled or props.disabled ~= nil
		table.insert(group, ui.row {
			items = "start",
			gap = "$horizon.space.8",
			-- A fill shader ignores `opacity`: a radio that can be disabled
			-- paints as one layer, which the dimming fades whole.
			layer = dims or nil,
			opacity = function(): number
				return if is_disabled() then control.DISABLED_OPACITY else 1
			end,
			cursor = function(): string
				return if is_disabled() then "not_allowed" else "pointer"
			end,
			on_click = choose,
			radio,
			ui.column(labels),
		})
	end
	return if orientation == "vertical" then ui.column(group) else ui.row(group)
end)
