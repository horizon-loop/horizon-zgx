-- HzSelect: a single choice from a list (web: horizon-ui `Select`,
-- components/inputs/Select.tsx; desktop HzSelect, Inputs/HzSelect.swift).
--
--   local sdk = ui.state("sdk", "runtime-21")
--   HzSelect { options = { { value = "runtime-21", label = "Runtime 21 · LTS" }, … }, selection = sdk,
--       placeholder = "Select SDK" }
--
-- The trigger is a field well (HzField's: hover darkens it, focus lifts it
-- to the surface with the focus glow) showing the chosen label, or the
-- placeholder in fg_subtle, and a 16 chevron. The list opens 6 below in a
-- raised tray (`hz-tray`, tray radius, 8 in) at least as wide as the
-- trigger: `size.list_row` rows (10 in, the icon 16 fg_subtle, the label,
-- the description sm fg_subtle, a 14 check on the chosen one) whose
-- highlight is a raised keycap; ungrouped options first, then each group
-- under its caps label. Options `{ value, label, icon?, description?,
-- disabled?, group? }`, or plain strings (value and label).
--
-- Keyboard (Radix): on the trigger Space, Return or the arrows open the list
-- (the chosen option highlighted) and letters pick by typeahead; in the list
-- the arrows (no wrap), Home and End move over enabled rows, Return or Space
-- choose, letters jump by typeahead, Tab stays, Escape closes; focus goes
-- back to the trigger. Reads its validation and `required` from an enclosing
-- HzFormField. `required` draws nothing (as the web's): assistive technology
-- hears "Required" after the name (the web's `aria-required`).
-- `is_presented` (a state) controls the list from outside (a mock pins it).

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")
local well = require("@self/well")

export type Option = {
	value: string,
	label: string,
	icon: icons.Name?,
	description: string?,
	disabled: boolean?,
	group: string?,
}
export type Props = {
	options: { Option | string },
	selection: any,
	placeholder: string?,
	size: control.Size?,
	is_presented: any?,
	label: string?,
	disabled: any?,
	validation: any?,
	-- Marks the choice as required to assistive technology (default the form field's).
	required: boolean?,
	id: string?,
}

local function normalise(options: { Option | string }): { Option }
	local out = {}
	for _, o in options do
		if type(o) == "string" then
			table.insert(out, { value = o, label = o })
		else
			table.insert(out, o :: Option)
		end
	end
	return out
end

-- Ungrouped first, then each group in first-seen order.
local function groups(options: { Option }): { { name: string?, options: { Option } } }
	local out, at = {}, {}
	local loose = { name = nil, options = {} }
	for _, o in options do
		if o.group == nil then
			table.insert(loose.options, o)
		else
			local g = at[o.group]
			if not g then
				g = { name = o.group, options = {} }
				at[o.group] = g
				table.insert(out, g)
			end
			table.insert(g.options, o)
		end
	end
	if #loose.options > 0 then
		table.insert(out, 1, loose)
	end
	return out
end

-- Radix typeahead over labels: characters within a second form a prefix;
-- one key repeated cycles from the option after `after`; disabled skipped.
local function typeahead(buffer: { text: string, at: number }, ch: string, ordered: { Option }, after: string?): string?
	local now = ui.now()
	-- hz-literal: Radix's typeahead window, a second (a literal there too).
	if now - buffer.at > 1000 then
		buffer.text = ""
	end
	buffer.at = now
	buffer.text ..= string.lower(ch)
	local first = string.sub(buffer.text, 1, 1)
	local repeated = #buffer.text > 1 and string.gsub(buffer.text, "%" .. first, "") == ""
	local search = if repeated then first else buffer.text
	local enabled = {}
	for _, o in ordered do
		if not o.disabled then
			table.insert(enabled, o)
		end
	end
	local start = 1
	for i, o in enabled do
		if o.value == after then
			start = if repeated or #buffer.text == 1 then i + 1 else i
		end
	end
	for k = 0, #enabled - 1 do
		local o = enabled[(start - 1 + k) % #enabled + 1]
		if string.sub(string.lower(o.label), 1, #search) == search then
			return o.value
		end
	end
	return nil
end

local function alnum(e: KeyEvent): boolean
	return #e.key == 1 and string.match(e.key, "%w") ~= nil and not (e.cmd or e.ctrl or e.alt or e.meta)
end

-- The open list (native HzSelectList).
local List = ui.component(function(props: {
	options: { Option },
	selection: any,
	highlighted: any,
	pick: (value: string) -> (),
	-- In the popover's panel, which wears the tray (`hzDepth.panel`).
	panel: boolean?,
}): Node
	local ordered = {}
	local parts = groups(props.options)
	for _, g in parts do
		for _, o in g.options do
			table.insert(ordered, o)
		end
	end
	local highlighted = props.highlighted
	local selection = props.selection
	local buffer = { text = "", at = 0 }
	local panel = ui.ref()
	-- Focus moves into the list as it opens (not in a static specimen).
	if not ui.use_context("horizon.static", false) then
		ui.effect(function()
			local el = panel:get()
			if el then
				el:focus({ scroll = false })
			end
		end)
	end
	local function enabled(): { string }
		local out = {}
		for _, o in ordered do
			if not o.disabled then
				table.insert(out, o.value)
			end
		end
		return out
	end
	local tray: { [any]: any } = {
		ref = panel,
		role = "listbox",
		focusable = true,
		min_w = "100%",
		color = "$horizon.color.fg",
		font = "$horizon.font.sans",
		on_key = function(e: KeyEvent): boolean
			local list = enabled()
			if #list == 0 then
				return e.key ~= "Escape"
			end
			local current = highlighted:peek()
			local at = 0
			for i, v in list do
				if v == current then
					at = i
				end
			end
			local sel = selection:peek()
			local has_sel = table.find(list, sel) ~= nil
			if e.key == "ArrowDown" then
				highlighted:set(if at > 0 then list[math.min(at + 1, #list)] elseif has_sel then sel else list[1])
			elseif e.key == "ArrowUp" then
				highlighted:set(if at > 0 then list[math.max(at - 1, 1)] elseif has_sel then sel else list[#list])
			elseif e.key == "Home" then
				highlighted:set(list[1])
			elseif e.key == "End" then
				highlighted:set(list[#list])
			elseif e.key == "Enter" or e.key == " " then
				if current ~= "" then
					props.pick(current)
				end
			elseif e.key == "Tab" then
				-- Tab stays in the list, as Radix's.
				return true
			elseif alnum(e) then
				local match = typeahead(buffer, e.key, ordered, if current ~= "" then current else sel)
				if match then
					highlighted:set(match)
				end
			else
				return false
			end
			return true
		end,
	}
	for _, g in parts do
		if g.name then
			table.insert(
				tray,
				control.text {
					string.upper(g.name),
					literal = true,
					label = g.name,
					role = "heading",
					px = "$horizon.space.10",
					pt = "$horizon.space.8",
					pb = "$horizon.space.4",
					font = "$horizon.font.mono",
					text_size = "$horizon.text.xs.size",
					line_height = "$horizon.text.xs.line",
					letter_spacing = "$horizon.text.xs.caps",
					weight = "$horizon.weight.caps",
					color = "$horizon.color.fg_subtle",
				}
			)
		end
		for _, o in g.options do
			local value = o.value
			local function lit(): boolean
				return not o.disabled and highlighted:get() == value
			end
			local function chosen(): boolean
				return selection:get() == value
			end
			local cells: { [any]: any } = {
				id = `select-option-{value}`,
				role = "option",
				label = o.label,
				selected = chosen,
				disabled = o.disabled or nil,
				relative = true,
				h = "$horizon.size.list_row",
				px = "$horizon.space.10",
				gap = "$horizon.space.8",
				items = "center",
				opacity = if o.disabled then control.DISABLED_OPACITY else nil,
				cursor = if o.disabled then "not_allowed" else "default",
				on_hover = function(inside: boolean)
					if o.disabled then
						return
					end
					if inside then
						highlighted:set(value)
					elseif highlighted:peek() == value then
						highlighted:set("")
					end
				end,
				on_click = function()
					if not o.disabled then
						props.pick(value)
					end
				end,
				ui.show(
					lit,
					ui.div(hzDepth("key", {
						absolute = true,
						left = 0,
						top = 0,
						right = 0,
						bottom = 0,
						aria_hidden = true,
						pointer_events = "none",
					}))
				),
			}
			if o.icon then
				-- hz-literal: the web's 16 icon (`[&_svg]:size-4`).
				table.insert(cells, icons.svg(o.icon, { size = 16, tint = "$horizon.color.fg_subtle" }))
			end
			table.insert(cells, control.text {
				o.label,
				literal = true,
				truncate = true,
				min_w = 0,
				text_size = "$horizon.text.md.size",
				line_height = "$horizon.text.md.line",
			})
			if o.description then
				table.insert(cells, control.text {
					o.description,
					literal = true,
					truncate = true,
					text_size = "$horizon.text.sm.size",
					line_height = "$horizon.text.sm.line",
					color = "$horizon.color.fg_subtle",
				})
			end
			table.insert(cells, ui.div { grow = 1 })
			-- hz-literal: the web's 14 check (`size-3.5`).
			table.insert(cells, ui.show(chosen, icons.svg("check", { size = 14, tint = "$horizon.color.fg" })))
			table.insert(tray, ui.row(cells))
		end
	end
	local look = if props.panel then tray else hzDepth("tray", tray)
	return ui.column(control.contain(look, { radius = "$horizon.radius.tray", inset = "$horizon.tray_pad" }))
end)

local HzSelect = ui.component(function(props: Props): Node
	local options = normalise(props.options)
	local size: control.Size = props.size or "md"
	assert(well.HEIGHT[size], `HzSelect: size is "sm", "md" or "lg", not "{size}"`)
	local selection = control.binding(props.selection, "")
	local open = control.binding(props.is_presented, false)
	local highlighted = ui.use_state("")
	local focused = ui.use_state(false)
	local hovered = ui.use_state(false)
	local buffer = { text = "", at = 0 }
	local ctx = well.context()
	local function is_disabled(): boolean
		return control.value(props.disabled) == true
	end
	local function current(): Option?
		local v = selection:get()
		for _, o in options do
			if o.value == v then
				return o
			end
		end
		return nil
	end
	local function first_enabled(): string
		for _, o in options do
			if not o.disabled then
				return o.value
			end
		end
		return ""
	end
	local function show_list()
		local c = current()
		highlighted:set(if c and not c.disabled then c.value else first_enabled())
		open:set(true)
	end
	local trigger = well.apply({
		id = props.id,
		role = "combobox",
		label = props.label or (ctx and ctx.label) or props.placeholder or "Select",
		description = well.required(props.required, ctx),
		value = function(): string
			local c = current()
			return if c then c.label else ""
		end,
		focusable = function(): boolean
			return not is_disabled()
		end,
		h = well.HEIGHT[size],
		px = "$horizon.space.12",
		gap = "$horizon.space.8",
		items = "center",
		w_full = true,
		min_w = 0,
		on_focus = function()
			focused:set(true)
		end,
		on_blur = function()
			focused:set(false)
		end,
		on_click = function()
			if is_disabled() then
				return
			end
			if open:peek() then
				open:set(false)
			else
				show_list()
			end
		end,
		on_key = function(e: KeyEvent): boolean
			if is_disabled() or open:peek() then
				return false
			end
			if e.key == " " or e.key == "Enter" or e.key == "ArrowDown" or e.key == "ArrowUp" then
				show_list()
				return true
			elseif alnum(e) then
				local match = typeahead(buffer, e.key, options, selection:peek())
				if match then
					selection:set(match)
				end
				return true
			end
			return false
		end,
		control.text {
			function(): string
				local c = current()
				return if c then c.label else (props.placeholder or "")
			end,
			literal = true,
			truncate = true,
			grow = 1,
			min_w = 0,
			font = well.TEXT.font,
			text_size = well.TEXT.text_size,
			line_height = well.TEXT.line_height,
			color = function(): string
				return if current() then "$horizon.color.fg" else "$horizon.color.fg_subtle"
			end,
		},
		icons.svg("chevronDown", { size = icons.SIZE, tint = "$horizon.color.fg_subtle" }),
	}, {
		focused = focused,
		hovered = hovered,
		disabled = is_disabled,
		validation = well.validation(props.validation, ctx),
	})
	trigger.cursor = function(): string
		return if is_disabled() then "not_allowed" else "default"
	end
	return ui.popover(hzDepth.panel("tray", {
		open = open,
		anchor = ui.row(trigger),
		label = props.label or props.placeholder or "Options",
		autofocus = false,
		match_anchor_width = true,
		placement = { side = "bottom", align = "start", offset = control.points("$horizon.space.6") },
		p = 0,
		w = "max-content",
		build = function(): Node
			return List {
				options = options,
				selection = selection,
				highlighted = highlighted,
				panel = true,
				pick = function(value: string)
					selection:set(value)
					open:set(false)
				end,
			}
		end,
	}))
end)

-- `HzSelect.List { options, selection, highlighted, pick }`: the open list
-- alone (mocks, stories): `selection` and `highlighted` states of values.
return setmetatable({ List = List, normalise = normalise }, {
	__call = function(_, props: Props): Node
		return HzSelect(props)
	end,
})
