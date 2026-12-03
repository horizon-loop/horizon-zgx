-- HzInlineEdit: text that turns into an input on click or Return (web:
-- horizon-ui `InlineEdit`, components/inputs/InlineEdit.tsx; no desktop or
-- native counterpart).
--
--   local name = ui.state("branch", "feature/rate-table")
--   HzInlineEdit { text = name }
--
-- At rest a `size.control_sm` button, radius chip, 6 in, `text.md`: the text
-- in fg (the `placeholder`, "Untitled", in fg_subtle while empty), one line
-- truncated, the `hover` tint under the pointer, the focus ring. A click or
-- Return opens an input in the field well (focused: lifted to the surface
-- with the focus glow) as wide as its text in `ch` (at least 6, plus 2, as
-- the web's): Return or leaving it commits, Escape cancels; Return and
-- Escape put focus back on the text. `text` is a state it writes (or a value
-- it keeps). `disabled` dims it and never edits; `validation` (or an
-- enclosing HzFormField's) rings the input while editing.

local control = require("@self/control")
local well = require("@self/well")

export type Props = {
	text: any?,
	placeholder: string?,
	disabled: any?,
	validation: any?,
	label: string?,
	id: string?,
}

-- hz-literal: the input's width in `ch` (web `Math.max(draft.length, 6) + 2`), counts.
local MIN_CHARS = 6
local EXTRA_CHARS = 2

local TEXT = {
	font = well.TEXT.font,
	text_size = well.TEXT.text_size,
	line_height = well.TEXT.line_height,
}

return ui.component(function(props: Props): Node
	local value = control.binding(props.text, "")
	local placeholder = props.placeholder or "Untitled"
	local editing = ui.use_state(false)
	local draft = ui.use_state("")
	local focused = ui.use_state(false)
	local hovered = ui.use_state(false)
	local hovered_well = ui.use_state(false)
	local done = { value = false }
	local button = ui.ref()
	local input = ui.ref()
	local ctx = well.context()
	local function is_disabled(): boolean
		return control.value(props.disabled) == true
	end
	local label = props.label or (ctx and ctx.label) or placeholder

	local function start()
		if is_disabled() then
			return
		end
		done.value = false
		draft:set(value:peek())
		editing:set(true)
		ui.after(0, function()
			local el = input:peek()
			if el then
				el:focus()
			end
		end)
	end
	local function finish(commit: boolean, refocus: boolean)
		if done.value then
			return
		end
		done.value = true
		editing:set(false)
		local d = draft:peek()
		if commit and d ~= value:peek() then
			value:set(d)
		end
		if refocus then
			ui.after(0, function()
				local el = button:peek()
				if el then
					el:focus()
				end
			end)
		end
	end

	-- At rest: the text as a button (web `inline-flex h-hz-control-sm
	-- rounded-hz-chip px-1.5 hover:bg-hz-hover`).
	local rest = ui.row {
		ref = button,
		id = props.id,
		role = "button",
		label = function(): string
			local v = value:get()
			return if v ~= "" then v else label
		end,
		focusable = function(): boolean
			return not is_disabled()
		end,
		disabled = is_disabled,
		focus = control.ring,
		h = "$horizon.size.control_sm",
		px = "$horizon.space.6",
		max_w = "100%",
		min_w = 0,
		items = "center",
		rounded = "$horizon.radius.chip",
		cursor = function(): string
			return if is_disabled() then "not_allowed" else "text"
		end,
		opacity = function(): number
			return if is_disabled() then control.DISABLED_OPACITY else 1
		end,
		bg = function(): string
			return if hovered:get() and not is_disabled() then "$horizon.color.hover" else "$horizon.depth.clear"
		end,
		on_hover = function(inside: boolean)
			hovered:set(inside)
		end,
		on_click = start,
		control.text {
			function(): string
				local v = value:get()
				return if v ~= "" then v else placeholder
			end,
			literal = true,
			truncate = true,
			min_w = 0,
			font = TEXT.font,
			text_size = TEXT.text_size,
			line_height = TEXT.line_height,
			color = function(): string
				return if value:get() ~= "" then "$horizon.color.fg" else "$horizon.color.fg_subtle"
			end,
		},
	}

	-- Editing: an input in the well, sized by `ch` (zeros in its own font);
	-- built as editing starts.
	local function editor(): Node
		local field = well.bare({
			ref = input,
			value = draft,
			label = label,
			placeholder = placeholder,
			absolute = true,
			left = 0,
			top = 0,
			right = 0,
			bottom = 0,
			w = "100%",
			h = "100%",
			on_focus = function()
				focused:set(true)
			end,
			on_blur = function()
				focused:set(false)
				finish(true, false)
			end,
			on_key = function(e: KeyEvent): boolean
				if e.key == "Enter" then
					finish(true, true)
					return true
				elseif e.key == "Escape" then
					finish(false, true)
					return true
				end
				return false
			end,
		}, false)
		-- (Web `px-1.5`, inside the `ch` width.)
		field.px = "$horizon.space.6"
		return ui.row(well.apply({
			relative = true,
			h = "$horizon.size.control_sm",
			rounded = "$horizon.radius.chip",
			items = "center",
			shrink = 0,
			-- The width: `max(length, 6) + 2` zeros of the field's font, unseen.
			control.text {
				function(): string
					local n = utf8.len(draft:get()) or #draft:get()
					return string.rep("0", math.max(n, MIN_CHARS) + EXTRA_CHARS)
				end,
				literal = true,
				aria_hidden = true,
				opacity = 0,
				font = TEXT.font,
				text_size = TEXT.text_size,
				line_height = TEXT.line_height,
			},
			ui.input(field),
		}, {
			focused = focused,
			hovered = hovered_well,
			disabled = is_disabled,
			validation = well.validation(props.validation, ctx),
		}))
	end

	return ui.show(function(): boolean
		return editing:get() and not is_disabled()
	end, editor, rest)
end)
