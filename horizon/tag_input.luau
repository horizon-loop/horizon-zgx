-- HzTagInput: free-form tags, removable chips and an inline input in the
-- field well (web: horizon-ui `TagInput`, components/inputs/TagInput.tsx;
-- A2UI `TagInput`; no HorizonDesktop file).
--
--   local labels = ui.state("labels", { "frontend", "urgent" })
--   HzTagInput { value = labels, suggestions = { "backend", "infra", "docs" } }
--
-- `value` is a list state of strings the input writes (a keyed `ui.each`,
-- written with `push` and `remove`), or a plain list it keeps itself.
-- Return or a comma adds what is typed (trimmed; not a tag already there,
-- in any case; not past `max`), Backspace in an empty input removes the
-- last tag, each chip's × removes it. While the input has focus, the
-- `suggestions` not taken that hold the typed text open in a tray at the
-- caret: ArrowUp / ArrowDown move through them, Return adds the one
-- highlighted, Escape closes the tray. `required` (default the enclosing
-- HzFormField's) draws nothing, as the web's: assistive technology hears
-- "Required" after the input's name (the web's `aria-required`).

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")
local well = require("@self/well")

export type Props = {
	value: any?,
	suggestions: { string }?,
	placeholder: string?,
	max: number?,
	disabled: any?,
	validation: any?,
	-- Marks the tags as required to assistive technology.
	required: boolean?,
	label: string?,
}

-- hz-literal: a chip's 22 height and its remove button's 14 (web Tag
-- `h-5.5`, `size-3.5`), the × glyph's 12, the input's least width (web
-- `min-w-16`) and its height (web `py-0.5` round a 20 line): literals
-- there too.
local CHIP_H = 22
local REMOVE = 14
local GLYPH = 12
local INPUT_MIN = 64
local INPUT_H = 24

local function lower(s: string): string
	return string.lower(s)
end

local function trim(s: string): string
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

