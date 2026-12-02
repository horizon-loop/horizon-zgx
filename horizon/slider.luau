-- HzSlider: a well track, keycap thumbs and a value bubble while dragging or
-- keyboard-focused; one value is a slider, two a range (web: horizon-ui
-- `Slider`, components/inputs/Slider.tsx; desktop HzSlider,
-- Components/Inputs/HzSlider.swift).
--
--   local temperature = ui.state("temperature", 0.7)
--   HzSlider { value = temperature, label = "Temperature" }
--   HzSlider { values = budget, min = 0, max = 100, step = 1, marks = { 25, 50, 75 } }
--
-- `value` (a number) or `values` (a list of one or two) is a state the
-- slider writes, or a plain value it keeps itself. The 4-point track (well,
-- inner shadow) is 16 tall to hit; the range fills from the start (or
-- between the thumbs) in the tone (`accent`, or `ai` for the AI gradient);
-- marks are 4-point dots in the strong line colour; thumbs are 14 (the thumb
-- gradient and shadow), kept inside the track's ends, growing to 110% under
-- the pointer and while pressed. The readout (mono sm, muted, at least
-- `value_min_width` wide, right-aligned) follows 12 after the track.
--
-- Pointer: a press on the track moves the nearest thumb there and drags it.
-- Keyboard: arrows step (Shift: 10 steps), Page Up / Down 10 steps, Home /
-- End to the ends; range thumbs never cross.

local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Props = {
	value: any?,
	values: any?,
	min: number?,
	max: number?,
	step: number?,
	show_value: boolean?,
	value_min_width: number?,
	format: ((v: number) -> string)?,
	marks: { number }?,
	tone: ("accent" | "ai")?,
	label: string?,
	disabled: any?,
}

-- hz-literal: the hit height, the track's 4 and the thumb's 14, the marks' 4
-- (web `h-4`, `h-1`, `size-3.5`, `size-1`), the readout's least width (web
-- `min-w-8`) and the whole's (`min-w-40`), the thumb's 110% (web
-- `scale-110`): literals there too; the desktop's 2 and 0 to 2 by 0.1
-- defaults (web Slider `max = 2`, `step = 0.1`).
local HIT = 16
local TRACK = 4
local THUMB = 14
local MARK = 4
local READOUT = 32
local MIN_W = 160
local GROW = 1.1
local MAX = 2
local STEP = 0.1
local TRACK_TOP = (HIT - TRACK) / 2
local THUMB_TOP = (HIT - THUMB) / 2
local HALF_THUMB = THUMB / 2
local HALF_MARK = MARK / 2
local DECIMAL = 10

-- The web's default readout: one decimal.
local function one_decimal(v: number): string
	return string.format("%.1f", v)
end

-- The decimals a step shows (0.1 → 1, 0.25 → 2, 5 → 0).
local function decimals(step: number): number
	local s = tostring(step)
	local dot = string.find(s, ".", 1, true)
	return if dot then #s - dot else 0
end

