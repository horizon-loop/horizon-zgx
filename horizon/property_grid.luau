-- HzPropertyGrid: the properties of one object as key/value rows, optionally
-- grouped, the groups optionally collapsible, values optionally editable in
-- place (web: horizon-ui `PropertyGrid`, components/data/PropertyGrid.tsx;
-- A2UI `PropertyGrid`).
--
--   HzPropertyGrid { rows = {
--       { key = "Name", value = "billing-service", group = "General", editable = true },
--       { key = "Heap", value = "2.4 GB", mono = true, group = "Runtime" },
--   }, collapsible_groups = true, on_value_change = function(key, value) … end }
--
-- Rows a row tall (`size.row`), 8 in, gap 12, text.base, a hairline below:
-- the key 40% wide in fg_muted, the value in fg (mono with tabular figures
-- for `mono`), each one line ending in "…". Rows with a `group` gather
-- under its header, in the order groups first appear: a caps header row
-- (mono xs fg_subtle, a hairline below), or with `collapsible_groups` a
-- disclosure that shows and hides its rows. `open_groups` (a state of group
-- names, or a value: the grid keeps its own) says which are open; nil, the
-- default, is every group. An `editable` value is text that turns into a
-- field on a click (or Enter): Enter or leaving it commits, calling
-- `on_value_change(key, value)`, Escape cancels.
--
-- `rows` may be a list state, written in place: groups and rows are keyed
-- `ui.each`es (groups by name, rows by key), so a change rebuilds only the
-- rows it touches.

local control = require("@self/control")
local disclosure = require("@self/disclosure")
local hzDepth = require("@self/depth")

export type Row = {
	key: string,
	value: string,
	mono: boolean?,
	editable: boolean?,
	group: string?,
}

export type Props = {
	rows: any,
	on_value_change: ((key: string, value: string) -> ())?,
	collapsible_groups: boolean?,
	open_groups: any?,
	default_open_groups: { string }?,
}

