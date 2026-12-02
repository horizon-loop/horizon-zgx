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

local control = require("@self/control")
local icons = require("@self/icons")

export type Props = {
	placeholder: string,
	text: any?,
	icon: icons.Name?,
	shape: ("rounded" | "pill")?,
	size: control.Size?,
	on_submit: ((text: string) -> ())?,
	disabled: any?,
}

-- Well heights (web WELL_HEIGHT: `h-hz-control-sm`, `h-hz-field`, `h-hz-field-lg`).
local HEIGHT = {
	sm = "$horizon.size.control_sm",
	md = "$horizon.size.field",
	lg = "$horizon.size.field_lg",
}

-- hz-literal: the leading icon's edge (web `[&_svg]:size-4`, a literal there too).
local ICON = 16

return ui.component(function(props: Props): Node
	local size: control.Size = props.size or "md"
	local height = HEIGHT[size]
	assert(height, `HzField: size is "sm", "md" or "lg", not "{size}"`)
	local shape = props.shape or "rounded"
	assert(shape == "rounded" or shape == "pill", `HzField: shape is "rounded" or "pill", not "{shape}"`)
	local disabled = props.disabled
	local function is_disabled(): boolean
		return control.value(disabled) == true
	end
	local focused = ui.use_state(false)
	local hovered = ui.use_state(false)

	local p: { [any]: any } = {
		h = height,
		px = "$horizon.space.12",
		gap = "$horizon.space.8",
		items = "center",
		-- As wide as it is given (native `maxWidth: .infinity`, web a block).
		w_full = true,
		min_w = 0,
		rounded = if shape == "pill" then "$radius.full" else "$horizon.radius.field",
		color = "$horizon.color.fg",
		cursor = function(): string
			return if is_disabled() then "not_allowed" else "text"
		end,
		opacity = function(): number
			return if is_disabled() then control.DISABLED_OPACITY else 1
		end,
		-- Rest: the well (web `hz-field`); under the pointer, lighter;
		-- focused, the surface with the focus glow.
		bg = function(): string
			if focused:get() then
				return "$horizon.color.surface"
			elseif hovered:get() and not is_disabled() then
				return "$horizon.depth.field_hover"
			end
			return "$horizon.color.well"
		end,
		shadow = function(): string
			return if focused:get() then "$horizon.shadow.focus" else "$horizon.shadow.well"
		end,
		inset_shadow = function(): string
			return if focused:get() then "$horizon.inset.focus" else "$horizon.inset.well"
		end,
		on_hover = function(inside: boolean)
			hovered:set(inside)
		end,
	}
	if props.icon then
		table.insert(p, icons.svg(props.icon, { size = ICON, tint = "$horizon.color.fg_subtle" }))
	end
	local text = props.text
	local type_ = {
		font = "$horizon.font.sans",
		text_size = "$horizon.text.md.size",
		line_height = "$horizon.text.md.line",
	}
	if text == nil then
		table.insert(
			p,
			ui.text {
				props.placeholder,
				truncate = true,
				font = type_.font,
				text_size = type_.text_size,
				line_height = type_.line_height,
				color = "$horizon.color.fg_subtle",
			}
		)
	else
		local value = control.binding(text, "")
		table.insert(
			p,
			ui.input {
				value = value,
				label = props.placeholder,
				placeholder = props.placeholder,
				placeholder_color = "$horizon.color.fg_subtle",
				caret_color = "$horizon.color.accent",
				font = type_.font,
				text_size = type_.text_size,
				line_height = type_.line_height,
				color = "$horizon.color.fg",
				-- (Fully transparent: the well is the field's.)
				bg = "transparent",
				hover = { bg = "transparent" },
				focus = { outline = 0, border = 0 },
				px = 0,
				py = 0,
				h = "100%",
				grow = 1,
				w = 0,
				min_w = 0,
				rounded = 0,
				border = 0,
				-- (The well dims as a whole: never twice.)
				dim = false,
				read_only = is_disabled,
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
			}
		)
	end
	return ui.row(p)
end)