return ui.component(function(props: Props): Node
	local tags = control.binding(props.value, {})
	local suggestions = props.suggestions or {}
	local text = ui.use_state("")
	local focused = ui.use_state(false)
	local hovered = ui.use_state(false)
	local dismissed = ui.use_state(false)
	-- The highlighted suggestion (0: none).
	local active = ui.use_state(0)
	local disabled = props.disabled
	local function is_disabled(): boolean
		return control.value(disabled) == true
	end
	local ctx = well.context()

	local function taken(t: string, list: { string }): boolean
		for _, x in list do
			if lower(x) == lower(t) then
				return true
			end
		end
		return false
	end
	local function full(list: { string }): boolean
		return props.max ~= nil and #list >= props.max
	end
	-- The suggestions on offer: not taken, holding the typed text.
	local offered = ui.computed(function(): { string }
		local list = tags:get()
		if full(list) or is_disabled() then
			return {}
		end
		local q = lower(trim(text:get()))
		local out = {}
		for _, s in suggestions do
			if not taken(s, list) and string.find(lower(s), q, 1, true) then
				table.insert(out, s)
			end
		end
		return out
	end)
	local function open(): boolean
		return focused:get() and not dismissed:get() and #offered:get() > 0
	end

	local function add(raw: string)
		local t = trim(raw)
		text:set("")
		active:set(0)
		local list = tags:peek()
		if t == "" or full(list) or taken(t, list) then
			return
		end
		tags:push(t)
	end
	local function remove(t: string)
		for i, x in tags:peek() do
			if x == t then
				tags:remove(i)
				return
			end
		end
	end

	-- A chip (web `Tag` with `onRemove`): hover_2 pill, sm muted text, 10
	-- in from the left and 8 from the right (the web's `-mr-0.5` on its ×).
	local function chip(t: string): Node
		local row: { [any]: any } = {
			h = CHIP_H,
			shrink = 0,
			items = "center",
			gap = "$horizon.space.4",
			pl = "$horizon.space.10",
			pr = "$horizon.space.8",
			rounded = "$radius.full",
			bg = "$horizon.color.hover_2",
			control.text {
				t,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_muted",
			},
		}
		table.insert(row, ui.show(function(): boolean
			return not is_disabled()
		end, ui.row {
			role = "button",
			label = `Remove {t}`,
			focusable = true,
			focus = control.ring,
			w = REMOVE,
			h = REMOVE,
			items = "center",
			justify = "center",
			rounded = "$radius.full",
			color = "$horizon.color.fg_subtle",
			hover = { color = "$horizon.color.fg" },
			cursor = "default",
			on_click = function()
				remove(t)
			end,
			icons.svg("x", { size = GLYPH }),
		}, nil))
		-- (Without its ×, the web's chip is 10 in on both sides.)
		row.pr = function(): string
			return if is_disabled() then "$horizon.space.10" else "$horizon.space.8"
		end
		return ui.row(row)
	end

	-- The tray of suggestions (web list.ts TRAY + OPTION: a raised tray, 36
	-- rows, the highlighted one raised like a keycap).
	local function option(s: string, i: number): Node
		local function on(): boolean
			return active:get() == i
		end
		return ui.row {
			id = `hz-tag-suggestion-{i}`,
			role = "option",
			label = s,
			selected = on,
			h = "$horizon.size.list_row",
			px = "$horizon.space.10",
			gap = "$horizon.space.8",
			items = "center",
			rounded = "$horizon.radius.key",
			relative = true,
			cursor = "default",
			on_hover = function(inside: boolean)
				if inside then
					active:set(i)
				end
			end,
			on_click = function()
				add(s)
			end,
			-- The highlight (web RAISE `bg-hz-key shadow-hz-key`): a keycap
			-- under the text, shown on the highlighted row (its fill shader
			-- can't follow state: docs/Gaps.md).
			ui.show(on, ui.div(hzDepth("key", {
				absolute = true,
				left = 0,
				top = 0,
				right = 0,
				bottom = 0,
				pointer_events = "none",
			}))),
			control.text {
				s,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.md.size",
				line_height = "$horizon.text.md.line",
				color = "$horizon.color.fg",
			},
		}
	end

	local input = ui.input(well.bare({
		value = text,
		label = props.label or (ctx and ctx.label) or "Tags",
		description = well.required(props.required, ctx),
		placeholder = function(): string
			return if #tags:get() > 0 then "" else (props.placeholder or "Add tag…")
		end,
		grow = 1,
		w = 0,
		min_w = INPUT_MIN,
		h = INPUT_H,
		read_only = is_disabled,
		disabled = is_disabled,
		active_descendant = function(): string?
			local i = active:get()
			return if i > 0 and open() then `hz-tag-suggestion-{i}` else nil
		end,
		on_change = function()
			active:set(0)
			dismissed:set(false)
		end,
		on_focus = function()
			focused:set(true)
			dismissed:set(false)
		end,
		on_blur = function()
			focused:set(false)
			active:set(0)
		end,
		on_key = function(e: KeyEvent): boolean
			if is_disabled() then
				return false
			end
			local list = offered:peek()
			local shown = focused:peek() and not dismissed:peek() and #list > 0
			if shown and (e.key == "ArrowDown" or e.key == "ArrowUp") then
				local n = #list
				local i = active:peek()
				if e.key == "ArrowDown" then
					i = if i >= n then 1 else i + 1
				else
					i = if i <= 1 then n else i - 1
				end
				active:set(i)
				return true
			elseif shown and e.key == "Escape" then
				dismissed:set(true)
				active:set(0)
				return true
			elseif e.key == "Enter" or e.key == "," then
				local i = active:peek()
				add(if shown and e.key == "Enter" and i > 0 then list[i] else text:peek())
				return true
			elseif e.key == "Backspace" and text:peek() == "" then
				local all = tags:peek()
				if #all > 0 then
					tags:remove(#all)
				end
				return true
			end
			return false
		end,
	}, false))

	local tray = ui.popover {
		open = open,
		on_close = function()
			dismissed:set(true)
		end,
		at_caret = true,
		label = "Suggested tags",
		anchor = input,
		role = "listbox",
		p = "$horizon.space.8",
		rounded = "$horizon.radius.tray",
		bg = "$horizon.gradient.tray.bottom",
		shadow = "$horizon.shadow.tray",
		inset_shadow = "$horizon.inset.tray",
		ui.column {
			ui.each(offered, function(s: string, i: number): Node
				return option(s, i)
			end, { key = function(s: string): string
				return s
			end }),
		},
	}

	return ui.row(well.apply({
		flex_wrap = true,
		items = "center",
		gap = "$horizon.space.6",
		min_h = "$horizon.size.field",
		px = "$horizon.space.12",
		py = "$horizon.space.6",
		w_full = true,
		min_w = 0,
		ui.each(tags, function(t: string): Node
			return chip(t)
		end, {
			key = function(t: string): string
				return lower(t)
			end,
		}),
		tray,
	}, {
		focused = focused,
		hovered = hovered,
		disabled = is_disabled,
		validation = well.validation(props.validation, ctx),
	}))
end)
