-- HzTextArea: multi-line text in the sunken field well, growing with its
-- content from `min_rows` to `max_rows` lines and scrolling beyond (web:
-- horizon-ui `TextArea`, components/inputs/TextArea.tsx; desktop
-- HzTextArea, Components/Inputs/HzTextArea.swift).
--
--   local notes = ui.state("notes", "")
--   HzTextArea { placeholder = "Describe the change…", text = notes }
--
-- Text md (14/20), placeholder subtle, 8 above and below, 12 at the sides;
-- under the pointer the well darkens, focused it lifts to the surface with
-- the focus glow, a validation colour adds a 2-point ring (inside an
-- HzFormField, the form field's when not given). `bare` drops the well for
-- hosts that draw their own surface (a prompt composer). `on_key` sees keys
-- first and returns true to keep the text from taking them.

local control = require("@self/control")
local well = require("@self/well")

export type Props = {
	placeholder: string?,
	text: any?,
	min_rows: number?,
	max_rows: number?,
	bare: boolean?,
	mono: boolean?,
	validation: any?,
	disabled: any?,
	label: string?,
	on_key: ((e: KeyEvent) -> boolean?)?,
}

-- hz-literal: the web's default rows (TextArea `minRows = 3`, `maxRows =
-- 12`): literals there too.
local MIN_ROWS = 3
local MAX_ROWS = 12

return ui.component(function(props: Props): Node
	local text = control.binding(props.text, "")
	local min_rows = math.max(1, props.min_rows or MIN_ROWS)
	local max_rows = math.max(min_rows, props.max_rows or MAX_ROWS)
	local disabled = props.disabled
	local function is_disabled(): boolean
		return control.value(disabled) == true
	end
	local ctx = well.context()
	local focused = ui.use_state(false)
	local hovered = ui.use_state(false)

	-- The text's height: its wrapped lines at the editor's width, from
	-- `min_rows` to `max_rows` lines of 20 (web `leading-5`).
	local line = control.points(well.TEXT.line_height)
	local field = ui.ref()
	local width = ui.use_state(0)
	local height = ui.use_state(min_rows * line)
	ui.effect(function()
		text:get()
		local w = width:get()
		local el: any = field:get()
		local m = if el and w > 0 then el:text_metrics(w) else nil
		local tall = if m then m.wrapped_height else line
		local h = math.clamp(tall, min_rows * line, max_rows * line)
		if height:peek() ~= h then
			height:set(h)
		end
	end)

	local area = ui.textarea(well.bare({
		ref = field,
		value = text,
		label = props.label or (ctx and ctx.label) or props.placeholder or "",
		placeholder = props.placeholder,
		wrap = true,
		w_full = true,
		min_w = 0,
		h = height,
		read_only = is_disabled,
		disabled = is_disabled,
		on_resize = function(size)
			if width:peek() ~= size.w then
				width:set(size.w)
			end
		end,
		on_focus = function()
			focused:set(true)
		end,
		on_blur = function()
			focused:set(false)
		end,
		on_key = props.on_key,
	}, props.mono))

	if props.bare then
		return ui.column { w_full = true, min_w = 0, area }
	end
	return ui.column(well.apply({
		w_full = true,
		min_w = 0,
		px = "$horizon.space.12",
		py = "$horizon.space.8",
		area,
	}, {
		focused = focused,
		hovered = hovered,
		disabled = is_disabled,
		validation = well.validation(props.validation, ctx),
	}))
end)
