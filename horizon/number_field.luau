-- HzNumberField: a number in the field well with stacked stepper chevrons
-- (web: horizon-ui `NumberField`, components/inputs/NumberField.tsx; A2UI
-- `NumberField`; no HorizonDesktop file).
--
--   local timeout = ui.state("timeout", 30)
--   HzNumberField { value = timeout, min = 5, max = 120, step = 5, unit = "s" }
--
-- `value` is a number state the field writes (or a plain number it keeps
-- itself). ArrowUp / ArrowDown and the chevrons step it; what is typed
-- applies on Return or on leaving the field, kept to `min`…`max` and the
-- step's decimals; text that isn't a number goes back to the value. The
-- chevrons dim at the ends; they take no focus (web `tabIndex={-1}`).
-- `mono` draws the number in the mono face (HzField's `mono`).

local control = require("@self/control")
local icons = require("@self/icons")
local well = require("@self/well")

export type Props = {
	value: any?,
	min: number?,
	max: number?,
	step: number?,
	unit: string?,
	size: control.Size?,
	placeholder: string?,
	label: string?,
	validation: any?,
	disabled: any?,
	-- The number in `horizon.font.mono` (default the field's sans).
	mono: boolean?,
}

-- hz-literal: the web's defaults (`min = 0`, `max = 100`, `step = 1`), a
-- chevron key's 20×14 and its 12 glyph (web `h-3.5 w-5`, `size-3`):
-- literals there too.
local MAX = 100
local KEY_W = 20
local KEY_H = 14
local GLYPH = 12
local DECIMAL = 10

-- How many decimals `n` is written with (web `decimals`).
local function decimals(n: number): number
	local s = tostring(n)
	local dot = string.find(s, ".", 1, true)
	return if dot then #s - dot else 0
end

-- `n` as the web's `String(n)`: no trailing zeros.
local function text_of(n: number, precision: number): string
	local s = string.format(`%.{precision}f`, n)
	if string.find(s, ".", 1, true) then
		s = string.gsub(string.gsub(s, "0+$", ""), "%.$", "")
	end
	return s
end

-- A stepper key (web `stepper`): subtle; under the pointer the hover fill
-- and the foreground; dimmed at its end.
-- (`at_end` disables it; it dims only when the field itself is enabled,
-- which dims as a whole: web `!disabled && "disabled:opacity-45"`.)
local function key(icon: icons.Name, label: string, at_end: () -> boolean, off: () -> boolean, act: () -> ()): Node
	return ui.row {
		role = "button",
		label = label,
		focusable = false,
		w = KEY_W,
		h = KEY_H,
		items = "center",
		justify = "center",
		rounded = "$horizon.radius.chip",
		color = "$horizon.color.fg_subtle",
		cursor = "default",
		hover = { bg = "$horizon.color.hover", color = "$horizon.color.fg" },
		disabled = at_end,
		opacity = function(): number
			return if at_end() and not off() then control.DISABLED_OPACITY else 1
		end,
		on_click = function()
			if not at_end() then
				act()
			end
		end,
		icons.svg(icon, { size = GLYPH }),
	}
end

return ui.component(function(props: Props): Node
	local min = props.min or 0
	local max = props.max or MAX
	local step = props.step or 1
	local size: control.Size = props.size or "md"
	local height = well.HEIGHT[size]
	assert(height, `HzNumberField: size is "sm", "md" or "lg", not "{size}"`)
	local value = control.binding(props.value, min)
	local precision = math.max(decimals(step), decimals(min))
	local scale = DECIMAL ^ precision
	local function clamp(n: number): number
		return math.clamp(math.round(n * scale) / scale, min, max)
	end
	local disabled = props.disabled
	local function is_disabled(): boolean
		return control.value(disabled) == true
	end
	local function commit(n: number)
		local v = clamp(n)
		if value:peek() ~= v then
			value:set(v)
		end
	end
	local function nudge(dir: number)
		commit(value:peek() + dir * step)
	end
	local ctx = well.context()
	local focused = ui.use_state(false)
	local hovered = ui.use_state(false)
	local name = props.label or (ctx and ctx.label) or props.placeholder or ""

	local p = well.apply({
		role = "spinbutton",
		label = name,
		value = function(): number
			return value:get()
		end,
		min = min,
		max = max,
		step = step,
		on_change = function(v: number)
			if not is_disabled() then
				commit(v)
			end
		end,
		h = height,
		pl = "$horizon.space.12",
		pr = "$horizon.space.6",
		gap = "$horizon.space.8",
		items = "center",
		w_full = true,
		min_w = 0,
		ui.input(well.bare({
			-- Controlled: it shows the value; an edit applies on Return or
			-- on leaving the field (zgx's `on_commit`).
			value = function(): string
				return text_of(value:get(), precision)
			end,
			on_commit = function(t: string)
				local n = tonumber(t)
				if n then
					commit(n)
				end
			end,
			label = name,
			placeholder = props.placeholder,
			inputmode = "decimal",
			h = "100%",
			grow = 1,
			w = 0,
			min_w = 0,
			read_only = is_disabled,
			disabled = is_disabled,
			on_focus = function()
				focused:set(true)
			end,
			on_blur = function()
				focused:set(false)
			end,
			on_key = function(e: KeyEvent): boolean
				if is_disabled() then
					return false
				elseif e.key == "ArrowUp" then
					nudge(1)
					return true
				elseif e.key == "ArrowDown" then
					nudge(-1)
					return true
				end
				return false
			end,
		}, props.mono == true)),
	}, {
		focused = focused,
		hovered = hovered,
		disabled = is_disabled,
		validation = well.validation(props.validation, ctx),
	})
	if props.unit then
		table.insert(p, control.text {
			props.unit,
			literal = true,
			shrink = 0,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			color = "$horizon.color.fg_subtle",
		})
	end
	table.insert(p, ui.column {
		shrink = 0,
		key("chevronUp", "Increase", function(): boolean
			return is_disabled() or value:get() >= max
		end, is_disabled, function()
			nudge(1)
		end),
		key("chevronDown", "Decrease", function(): boolean
			return is_disabled() or value:get() <= min
		end, is_disabled, function()
			nudge(-1)
		end),
	})
	return ui.row(p)
end)