-- `v` on the nearest step from `min`, rounded to the step's decimals and
-- kept inside the range (Radix's snapping; desktop HzSlider.snap).
local function snap(v: number, min: number, max: number, step: number): number
	local steps = math.round((v - min) / step)
	local scale = DECIMAL ^ decimals(step)
	local snapped = math.round((min + steps * step) * scale) / scale
	return math.clamp(snapped, min, max)
end

local function with(base: { [string]: any }, more: { [any]: any }): { [any]: any }
	for k, v in base do
		more[k] = v
	end
	return more
end

local M = {}
M.snap = snap

local HzSlider = ui.component(function(props: Props): Node
	local min = props.min or 0
	local max = props.max or MAX
	assert(max > min, "HzSlider: max is above min")
	local step = props.step or STEP
	local format = props.format or one_decimal
	local tone = props.tone or "accent"
	assert(tone == "accent" or tone == "ai", `HzSlider: tone is "accent" or "ai", not "{tone}"`)
	local disabled = props.disabled
	local function is_disabled(): boolean
		return control.value(disabled) == true
	end

	-- The binding, as a list: `values`, or `value` wrapped.
	local get: () -> { number }
	local put: ({ number }) -> ()
	local peek: () -> { number }
	if props.value ~= nil and props.values == nil then
		local value = control.binding(props.value, min)
		get = function()
			return { value:get() }
		end
		peek = function()
			return { value:peek() }
		end
		put = function(list)
			value:set(list[1])
		end
	else
		local values = control.binding(props.values, { min })
		get = function()
			return values:get()
		end
		peek = function()
			return values:peek()
		end
		put = function(list)
			values:set(list)
		end
	end
	local count = #peek()
	assert(count == 1 or count == 2, "HzSlider: one value or two") -- hz-literal: a count of thumbs, no size

	local function fraction(v: number): number
		return math.clamp((v - min) / (max - min), 0, 1)
	end
	-- Sets thumb `i` to `v` on a step, inside the range and its neighbours.
	local function set(i: number, v: number)
		local list = table.clone(peek())
		local s = snap(v, min, max, step)
		if i > 1 then
			s = math.max(s, list[i - 1])
		end
		if i < #list then
			s = math.min(s, list[i + 1])
		end
		if list[i] ~= s then
			list[i] = s
			put(list)
		end
	end

	local width = ui.use_state(0)
	-- The thumb a pointer drags (0: none) and the one whose bubble keyboard
	-- focus shows (0: none).
	local dragging = ui.use_state(0)
	local keyed = ui.use_state(0)
	local pressing = false

	local function at(x: number): number
		local w = width:peek()
		return min + math.clamp(if w > 0 then x / w else 0, 0, 1) * (max - min)
	end
	local function nearest(v: number): number
		local list = peek()
		local best = 1
		for i, x in list do
			if math.abs(x - v) < math.abs(list[best] - v) then
				best = i
			end
		end
		return best
	end

	-- Where thumb `i` sits: kept inside the track (Radix: its centre runs
	-- from half a thumb to the width less half a thumb).
	local function thumb_x(i: number): () -> number
		return function(): number
			local list = get()
			return fraction(list[i] or min) * math.max(0, width:get() - THUMB)
		end
	end

	local track: { [any]: any } = {
		relative = true,
		h = HIT,
		grow = 1,
		min_w = 0,
		on_resize = function(size)
			if width:peek() ~= size.w then
				width:set(size.w)
			end
		end,
		on_press = function(e)
			if is_disabled() then
				return
			end
			pressing = true
			local v = at(e.local_x)
			local i = nearest(v)
			dragging:set(i)
			set(i, v)
		end,
		on_pointer_move = function(e)
			local i = dragging:peek()
			if i > 0 then
				set(i, at(e.local_x))
			end
		end,
		on_release = function()
			pressing = false
			if dragging:peek() ~= 0 then
				dragging:set(0)
			end
		end,
		-- The track (web `h-1 rounded-full bg-hz-well shadow-hz-well`).
		ui.div {
			absolute = true,
			left = 0,
			right = 0,
			top = TRACK_TOP,
			h = TRACK,
			rounded = "$radius.full",
			bg = "$horizon.color.well",
			shadow = "$horizon.shadow.well",
			inset_shadow = "$horizon.inset.well",
		},
	}

	-- The range: from the start (or the first thumb) to the last thumb.
	local range: { [any]: any } = {
		absolute = true,
		top = TRACK_TOP,
		h = TRACK,
		rounded = "$radius.full",
		pointer_events = "none",
		left = function(): number
			local list = get()
			return if #list > 1 then fraction(list[1]) * width:get() else 0
		end,
		w = function(): number
			local list = get()
			local lo = if #list > 1 then fraction(list[1]) else 0
			return math.max(0, (fraction(list[#list]) - lo) * width:get())
		end,
	}
	if tone == "ai" then
		for k, v in hzDepth.ai_fill() do
			range[k] = v
		end
		range.bg = "$horizon.color.ai_2"
	else
		range.bg = "$horizon.color.accent"
	end
	table.insert(track, ui.div(range))

	for _, mark in props.marks or {} do
		table.insert(track, ui.div {
			absolute = true,
			top = TRACK_TOP,
			w = MARK,
			h = MARK,
			rounded = "$radius.full",
			bg = "$horizon.color.line_strong",
			pointer_events = "none",
			aria_hidden = true,
			left = function(): number
				return fraction(mark) * width:get() - HALF_MARK
			end,
		})
	end

	local bubble_gap = control.points("$horizon.space.6")
	for i = 1, count do
		local function bubble_shown(): boolean
			return dragging:get() == i or keyed:get() == i
		end
		-- The bubble (web: `rounded-hz-chip bg-hz-ink-fill px-1.5 py-0.5
		-- text-hz-xs text-hz-on-ink shadow-hz-2`, 6 above the thumb),
		-- centred on it through a zero-wide column.
		local bubble = ui.show(bubble_shown, ui.column {
			absolute = true,
			left = HALF_THUMB,
			bottom = THUMB + bubble_gap,
			w = 0,
			items = "center",
			pointer_events = "none",
			aria_hidden = true,
			ui.row(with(hzDepth.fill("horizon.gradient.ink"), {
				shrink = 0,
				px = "$horizon.space.6",
				py = "$horizon.space.2",
				rounded = "$horizon.radius.chip",
				bg = "$horizon.color.ink",
				shadow = "$horizon.shadow.elevation2",
				inset_shadow = "$horizon.inset.elevation2",
				control.text {
					function(): string
						return format(get()[i] or min)
					end,
					literal = true,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.xs.size",
					line_height = "$horizon.text.xs.line",
					color = "$horizon.color.on_ink",
				},
			})),
		})
		local name = props.label
		if name and count > 1 then
			name = `{name} {if i == 1 then "start" else "end"}`
		end
		table.insert(track, ui.div(with(hzDepth.fill("horizon.gradient.thumb"), {
			role = "slider",
			label = name,
			value = function(): number
				return get()[i] or min
			end,
			min = min,
			max = max,
			step = step,
			value_text = function(): string
				return format(get()[i] or min)
			end,
			on_change = function(v: number)
				if not is_disabled() then
					set(i, v)
				end
			end,
			keyboard = true,
			focusable = function(): boolean
				return not is_disabled()
			end,
			disabled = is_disabled,
			focus = control.ring,
			absolute = true,
			top = THUMB_TOP,
			left = 0,
			x = thumb_x(i),
			w = THUMB,
			h = THUMB,
			rounded = "$radius.full",
			bg = "$horizon.gradient.thumb.bottom",
			shadow = "$horizon.shadow.thumb",
			inset_shadow = "$horizon.inset.thumb",
			hover = if disabled == true then nil else { scale = GROW },
			active = if disabled == true then nil else { scale = GROW },
			scale = function(): number
				return if dragging:get() == i and not is_disabled() then GROW else 1
			end,
			on_focus = function()
				if not pressing then
					keyed:set(i)
				end
			end,
			on_blur = function()
				if keyed:peek() == i then
					keyed:set(0)
				end
			end,
			bubble,
		})))
	end

	local row: { [any]: any } = {
		w_full = true,
		min_w = MIN_W,
		gap = "$horizon.space.12",
		items = "center",
		layer = (disabled ~= nil and disabled ~= false) or nil,
		opacity = function(): number
			return if is_disabled() then control.DISABLED_OPACITY else 1
		end,
		ui.row(track),
	}
	if props.show_value ~= false then
		table.insert(row, control.text {
			function(): string
				local parts = {}
				for _, v in get() do
					table.insert(parts, format(v))
				end
				return table.concat(parts, " – ")
			end,
			literal = true,
			shrink = 0,
			min_w = props.value_min_width or READOUT,
			align = "right",
			font = "$horizon.font.mono",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			tabular = true,
			color = "$horizon.color.fg_muted",
		})
	end
	return ui.row(row)
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzSlider(props)
	end,
})
