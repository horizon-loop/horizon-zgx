-- HzCombobox: a type-to-filter choice, an input in the field well with a
-- tray of options below it (web: horizon-ui `Combobox`,
-- components/inputs/Combobox.tsx; no desktop or native counterpart).
--
--   local branch = ui.state("branch", "main")
--   HzCombobox { options = { "main", "develop", "release/2.4" }, selection = branch,
--       placeholder = "Checkout branch…" }
--
-- The well (HzField's: hover darkens it, focus lifts it to the surface with
-- the focus glow) holds the input, showing the chosen option's label, and a
-- 20 round toggle with a 16 chevron (fg_subtle, fg under the pointer; not a
-- Tab stop). Typing filters the options to those whose label holds the text
-- (any case) and opens the tray: a raised tray (`hz-tray`, tray radius, 8
-- in) at most `horizon.combobox.max_h` tall, scrolling, of `size.list_row`
-- rows (10 in, the icon 16 fg_subtle, the label with its first match
-- semibold, the description sm fg_subtle, a 14 check on the chosen one), the
-- active one raised like a keycap; "No matches" (`empty_text`) when none
-- hold it. Focus stays in the input: ArrowDown / ArrowUp open the tray and
-- move (wrapping, over enabled rows), Return chooses the active row, Escape
-- closes and puts the chosen label back, as leaving the field does; a click
-- chooses. Options `{ value, label, icon?, description?, disabled? }`, or
-- plain strings. `selection` is a state of the chosen value (or a value it
-- keeps); `is_presented` a state of the tray (a mock pins it). Reads its
-- validation from an enclosing HzFormField.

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
}
export type Props = {
	options: { Option | string },
	selection: any?,
	is_presented: any?,
	placeholder: string?,
	empty_text: string?,
	size: control.Size?,
	disabled: any?,
	validation: any?,
	label: string?,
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

local function trim(s: string): string
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

-- The options whose label holds `query` (any case); all for an empty one.
local function filter(options: { Option }, query: string): { Option }
	if query == "" then
		return options
	end
	local q = string.lower(query)
	local out = {}
	for _, o in options do
		if string.find(string.lower(o.label), q, 1, true) then
			table.insert(out, o)
		end
	end
	return out
end

local TEXT = {
	font = "$horizon.font.sans",
	text_size = "$horizon.text.md.size",
	line_height = "$horizon.text.md.line",
}

-- A label with the first match of `query` (any case) in semibold fg (web
-- `highlight`).
local function label_text(label: string, query: string): Node
	local props: { [any]: any } = {
		literal = true,
		truncate = true,
		min_w = 0,
		font = TEXT.font,
		text_size = TEXT.text_size,
		line_height = TEXT.line_height,
		color = "$horizon.color.fg",
	}
	local at = if query ~= "" then string.find(string.lower(label), string.lower(query), 1, true) else nil
	if at then
		local stop = at + #query
		table.insert(props, ui.span { string.sub(label, 1, at - 1), literal = true })
		table.insert(props, ui.span {
			string.sub(label, at, stop - 1),
			literal = true,
			weight = "$horizon.weight.semibold",
		})
		table.insert(props, ui.span { string.sub(label, stop), literal = true })
	else
		table.insert(props, ui.span { label, literal = true })
	end
	return control.rich(props)
end

export type ListProps = {
	-- The options shown (already filtered), the query they hold, the chosen
	-- value and the active row (an index state, 0 for none).
	options: { Option },
	query: string?,
	selection: any,
	active: any,
	-- In the popover's panel, which wears the tray (`hzDepth.panel`).
	panel: boolean?,
	empty_text: string?,
	pick: ((value: string) -> ())?,
	min_w: any?,
	id: string?,
}

-- The tray (web list.ts TRAY + OPTION): the open list, alone for mocks.
local List = ui.component(function(props: ListProps): Node
	local query = props.query or ""
	local selection = props.selection
	local active = props.active
	local rows: { [any]: any } = { role = "listbox", label = "Suggestions" }
	for i, o in props.options do
		local function lit(): boolean
			return not o.disabled and active:get() == i
		end
		local cells: { [any]: any } = {
			id = if props.id then `{props.id}-option-{i}` else nil,
			role = "option",
			label = o.label,
			selected = lit,
			disabled = o.disabled or nil,
			relative = true,
			shrink = 0,
			h = "$horizon.size.list_row",
			px = "$horizon.space.10",
			gap = "$horizon.space.8",
			items = "center",
			opacity = if o.disabled then control.DISABLED_OPACITY else nil,
			cursor = if o.disabled then "not_allowed" else "default",
			on_hover = function(inside: boolean)
				if inside and not o.disabled then
					active:set(i)
				end
			end,
			on_click = function()
				if not o.disabled and props.pick then
					props.pick(o.value)
				end
			end,
			-- The active row (web RAISE `bg-hz-key shadow-hz-key`): a keycap
			-- under it (its fill shader can't follow state: docs/Gaps.md).
			ui.show(
				lit,
				ui.div(hzDepth("key", {
					absolute = true,
					left = 0,
					top = 0,
					right = 0,
					bottom = 0,
					rounded = "$horizon.radius.key",
					aria_hidden = true,
					pointer_events = "none",
				}))
			),
		}
		if o.icon then
			-- hz-literal: the web's 16 icon (`[&_svg]:size-4`).
			table.insert(cells, icons.svg(o.icon, { size = 16, tint = "$horizon.color.fg_subtle" }))
		end
		table.insert(cells, label_text(o.label, query))
		if o.description then
			table.insert(cells, control.text {
				o.description,
				literal = true,
				truncate = true,
				font = TEXT.font,
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_subtle",
			})
		end
		table.insert(cells, ui.div { grow = 1 })
		-- hz-literal: the web's 14 check (`size-3.5`).
		table.insert(cells, ui.show(function(): boolean
			return selection:get() == o.value
		end, icons.svg("check", { size = 14, tint = "$horizon.color.fg" })))
		table.insert(rows, ui.row(cells))
	end
	local body: { Node } = { ui.column(rows) }
	if #props.options == 0 then
		table.insert(body, control.text {
			props.empty_text or "No matches",
			literal = true,
			role = "status",
			px = "$horizon.space.10",
			py = "$horizon.space.8",
			font = TEXT.font,
			text_size = TEXT.text_size,
			line_height = TEXT.line_height,
			color = "$horizon.color.fg_subtle",
		})
	end
	-- As tall as its rows (or the empty note), scrolling past the tray's
	-- `max-h-64` less its padding (2: top and bottom, a count). A scroll
	-- takes no width from its content: one that scrolls is the field's
	-- width (docs/Gaps.md).
	local pad = control.points("$horizon.tray_pad")
	local content = if #props.options > 0
		then #props.options * control.points("$horizon.size.list_row")
		else control.points("$horizon.text.md.line") + 2 * pad -- hz-literal: a count
	local most = control.points("$horizon.combobox.max_h") - 2 * pad -- hz-literal: a count
	local tray: { [any]: any } = {
		min_w = props.min_w,
		color = "$horizon.color.fg",
	}
	if content > most then
		local w = control.value(props.min_w)
		table.insert(tray, ui.scroll {
			w = if type(w) == "number" then w - 2 * pad else nil, -- hz-literal: a count
			h = most,
			table.unpack(body),
		})
	else
		for _, node in body do
			table.insert(tray, node)
		end
	end
	local look = if props.panel then tray else hzDepth("tray", tray)
	return ui.column(control.contain(look, { radius = "$horizon.radius.tray", inset = "$horizon.tray_pad" }))
end)

local HzCombobox = ui.component(function(props: Props): Node
	local options = normalise(props.options)
	local size: control.Size = props.size or "md"
	assert(well.HEIGHT[size], `HzCombobox: size is "sm", "md" or "lg", not "{size}"`)
	local selection = control.binding(props.selection, "")
	local open = control.binding(props.is_presented, false)
	local text = ui.use_state("")
	local dirty = ui.use_state(false)
	local active = ui.use_state(0)
	local focused = ui.use_state(false)
	local hovered = ui.use_state(false)
	local toggle_hovered = ui.use_state(false)
	local input = ui.ref()
	local box = ui.ref()
	local ctx = well.context()
	local id = props.id or "hz-combobox"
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
	-- Not typing: the input shows the chosen label.
	ui.effect(function()
		if not dirty:get() then
			local c = current()
			text:set(if c then c.label else "")
		end
	end)
	local function query(): string
		return if dirty:get() then trim(text:get()) else ""
	end
	local shown = ui.computed(function(): { Option }
		return filter(options, query())
	end)
	local function expanded(): boolean
		return open:get() and not is_disabled()
	end
	local function reset()
		dirty:set(false)
		active:set(0)
	end
	local function pick(value: string)
		for _, o in options do
			if o.value == value and not o.disabled then
				selection:set(value)
				reset()
				open:set(false)
				return
			end
		end
	end
	-- The next enabled row from `at` in `dir`, wrapping (web useListNav).
	local function move(dir: number): boolean
		local list = shown:peek()
		local n = #list
		local any = false
		for _, o in list do
			any = any or not o.disabled
		end
		if not any then
			return false
		end
		local i = active:peek()
		repeat
			if i <= 0 then
				i = if dir > 0 then 1 else n
			else
				i = (i - 1 + dir) % n + 1
			end
		until not list[i].disabled
		active:set(i)
		return true
	end

	local field = well.bare({
		ref = input,
		id = props.id,
		-- Controlled: what is typed goes through `on_change`.
		value = function(): string
			return text:get()
		end,
		role = "combobox",
		label = props.label or (ctx and ctx.label) or props.placeholder or "Choose",
		placeholder = props.placeholder,
		-- Fills the well beside the toggle: the popover holding it takes no
		-- `grow`, so its width follows the well's (less 12 a side, the 8 gap
		-- and the toggle).
		w = function(): number
			local inner = (box.width or 0)
				- 2 * control.points("$horizon.space.12") -- hz-literal: a count
				- control.points("$horizon.space.8")
				- control.points("$horizon.combobox.toggle")
			return math.max(0, inner)
		end,
		h = "$horizon.text.md.line",
		read_only = is_disabled,
		disabled = is_disabled,
		expanded = expanded,
		active_descendant = function(): string?
			local i = active:get()
			return if i > 0 and expanded() then `{id}-option-{i}` else nil
		end,
		on_change = function(typed: string)
			text:set(typed)
			dirty:set(true)
			active:set(0)
			open:set(true)
		end,
		on_focus = function()
			focused:set(true)
		end,
		on_blur = function()
			focused:set(false)
			reset()
			open:set(false)
		end,
		on_key = function(e: KeyEvent): boolean
			if is_disabled() then
				return false
			end
			if e.key == "ArrowDown" or e.key == "ArrowUp" then
				if #shown:peek() == 0 then
					return false
				end
				open:set(true)
				move(if e.key == "ArrowDown" then 1 else -1)
				return true
			elseif e.key == "Escape" and open:peek() then
				open:set(false)
				reset()
				return true
			elseif e.key == "Enter" and open:peek() then
				local o = shown:peek()[active:peek()]
				if o then
					pick(o.value)
					return true
				end
			end
			return false
		end,
	}, false)

	-- The toggle (web `size-5 rounded-full text-hz-fg-subtle hover:text-hz-fg`,
	-- not a Tab stop): opens or closes the tray, focus staying in the input.
	local toggle = ui.row {
		role = "button",
		label = "Show options",
		w = "$horizon.combobox.toggle",
		h = "$horizon.combobox.toggle",
		shrink = 0,
		items = "center",
		justify = "center",
		rounded = "$radius.full",
		cursor = "default",
		on_hover = function(inside: boolean)
			toggle_hovered:set(inside)
		end,
		on_click = function()
			if is_disabled() then
				return
			end
			local el = input:peek()
			if el then
				el:focus()
			end
			open:set(not open:peek())
		end,
		color = function(): string
			return if toggle_hovered:get() then "$horizon.color.fg" else "$horizon.color.fg_subtle"
		end,
		icons.svg("chevronDown", { size = icons.SIZE }),
	}

	local anchor = ui.input(field)
	local tray = ui.popover(hzDepth.panel("tray", {
		-- (Never set while disabled: every opener checks.)
		open = open,
		on_close = function()
			open:set(false)
		end,
		at_caret = true,
		anchor = anchor,
		label = props.label or "Suggestions",
		p = 0,
		w = "max-content",
		build = function(): Node
			-- (One keyed entry: a new query builds the rows anew.)
			return ui.each(ui.computed(function(): { { query: string } }
				return { { query = query() } }
			end), function(item: { query: string }): Node
				return List {
					id = id,
					options = shown:peek(),
					query = item.query,
					selection = selection,
					active = active,
					empty_text = props.empty_text,
					pick = pick,
					min_w = box.width,
					panel = true,
				}
			end, {
				key = function(item: { query: string }): string
					return item.query
				end,
			})
		end,
	}))

	return ui.row(well.apply({
		ref = box,
		h = well.HEIGHT[size],
		px = "$horizon.space.12",
		gap = "$horizon.space.8",
		items = "center",
		w_full = true,
		min_w = 0,
		tray,
		toggle,
	}, {
		focused = focused,
		hovered = hovered,
		disabled = is_disabled,
		validation = well.validation(props.validation, ctx),
	}))
end)

-- `HzCombobox.List { options, query?, selection, active, empty_text?, pick?,
-- min_w? }`: the open tray alone (mocks, stories); `HzCombobox.filter`.
return setmetatable({ List = List, filter = filter, normalise = normalise }, {
	__call = function(_, props: Props): Node
		return HzCombobox(props)
	end,
})