-- The key used for rows without a group (they come first, as the web's).
local UNGROUPED = ""

-- hz-literal: the key column's share of the row (web `w-2/5`), a fraction there too.
local KEY_WIDTH = "40%"

local function text_props(mono: boolean?): { [any]: any }
	return {
		font = if mono then "$horizon.font.mono" else "$horizon.font.sans",
		text_size = "$horizon.text.base.size",
		line_height = "$horizon.text.base.line",
		tabular = mono or nil,
	}
end

-- An editable value (web `InlineEdit` in the value cell, `-ml-1.5`):
-- the text as a chip-cornered button a small control tall, 6 in, the hover
-- fill under the pointer; clicked, a field (the well look) holding a draft.
local Editable = ui.component(function(props: { row: Row, on_change: ((key: string, value: string) -> ())? }): Node
	local row = props.row
	local value = ui.use_state(row.value)
	local editing = ui.use_state(false)
	local draft = ui.use_state(row.value)
	local done = false
	local button = ui.ref()
	local function finish(commit: boolean)
		if done then
			return
		end
		done = true
		editing:set(false)
		local next = draft:peek()
		if commit and next ~= value:peek() then
			value:set(next)
			if props.on_change then
				props.on_change(row.key, next)
			end
		end
	end
	local function start()
		done = false
		draft:set(value:peek())
		editing:set(true)
	end
	-- (Web `-ml-1.5`: the padding hangs before the cell. A transform here:
	-- nothing follows it.)
	local nudge = -control.points("$horizon.space.6")
	local base = text_props(row.mono)
	local function frame(p: { [any]: any }): { [any]: any }
		for k, v in base do
			p[k] = v
		end
		p.h = "$horizon.size.control_sm"
		p.px = "$horizon.space.6"
		p.x = nudge
		p.rounded = "$horizon.radius.chip"
		p.color = "$horizon.color.fg"
		return p
	end
	return ui.show(
		editing,
		function(): Node
			return ui.input(hzDepth("well", frame {
				value = draft,
				label = row.key,
				grow = 1,
				min_w = 0,
				on_mount = function(el)
					el:focus()
					el:select_all()
				end,
				on_blur = function()
					finish(true)
				end,
				on_key = function(e): boolean
					if e.key == "Enter" then
						finish(true)
						local el = button:peek()
						if el then
							el:focus()
						end
						return true
					elseif e.key == "Escape" then
						finish(false)
						return true
					end
					return false
				end,
			}))
		end,
		ui.button(frame {
			ref = button,
			variant = "ghost",
			label = row.key,
			cursor = "text",
			max_w = "100%",
			py = "$horizon.space.0",
			justify = "start",
			bg = "transparent",
			hover = { bg = "$horizon.color.hover" },
			active = { bg = "$horizon.color.pressed" },
			focus = control.ring,
			on_click = start,
			control.text {
				value,
				truncate = true,
				font = if row.mono then "$horizon.font.mono" else "$horizon.font.sans",
				text_size = "$horizon.text.base.size",
				line_height = "$horizon.text.base.line",
			},
		})
	)
end)

local function row_node(row: Row, on_change: ((key: string, value: string) -> ())?): Node
	local value: Node = if row.editable
		then Editable { row = row, on_change = on_change }
		else control.text {
			row.value,
			literal = true,
			truncate = true,
			color = "$horizon.color.fg",
			font = if row.mono then "$horizon.font.mono" else "$horizon.font.sans",
			text_size = "$horizon.text.base.size",
			line_height = "$horizon.text.base.line",
		}
	local cell = text_props(row.mono)
	cell.role = "cell"
	cell.grow = 1
	cell.min_w = 0
	cell.items = "center"
	table.insert(cell, value)
	return ui.row {
		role = "row",
		w_full = true,
		h = "$horizon.size.row",
		relative = true,
		items = "center",
		gap = "$horizon.space.12",
		px = "$horizon.space.8",
		class = "hz-property-row",
		control.text {
			row.key,
			literal = true,
			role = "cell",
			w = KEY_WIDTH,
			shrink = 0,
			truncate = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.base.size",
			line_height = "$horizon.text.base.line",
			color = "$horizon.color.fg_muted",
		},
		ui.row(cell),
		disclosure.hairline(),
	}
end

-- A plain group header (web: a caps row with a hairline below).
local function caps_header(name: string): Node
	return ui.row {
		role = "row",
		w_full = true,
		h = "$horizon.size.row",
		relative = true,
		items = "center",
		px = "$horizon.space.8",
		control.text {
			string.upper(name),
			literal = true,
			role = "columnheader",
			truncate = true,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			letter_spacing = "$horizon.text.xs.caps",
			weight = "$horizon.weight.caps",
			color = "$horizon.color.fg_subtle",
		},
		disclosure.hairline(),
	}
end

local function contains(list: { string }, name: string): boolean
	return table.find(list, name) ~= nil
end

return ui.component(function(props: Props): Node
	local rows = if control.is_state(props.rows) then props.rows else ui.use_state(props.rows or {})
	local open_groups = if control.is_state(props.open_groups)
		then props.open_groups
		else ui.use_state(props.open_groups or props.default_open_groups)
	local on_change = props.on_value_change
	local collapsible = props.collapsible_groups == true

	-- The groups in the order they first appear, ungrouped rows first.
	local groups = ui.computed(function(): { { name: string } }
		local out, seen = {}, {}
		for _, r in rows:get() do
			local name = r.group or UNGROUPED
			if not seen[name] then
				seen[name] = true
				table.insert(out, { name = name })
			end
		end
		table.sort(out, function(a, b)
			return a.name == UNGROUPED and b.name ~= UNGROUPED
		end)
		return out
	end)

	-- Opening or closing group `name` (web setGroup): from "every group"
	-- the list is first made explicit.
	local function set_group(name: string, want: boolean)
		local base: { string } = {}
		local now = open_groups:peek()
		if now == nil then
			for _, g in groups:peek() do
				if g.name ~= UNGROUPED then
					table.insert(base, g.name)
				end
			end
		else
			for _, n in now do
				if n ~= name then
					table.insert(base, n)
				end
			end
		end
		if want and not contains(base, name) then
			table.insert(base, name)
		elseif not want then
			local i = table.find(base, name)
			if i then
				table.remove(base, i)
			end
		end
		open_groups:set(base)
	end

	local function group(g: { name: string }): Node
		local name = g.name
		local members = ui.computed(function(): { Row }
			local out = {}
			for _, r in rows:get() do
				if (r.group or UNGROUPED) == name then
					table.insert(out, r)
				end
			end
			return out
		end)
		-- (A row follows its item as state: a row that changes is built
		-- again in place, as HzListGroup's rows are.)
		local body = ui.each(members, function(_: Row, _: number, row: any): Node
			return ui.presence(function()
				return row:get()
			end, function(r: Row): Node
				return row_node(r, on_change)
			end, { w_full = true })
		end, {
			key = function(r: Row): string
				return r.key
			end,
			w_full = true,
		})
		if name == UNGROUPED then
			return ui.column { w_full = true, role = "group", body }
		elseif not collapsible then
			return ui.column { w_full = true, role = "group", label = name, caps_header(name), body }
		end
		local open = ui.computed(function(): boolean
			local list = open_groups:get()
			return list == nil or contains(list, name)
		end)
		return ui.column {
			w_full = true,
			role = "group",
			label = name,
			disclosure.header {
				title = name,
				open = open,
				variant = "caps",
				set = function(want: boolean)
					set_group(name, want)
				end,
			},
			ui.show(open, body),
		}
	end

	return ui.column {
		w_full = true,
		role = "grid",
		color = "$horizon.color.fg",
		class = "hz-property-grid",
		ui.each(groups, group, {
			key = function(g: { name: string }): string
				return g.name
			end,
			w_full = true,
		}),
	}
end)
