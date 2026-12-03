-- HzFilteredTable: an HzDataGrid under a bar of filter chips (web:
-- horizon-ui `FilteredTable`, components/data/FilteredTable.tsx).
--
--   HzFilteredTable {
--       columns = run_columns,                    -- HzDataGrid's columns
--       rows = runs,                              -- a list or a list state
--       default_filters = { { id = "f1", field = "status", op = "is", value = "failing" } },
--   }
--
-- Each chip narrows the rows to those whose `field` column's text (what the
-- grid shows: the column's `text`, else its value) holds the chip's
-- `value`, ignoring case; an empty value, or a field no column has,
-- narrows nothing. A chip is a pill (`horizon.filter.chip` tall, the
-- hover_2 fill, 10 in on the left and 4 on the right, sm text, 6 between):
-- the column's header (fg_muted), the operator (fg_subtle), the value as
-- an input (medium, fg; "value" in fg_subtle when empty) as wide as its
-- text and at least five characters, and a 16 remove button (a 12 cross,
-- fg_subtle; fg on the hover_2 fill under the pointer). Focus in the chip
-- lifts it with the focus glow. After the chips a secondary sm "Filter"
-- button with a plus opens a menu: a "Filter by" label, then every column;
-- choosing one adds a "contains" chip for it and puts the keyboard in its
-- value. The grid shows a small "No rows match these filters" when none
-- do. 8 between the bar and the grid; the chips wrap, 6 apart.
--
-- Bindings (native `Binding`): `filters` (a list of `{ id, field, op,
-- value }`) is a state the table reads and writes in place (`push`,
-- `set_key`, `remove`), or the instance keeps its own from
-- `default_filters`; `menu_open` is the menu's (default
-- `default_menu_open`, else closed). `label` names the grid.

local HzButton = require("@self/button")
local HzDataGrid = require("@self/data_grid")
local HzDropdownMenu = require("@self/dropdown_menu")
local HzEmptyState = require("@self/empty_state")
local HzMenu = require("@self/menu")
local control = require("@self/control")
local icons = require("@self/icons")
local well = require("@self/well")

export type FilterChip = { id: string, field: string, op: string, value: string }
export type Props = {
	columns: { HzDataGrid.Column },
	rows: any,
	filters: any?,
	default_filters: { FilterChip }?,
	menu_open: any?,
	default_menu_open: boolean?,
	label: string?,
}

-- hz-literal: the narrowest value input, in characters (web
-- `Math.max(f.value.length, 5)ch`), a count.
local MIN_CHARS = 5

local M = {}

