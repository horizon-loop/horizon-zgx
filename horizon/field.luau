-- HzField: a single-line text field in a sunken well: lighter under the
-- pointer, lifted to the surface with the focus glow while it is being
-- typed in (web: horizon-ui `TextField`, components/inputs/TextField.tsx,
-- and `SearchField` for the pill; desktop HzTextField on HzFieldWell).
--
--   local query = ui.state("query", "")
--   HzField { placeholder = "Search", text = query, icon = "search", shape = "pill" }
--
-- Without `text` it shows the placeholder only (native: a field that opens
-- search elsewhere). Return calls `on_submit` with the text. Fields show
-- focus by the lift, not the ring (web ruling R37); zgx has no
-- `:focus-within`, so the well follows its input's focus itself.
--
-- The desktop's extras: `validation` (a 2-point ring; inside an HzFormField
-- the form field's when not given), `clearable` (a clear button while
-- filled, which calls `on_clear`), `mono` text, and `trailing` /
-- `empty_trailing` nodes after the text (the latter only while it is empty:
-- a shortcut hint), and `secure` (a password field: a bullet per character,
-- web `type="password"`).

local control = require("@self/control")
local icons = require("@self/icons")
local well = require("@self/well")

export type Props = {
	placeholder: string,
	text: any?,
	icon: icons.Name?,
	shape: ("rounded" | "pill")?,
	size: control.Size?,
	on_submit: ((text: string) -> ())?,
	disabled: any?,
	validation: any?,
	clearable: boolean?,
	on_clear: (() -> ())?,
	mono: boolean?,
	trailing: Node?,
	empty_trailing: Node?,
	secure: boolean?,
}

-- hz-literal: the leading icon's edge (web `[&_svg]:size-4`), the clear
-- button's 20 circle and its 12 glyph (web `size-5`, `size-3`): literals
-- there too.
local ICON = 16
local CLEAR = 20
local CLEAR_ICON = 12

-- The clear button (web TextField's `aria-label="Clear"`): a 20 circle,
-- subtle; under the pointer the hover fill and the foreground.
local function clear_button(on_click: () -> ()): Node
	return ui.row {
		role = "button",
		label = "Clear",
		focusable = true,
		focus = control.ring,
		w = CLEAR,
		h = CLEAR,
		shrink = 0,
		items = "center",
		justify = "center",
		rounded = "$radius.full",
		color = "$horizon.color.fg_subtle",
		cursor = "default",
		hover = { bg = "$horizon.color.hover", color = "$horizon.color.fg" },
		on_click = on_click,
		icons.svg("x", { size = CLEAR_ICON }),
	}
end

return ui.component(function(props: Props): Node
	local size: control.Size = props.size or "md"
	local height = well.HEIGHT[size]
	assert(height, `HzField: size is "sm", "md" or "lg", not "{size}"`)
	local shape = props.shape or "rounded"
	assert(shape == "rounded" or shape == "pill", `HzField: shape is "rounded" or "pill", not "{shape}"`)
	local disabled = props.disabled
	local function is_disabled(): boolean
		return control.value(disabled) == true
	end
	local focused = ui.use_state(false)
	local hovered = ui.use_state(false)
	local ctx = well.context()

	local p: { [any]: any } = well.apply({
		h = height,
		px = "$horizon.space.12",
		gap = "$horizon.space.8",
		items = "center",
		-- As wide as it is given (native `maxWidth: .infinity`, web a block).
		w_full = true,
		min_w = 0,
		rounded = if shape == "pill" then "$radius.full" else "$horizon.radius.field",
	}, {
		focused = focused,
		hovered = hovered,
		disabled = is_disabled,
		validation = well.validation(props.validation, ctx),
	})
	if props.icon then
		table.insert(p, icons.svg(props.icon, { size = ICON, tint = "$horizon.color.fg_subtle" }))
	end
	local text = props.text
	if text == nil then
		table.insert(
			p,
			control.text {
				props.placeholder,
				truncate = true,
				font = if props.mono then "$horizon.font.mono" else well.TEXT.font,
				text_size = well.TEXT.text_size,
				line_height = well.TEXT.line_height,
				color = "$horizon.color.fg_subtle",
			}
		)
		if props.empty_trailing then
			table.insert(p, props.empty_trailing)
		end
	else
		local value = control.binding(text, "")
		local function empty(): boolean
			return value:get() == ""
		end
		table.insert(
			p,
			ui.input(well.bare({
				value = value,
				label = (ctx and ctx.label) or props.placeholder,
				placeholder = props.placeholder,
				h = "100%",
				grow = 1,
				w = 0,
				min_w = 0,
				read_only = is_disabled,
				secure = props.secure,
				disabled = is_disabled,
				on_focus = function()
					focused:set(true)
				end,
				on_blur = function()
					focused:set(false)
				end,
				on_key = function(e): boolean
					if e.key == "Enter" and props.on_submit then
						props.on_submit(value:peek())
						return true
					end
					return false
				end,
			}, props.mono))
		)
		if props.clearable then
			table.insert(
				p,
				ui.show(function(): boolean
					return not empty() and not is_disabled()
				end, clear_button(function()
					value:set("")
					if props.on_clear then
						props.on_clear()
					end
				end))
			)
		end
		if props.empty_trailing then
			table.insert(p, ui.show(empty, props.empty_trailing))
		end
	end
	if props.trailing then
		table.insert(p, props.trailing)
	end
	return ui.row(p)
end)