-- Whether `row` passes every chip (web FilteredTable's `shown`).
function M.matches(columns: { HzDataGrid.Column }, row: any, chips: { FilterChip }): boolean
	for _, f in chips do
		if f.value ~= "" then
			for _, c in columns do
				if c.key == f.field then
					local text = string.lower(HzDataGrid.logic.text(c, row))
					if not string.find(text, string.lower(f.value), 1, true) then
						return false
					end
					break
				end
			end
		end
	end
	return true
end

-- A column's header by its key (web `label`), else the key.
local function header(columns: { HzDataGrid.Column }, field: string): string
	for _, c in columns do
		if c.key == field then
			return c.header
		end
	end
	return field
end

local function small(text: string, color: string): Node
	return control.text {
		text,
		literal = true,
		shrink = 0,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.sm.size",
		line_height = "$horizon.text.sm.line",
		color = color,
	}
end

-- One chip, built once and following its item (`chip`, a state).
local Chip = ui.component(function(props: {
	chip: any,
	name: string,
	ch: any,
	focus_new: any,
	set_value: (id: string, value: string) -> (),
	remove: (id: string) -> (),
}): Node
	local chip = props.chip
	local id = (chip:peek() :: FilterChip).id
	local focused = ui.use_state(false)
	local field = well.bare({
		label = `{props.name} filter value`,
		placeholder = "value",
		value = function(): string
			return (chip:get() :: FilterChip).value
		end,
		on_change = function(text: string)
			props.set_value(id, text)
		end,
		w = function(): number
			local n = utf8.len((chip:get() :: FilterChip).value) or 0
			return math.max(n, MIN_CHARS) * props.ch:get()
		end,
		min_w = 0,
		h = "$horizon.text.sm.line",
		on_focus = function()
			focused:set(true)
		end,
		on_blur = function()
			focused:set(false)
		end,
		on_mount = function(el: any)
			-- Added from the menu: the keyboard goes to its value.
			if props.focus_new:peek() == id then
				props.focus_new:set(nil)
				-- (After the closing menu hands focus back to its trigger.)
				ui.after(control.points("$horizon.duration.2"), function()
					el:focus()
				end)
			end
		end,
	})
	-- (The chip's type: sm, the value medium.)
	field.text_size = "$horizon.text.sm.size"
	field.line_height = "$horizon.text.sm.line"
	field.weight = "$horizon.weight.medium"
	local input = ui.input(field)
	return ui.row {
		class = "hz-filter-chip",
		h = "$horizon.filter.chip",
		shrink = 0,
		items = "center",
		gap = "$horizon.space.6",
		pl = "$horizon.space.10",
		pr = "$horizon.space.4",
		rounded = "$radius.full",
		bg = "$horizon.color.hover_2",
		shadow = function(): any
			return if focused:get() then "$horizon.shadow.focus" else false
		end,
		small(props.name, "$horizon.color.fg_muted"),
		small((chip:peek() :: FilterChip).op, "$horizon.color.fg_subtle"),
		input,
		ui.button {
			variant = "ghost",
			label = `Remove filter {props.name}`,
			w = "$horizon.filter.remove",
			h = "$horizon.filter.remove",
			shrink = 0,
			p = "$horizon.space.0",
			items = "center",
			justify = "center",
			rounded = "$radius.full",
			bg = "transparent",
			color = "$horizon.color.fg_subtle",
			hover = { bg = "$horizon.color.hover_2", color = "$horizon.color.fg" },
			active = { bg = "$horizon.color.hover_2", color = "$horizon.color.fg" },
			focus = control.ring,
			on_click = function()
				props.remove(id)
			end,
			icons.svg("close", { size = "$horizon.filter.glyph", aria_hidden = true }),
		},
	}
end)

local HzFilteredTable = ui.component(function(props: Props): Node
	local columns = props.columns
	local rows = if control.is_state(props.rows) then props.rows else ui.use_state(props.rows or {})
	local chips = control.binding(props.filters, props.default_filters or {})
	local open = control.binding(props.menu_open, props.default_menu_open or false)
	-- The chip a menu choice just added, whose value takes the keyboard.
	local focus_new = ui.use_state(nil :: string?)
	-- A character's width in the chips' type (CSS's `ch`: the "0"'s
	-- advance), measured.
	local ch = ui.use_state(0)
	local next = 1

	local shown = ui.computed(function(): { any }
		local list = chips:get()
		local out = {}
		for _, row in rows:get() do
			if M.matches(columns, row, list) then
				table.insert(out, row)
			end
		end
		return out
	end)

	local function add(field: string)
		local id = `filter-{next}-{field}`
		next += 1
		focus_new:set(id)
		chips:push({ id = id, field = field, op = "contains", value = "" })
	end

	local items: { HzMenu.Item } = { HzMenu.label("filter-by", "Filter by") }
	for _, c in columns do
		local key = c.key
		table.insert(items, HzMenu.item(key, c.header, {
			action = function()
				add(key)
			end,
		}))
	end

	local bar = ui.row {
		w_full = true,
		relative = true,
		flex_wrap = true,
		items = "center",
		gap = "$horizon.space.6",
		-- (CSS's `ch`, measured once from the type the values are set in.)
		control.text {
			"0",
			literal = true,
			absolute = true,
			opacity = 0,
			aria_hidden = true,
			pointer_events = "none",
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			weight = "$horizon.weight.medium",
			on_resize = function(size: any)
				ch:set(size.w)
			end,
		},
		-- (zgx's `each` box stretches across its parent: a row of its own,
		-- as wide as the chips, holds it; the chips wrap inside it.)
		ui.row {
			flex_wrap = true,
			items = "center",
			gap = "$horizon.space.6",
			min_w = 0,
			ui.each(chips, function(item: FilterChip, _: number, chip: any): Node
				return Chip {
					chip = chip,
					name = header(columns, item.field),
					ch = ch,
					focus_new = focus_new,
					set_value = function(id: string, value: string)
						chips:set_key({ { id = id }, "value" }, value)
					end,
					remove = function(id: string)
						local i = chips:index_of("id", id)
						if i then
							chips:remove(i)
						end
					end,
				}
			end, {
				key = function(item: FilterChip): string
					return item.id
				end,
			}),
		},
		HzDropdownMenu {
			items = items,
			is_presented = open,
			align = "start",
			trigger = function(toggle: () -> ()): Node
				return HzButton { title = "Filter", variant = "secondary", size = "sm", icon = "plus", action = toggle }
			end,
		},
	}

	return ui.column {
		w_full = true,
		min_w = 0,
		gap = "$horizon.space.8",
		class = "hz-filtered-table",
		bar,
		HzDataGrid {
			columns = columns,
			rows = shown,
			label = props.label,
			empty_state = HzEmptyState { size = "sm", icon = "search", title = "No rows match these filters" },
		},
	}
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzFilteredTable(props)
	end,
})
