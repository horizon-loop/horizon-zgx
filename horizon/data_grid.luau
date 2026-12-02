-- HzDataGrid: tabular data with sortable headers, row selection, resizable
-- columns, a sticky header, loading rows and virtualised rows (desktop
-- `HzDataGrid` and `HzDataGridLogic`, Components/Data/HzDataGrid.swift,
-- HzDataGridLogic.swift; web: horizon-ui `DataGrid`,
-- components/data/DataGrid.tsx; A2UI `DataGrid`).
--
--   HzDataGrid {
--       columns = {
--           { key = "name", header = "Test", sortable = true, mono = true, min_width = 180 },
--           { key = "ms", header = "Duration", align = "right", width = 120, sortable = true,
--             text = function(r) return `{r.ms} ms` end },
--           { key = "status", header = "Status", width = 110, cell = function(r) return HzTag { … } end },
--       },
--       rows = runs,                 -- a list (or a list state), each row with an `id`
--       selectable = true, selection = picked, resizable_columns = true, max_height = 320,
--       on_row_activate = function(row) … end,
--   }
--
-- A card-radius box with a hairline border on the surface. The header (32,
-- `horizon.grid.header`) is the panel at 90% with a hairline below: caps
-- labels (mono xs, fg_subtle); a sortable header is a button cycling
-- ascending → descending → unsorted (HzDataGridLogic `nextSort`), the label
-- in fg and a 12 arrow after it while sorted (up ascending, down
-- descending; 60% under the pointer). Rows are `density` tall
-- (`comfortable` a list row, `compact` a dense row), a hairline below, the
-- hover tint, the `selected` fill when picked; cells 12 in, one line ending
-- in "…": text base, `mono` cells mono sm, right-aligned cells with tabular
-- figures. A column's `value(row)` is what it sorts by (numbers
-- numerically, text numeric-aware: "Test2" before "Test10"; default
-- `row[key]`), `text(row)` what it shows (default the value), `cell(row)`
-- a node instead.
--
-- Columns with a `width` keep it; the others share the room left, none
-- narrower than `min_width` or `horizon.grid.min` (CSS's `minmax(min,
-- 1fr)`). A grid narrower than its columns' minimums scrolls sideways.
-- `resizable_columns` puts a handle on each header's right edge: drag it,
-- or focus it and press Left/Right (`horizon.grid.step`); never narrower
-- than the minimum. `selectable` adds a checkbox column whose header box
-- selects every row (mixed over a partial selection); clicking a row's box
-- toggles it.
--
-- The rows are a virtualised list (`ui.list`, keyed by `id`): with
-- `max_height` (the whole grid's, border included) only the rows in view
-- are built, so a grid of a hundred thousand rows costs what its visible
-- ones do, and nothing runs while it rests. `sticky_header` (default) keeps
-- the header while the rows scroll; false scrolls it with them. The rows
-- are one Tab stop: Up/Down, Home/End and Page Up/Down move focus through
-- every row, Space toggles the focused row's selection, Return (or a
-- click) activates it (`on_row_activate(row)`). `loading` shows six
-- skeleton rows; no rows shows `empty_state` (a string, sm muted, or a
-- node; default a small "No results" HzEmptyState).
--
-- Bindings (native `Binding`): `sort` ({ key, direction = "asc" | "desc" }
-- or nil) and `selection` (a list of row ids) are states the grid reads and
-- writes, or values it starts its own from (`default_sort`,
-- `default_selection` too).

local HzCheckbox = require("@self/checkbox")
local HzEmptyState = require("@self/empty_state")
local control = require("@self/control")
local disclosure = require("@self/disclosure")
local icons = require("@self/icons")

export type Align = "left" | "right" | "center"
export type Direction = "asc" | "desc"
export type Sort = { key: string, direction: Direction }
export type Density = "comfortable" | "compact"
export type Value = string | number

export type Column = {
	key: string,
	header: string,
	width: number?,
	min_width: number?,
	align: Align?,
	sortable: boolean?,
	mono: boolean?,
	value: ((row: any) -> Value?)?,
	text: ((row: any) -> string)?,
	cell: ((row: any) -> Node)?,
}

export type Props = {
	columns: { Column },
	rows: any,
	sort: any?,
	default_sort: Sort?,
	selectable: boolean?,
	selection: any?,
	default_selection: { string }?,
	resizable_columns: boolean?,
	sticky_header: boolean?,
	density: Density?,
	max_height: number?,
	loading: any?,
	empty_state: (string | Node)?,
	label: string?,
	on_row_activate: ((row: any) -> ())?,
	-- Stretches to its parent's height, the rows scrolling in what the
	-- header leaves (web `className="h-full"`, as HzResourceTable's `fill`).
	fill: boolean?,
}

export type Spec = { width: number?, min_width: number? }

-- HzDataGridLayout and HzDataGridLogic: the grid's rules as plain functions.
local logic = {}

-- The narrowest a column gets (web MIN_RESIZE), the select column, the
-- arrow keys' resize step.
function logic.min_column(): number
	return control.points("$horizon.grid.min")
end
function logic.select_column(): number
	return control.points("$horizon.grid.select")
end
function logic.key_step(): number
	return control.points("$horizon.grid.step")
end

-- A flexible column's minimum (web `Math.max(MIN_RESIZE, minWidth)`).
function logic.flex_min(spec: Spec): number
	return math.max(logic.min_column(), spec.min_width or logic.min_column())
end

-- What a column needs at least.
function logic.minimum(spec: Spec): number
	return spec.width or logic.flex_min(spec)
end

-- The narrowest a row gets (web `minTotal`).
function logic.minimum_width(specs: { Spec }, selectable: boolean): number
	local total = if selectable then logic.select_column() else 0
	for _, s in specs do
		total += logic.minimum(s)
	end
	return total
end

-- Each column's width in a row `available` wide (the select column left
-- out), as CSS grid resolves `minmax(min, 1fr)`: the free room shared
-- equally by the flexible columns; one whose share is under its minimum
-- keeps its minimum and the rest share what is left.
function logic.column_widths(specs: { Spec }, available: number): { number }
	local widths: { number } = {}
	local flexible: { number } = {}
	local free = available
	for i, s in specs do
		widths[i] = s.width or 0
		if s.width then
			free -= s.width
		else
			table.insert(flexible, i)
		end
	end
	while #flexible > 0 do
		local share = math.max(0, free) / #flexible
		local rest: { number } = {}
		local pinned = false
		for _, i in flexible do
			local min = logic.flex_min(specs[i])
			if min > share then
				widths[i] = min
				free -= min
				pinned = true
			else
				table.insert(rest, i)
			end
		end
		if not pinned then
			for _, i in flexible do
				widths[i] = share
			end
			break
		end
		flexible = rest
	end
	return widths
end

-- A resized column's width: `width` moved by `delta`, never under the
-- narrowest or the column's `min_width`.
function logic.resized(width: number, delta: number, min_width: number?): number
	return math.max(logic.min_column(), min_width or 0, width + delta)
end

-- The rows a viewport shows: first and last (from 1) of those overlapping
-- `offset` to `offset + viewport`; none is `1, 0`.
function logic.visible_rows(offset: number, viewport: number, row_height: number, count: number): (number, number)
	if count <= 0 or row_height <= 0 or viewport <= 0 then
		return 1, 0
	end
	local first = math.min(count, math.max(0, math.floor(offset / row_height)))
	local stop = math.min(count, math.max(first, math.ceil((offset + viewport) / row_height)))
	return first + 1, stop
end

-- Rows per Page Up / Page Down: those the viewport holds whole (at least 1).
function logic.page_size(viewport: number, row_height: number): number
	if row_height <= 0 then
		return 1
	end
	return math.max(1, math.floor(viewport / row_height))
end

-- What clicking header `key` does to the sort: another column sorts
-- ascending, then the same column descending, then unsorted.
function logic.next_sort(current: Sort?, key: string): Sort?
	if current == nil or current.key ~= key then
		return { key = key, direction = "asc" }
	end
	return if current.direction == "asc" then { key = key, direction = "desc" } else nil
end

local function sign(a: any, b: any): number
	return if a < b then -1 elseif a > b then 1 else 0
end

-- A value made ready to compare: a number as it is; text lowercased and
-- split into runs of digits (as numbers) and of the rest, for a
-- numeric-aware order, and kept whole to break ties.
type Prepared = number | { runs: { string | number }, text: string }

local function prepare(v: Value?): Prepared
	if type(v) == "number" then
		return v
	end
	local text = if v == nil then "" else tostring(v)
	local out: { string | number } = {}
	for digits, rest in string.gmatch(string.lower(text), "(%d*)(%D*)") do
		if digits ~= "" then
			table.insert(out, tonumber(digits) :: number)
		end
		if rest ~= "" then
			table.insert(out, rest)
		end
	end
	return { runs = out, text = text }
end

local function compare_prepared(a: Prepared, b: Prepared): number
	if type(a) == "number" and type(b) == "number" then
		return sign(a, b)
	end
	-- A number beside text compares as its text (web `String(a)`).
	local x: any = if type(a) == "number" then prepare(tostring(a)) else a
	local y: any = if type(b) == "number" then prepare(tostring(b)) else b
	local p, q = x.runs, y.runs
	for i = 1, math.min(#p, #q) do
		local m, n = p[i], q[i]
		-- Digits before letters, as `localeCompare` has them.
		local order = if type(m) == type(n) then sign(m, n) else sign(tostring(m), tostring(n))
		if order ~= 0 then
			return order
		end
	end
	local order = sign(#p, #q)
	if order ~= 0 then
		return order
	end
	return sign(x.text, y.text)
end

-- Orders two values: -1, 0 or 1. Numbers numerically, else text with
-- numeric-aware, case-insensitive ordering (web `localeCompare` numeric).
function logic.compare(a: Value?, b: Value?): number
	return compare_prepared(prepare(a), prepare(b))
end

-- A column's value in a row (web `cellValue`).
function logic.value(column: Column, row: any): Value?
	if column.value then
		return column.value(row)
	end
	return row[column.key]
end

-- The text a column shows (or stands for) in a row (web `cellText`).
function logic.text(column: Column, row: any): string
	if column.text then
		return column.text(row)
	end
	local v = logic.value(column, row)
	return if v == nil then "" else tostring(v)
end

-- `rows` in `sort` order by `value` (stable); as they are when unsorted.
function logic.sorted(rows: { any }, sort: Sort?, value: ((row: any) -> Value?)?): { any }
	if sort == nil or value == nil then
		return rows
	end
	-- (Each value prepared once, not at every comparison.)
	local keyed = {}
	for i, row in rows do
		keyed[i] = { i = i, row = row, v = prepare(value(row)) }
	end
	local flip = if sort.direction == "desc" then -1 else 1
	table.sort(keyed, function(a, b)
		local order = compare_prepared(a.v, b.v) * flip
		if order == 0 then
			return a.i < b.i
		end
		return order < 0
	end)
	local out = {}
	for i, k in keyed do
		out[i] = k.row
	end
	return out
end

-- The select-all box: unchecked with none picked, checked with every row
-- picked, indeterminate between.
function logic.select_all_state(ids: { string }, selected: { string }): HzCheckbox.Checked
	local picked = 0
	local set = {}
	for _, id in selected do
		set[id] = true
	end
	for _, id in ids do
		if set[id] then
			picked += 1
		end
	end
	return if picked == 0 then "unchecked" elseif picked == #ids then "checked" else "indeterminate"
end

-- Clicking select-all: every row unless all are picked, then none.
function logic.toggled_all(ids: { string }, selected: { string }): { string }
	return if logic.select_all_state(ids, selected) == "checked" then {} else table.clone(ids)
end

-- Toggling one row's box (or Space on it).
function logic.toggled(id: string, selected: { string }): { string }
	local out = table.clone(selected)
	local i = table.find(out, id)
	if i then
		table.remove(out, i)
	else
		table.insert(out, id)
	end
	return out
end

-- Web ALIGN.
local JUSTIFY: { [Align]: string } = { left = "start", right = "end", center = "center" }
-- hz-literal: the skeleton bars' widths (web SKELETON_W) and their count,
-- literals there too.
local SKELETON = { "66%", "50%", "75%", "33%", "50%" }
local SKELETON_ROWS = 6
-- hz-literal: the sort arrow's box (web `size-3`), its opacity under the
-- pointer (`group-hover/h:opacity-60`) and its half turn descending
-- (`rotate-180`): literals there too.
local ARROW = 12
local ARROW_HOVER = 0.6
local HALF_TURN = 180

local function caps(text: string): Node
	return control.text {
		string.upper(text),
		literal = true,
		truncate = true,
		font = "$horizon.font.mono",
		text_size = "$horizon.text.xs.size",
		line_height = "$horizon.text.xs.line",
		letter_spacing = "$horizon.text.xs.caps",
		weight = "$horizon.weight.caps",
	}
end

-- A sortable header's button (web: `-mx-1.5 gap-1 rounded-hz-chip px-1.5
-- py-0.5`): the label and the arrow; fg while sorted or under the pointer.
local SortButton = ui.component(function(props: { column: Column, sort: any }): Node
	local key = props.column.key
	local sort = props.sort
	local hovered = ui.use_state(false)
	local function active(): boolean
		local s = sort:get()
		return s ~= nil and s.key == key
	end
	local motion = control.motion("horizon.duration.2", "horizon.ease.out")
	local descending = ui.computed(function(): boolean
		local s = sort:get()
		return s ~= nil and s.key == key and s.direction == "desc"
	end)
	-- (Web `-mx-1.5`: the button's padding hangs outside the cell's. A
	-- transform here, toward the side it is aligned to: nothing follows it.)
	local hang = control.points("$horizon.space.6")
	local align = props.column.align or "left"
	local nudge = if align == "left" then -hang elseif align == "right" then hang else 0
	return ui.button {
		variant = "ghost",
		label = props.column.header,
		min_w = 0,
		x = nudge,
		px = "$horizon.space.6",
		py = "$horizon.space.2",
		gap = "$horizon.space.4",
		items = "center",
		rounded = "$horizon.radius.chip",
		bg = "transparent",
		color = function()
			return if active() or hovered:get() then "$horizon.color.fg" else "$horizon.color.fg_subtle"
		end,
		hover = { bg = "transparent" },
		active = { bg = "transparent" },
		focus = control.ring,
		on_hover = function(inside: boolean)
			hovered:set(inside)
		end,
		on_click = function()
			sort:set(logic.next_sort(sort:peek(), key))
		end,
		caps(props.column.header),
		icons.svg("arrowUp", {
			size = ARROW,
			aria_hidden = true,
			opacity = function()
				return if active() then 1 elseif hovered:get() then ARROW_HOVER else 0
			end,
			rotate = if motion
				then ui.tween(descending, { from = 0, to = HALF_TURN, duration = motion.duration, ease = motion.ease })
				else function()
					return if descending:get() then HALF_TURN else 0
				end,
		}),
	}
end)

-- A column's resize handle (web `role="separator"`): `horizon.grid.handle`
-- wide on the header's right edge, 4 in from top and bottom, a strong
-- hairline down its middle, the hover fill under the pointer or while
-- dragged; Left/Right step it.
local Handle = ui.component(function(props: { column: Column, width: () -> number, set: (number) -> () }): Node
	local column = props.column
	local dragging = ui.use_state(false)
	local start: { x: number, w: number }? = nil
	return ui.row {
		-- (Web `role="separator"`, which zgx lacks; a labelled focusable.)
		label = `Resize {column.header}`,
		focusable = true,
		absolute = true,
		right = 0,
		top = control.points("$horizon.space.4"),
		bottom = control.points("$horizon.space.4"),
		w = "$horizon.grid.handle",
		justify = "center",
		rounded = "$horizon.radius.chip",
		cursor = "col_resize",
		bg = function()
			return if dragging:get() then "$horizon.color.hover" else "transparent"
		end,
		hover = { bg = "$horizon.color.hover" },
		focus = control.ring,
		on_press = function(e)
			start = { x = e.x, w = props.width() }
			dragging:set(true)
		end,
		on_pointer_move = function(e)
			local s = start
			if s then
				props.set(logic.resized(s.w, e.x - s.x, column.min_width))
			end
		end,
		on_release = function()
			start = nil
			dragging:set(false)
		end,
		on_key = function(e): boolean
			if e.key == "ArrowLeft" or e.key == "ArrowRight" then
				local step = if e.key == "ArrowRight" then logic.key_step() else -logic.key_step()
				props.set(logic.resized(props.width(), step, column.min_width))
				return true
			end
			return false
		end,
		ui.div { w = 1, h_full = true, bg = "$horizon.color.line_strong", aria_hidden = true },
	}
end)

-- One data row: the select cell and the column cells, the hover tint or
-- the selected fill, a hairline below, the focus ring inside it. Built in
-- a list row's scope (it owns its hover state); a plain function, not a
-- component, so the row is the list slot's own first child, which the
-- list's keyboard focuses.
local function GridRow(props: {
	-- The row's item as a state kept current (the list's live row).
	row: any,
	columns: { Column },
	layout: (index: number) -> { [any]: any },
	select_cell: { [any]: any }?,
	height: string,
	selectable: boolean,
	selected: () -> boolean,
	toggle: () -> (),
	activate: () -> (),
}): Node
	local row = props.row
	local item = row:peek()
	local hovered = ui.use_state(false)
	local first = props.columns[1]
	local p: { [any]: any } = {
		-- (An option, not a `row`: zgx's keyboard list moves focus onto rows
		-- that are options or list items, and a row of another role sits in
		-- an item of the list's own that would take the keys.)
		role = "option",
		selected = if props.selectable then props.selected else nil,
		focusable = true,
		w_full = true,
		h = props.height,
		relative = true,
		items = "center",
		color = "$horizon.color.fg",
		bg = function()
			return if props.selected() then "$horizon.color.selected"
				elseif hovered:get() then "$horizon.color.hover"
				else "transparent"
		end,
		focus = { border = "$horizon.focus.width", border_color = "$horizon.color.focus_ring", border_over = true },
		class = "hz-grid-row",
		on_hover = function(inside: boolean)
			hovered:set(inside)
		end,
		on_click = props.activate,
		on_key = function(e): boolean
			if e.key == "Enter" then
				props.activate()
				return true
			elseif e.key == " " then
				if props.selectable then
					props.toggle()
				end
				return true
			end
			return false
		end,
	}
	if props.select_cell then
		local name = if first then logic.text(first, item) else ""
		local cell = table.clone(props.select_cell)
		cell.role = "checkbox"
		cell.checked = props.selected
		cell.label = `Select {if name ~= "" then name else "row"}`
		cell.on_click = props.toggle
		table.insert(cell, HzCheckbox.Box {
			checked = function(): HzCheckbox.Checked
				return if props.selected() then "checked" else "unchecked"
			end,
			hovered = hovered,
		})
		table.insert(p, ui.row(cell))
	end
	for i, column in props.columns do
		local cell = props.layout(i)
		cell.role = "cell"
		local content: Node
		if column.cell then
			-- (Built again for an item that changes.)
			local build = column.cell
			content = ui.presence(function()
				return row:get()
			end, function(it: any): Node
				return build(it)
			end)
		else
			content = control.text {
				function(): string
					return logic.text(column, row:get())
				end,
				literal = true,
				truncate = true,
				min_w = 0,
				tabular = (column.mono or column.align == "right") or nil,
				font = if column.mono then "$horizon.font.mono" else "$horizon.font.sans",
				text_size = if column.mono then "$horizon.text.sm.size" else "$horizon.text.base.size",
				line_height = if column.mono then "$horizon.text.sm.line" else "$horizon.text.base.line",
			}
		end
		table.insert(cell, content)
		table.insert(p, ui.row(cell))
	end
	table.insert(p, disclosure.hairline())
	return ui.row(p)
end

local function key_of(row: any): string
	return row.id
end

local HzDataGrid = ui.component(function(props: Props): Node
	local columns = props.columns
	local rows = if control.is_state(props.rows) then props.rows else ui.use_state(props.rows or {})
	local sort = control.binding(props.sort, props.default_sort)
	local selection = control.binding(props.selection, props.default_selection or {})
	local selectable = props.selectable == true
	local sticky = props.sticky_header ~= false
	local density: Density = props.density or "comfortable"
	assert(density == "comfortable" or density == "compact", `HzDataGrid: density is "comfortable" or "compact", not "{density}"`)
	local height_token = if density == "compact" then "$horizon.size.row" else "$horizon.size.list_row"
	local row_h = control.points(height_token)
	local header_h = control.points("$horizon.grid.header")
	local loading = props.loading
	local function is_loading(): boolean
		return control.value(loading) == true
	end
	-- Widths the person dragged columns to, by key.
	local widths = ui.use_state({} :: { [string]: number })
	local header_cells = ui.ref()
	-- The sideways viewport: the content is as wide as it, or as the
	-- columns' minimums when those are wider (then it scrolls). zgx's
	-- scroll_x sizes its content by the content alone, so it is measured.
	local viewport = ui.ref()

	local function spec(i: number): Spec
		local c = columns[i]
		return { width = widths:get()[c.key] or c.width, min_width = c.min_width }
	end
	local min_total = ui.computed(function(): number
		local specs = {}
		for i in columns do
			specs[i] = spec(i)
		end
		return logic.minimum_width(specs, selectable)
	end)
	-- A cell's sizing: a fixed width, or a share of the room left from its
	-- minimum; 12 in, aligned as its column says.
	local function layout(i: number): { [any]: any }
		local c = columns[i]
		local function fixed(): number?
			return spec(i).width
		end
		return {
			h_full = true,
			min_w = function(): number
				return fixed() or logic.flex_min(spec(i))
			end,
			w = function(): number?
				return fixed()
			end,
			grow = function(): number
				return if fixed() then 0 else 1
			end,
			basis = function(): number?
				return if fixed() then nil else 0
			end,
			shrink = 0,
			px = "$horizon.space.12",
			items = "center",
			justify = JUSTIFY[c.align or "left"],
			overflow = "hidden",
		}
	end
	local select_cell: { [any]: any }? = if selectable
		then { w = "$horizon.grid.select", h_full = true, shrink = 0, items = "center", justify = "center" }
		else nil

	local sorted = ui.computed(function(): { any }
		local s = sort:get()
		local list = rows:get()
		if s == nil then
			return list
		end
		for _, c in columns do
			if c.key == s.key then
				return logic.sorted(list, s, function(row)
					return logic.value(c, row)
				end)
			end
		end
		return list
	end)
	local function ids(): { string }
		local out = {}
		for i, row in rows:get() do
			out[i] = key_of(row)
		end
		return out
	end

	-- The header row.
	local header: { [any]: any } = {
		role = "row",
		w_full = true,
		h = "$horizon.grid.header",
		shrink = 0,
		relative = true,
		items = "center",
		bg = "$horizon.depth.grid_header",
		class = "hz-grid-header",
	}
	if select_cell then
		local hovered = ui.use_state(false)
		local cell = table.clone(select_cell)
		table.insert(cell, ui.button {
			variant = "ghost",
			role = "checkbox",
			label = "Select all rows",
			checked = function(): boolean
				return logic.select_all_state(ids(), selection:get()) == "checked"
			end,
			disabled = function(): boolean
				return is_loading() or #rows:get() == 0
			end,
			opacity = function(): number
				return if is_loading() or #rows:get() == 0 then control.DISABLED_OPACITY else 1
			end,
			p = "$horizon.space.0",
			bg = "transparent",
			hover = { bg = "transparent" },
			active = { bg = "transparent" },
			rounded = "$horizon.radius.chip",
			focus = control.ring,
			on_hover = function(inside: boolean)
				hovered:set(inside)
			end,
			on_click = function()
				selection:set(logic.toggled_all(ids(), selection:peek()))
			end,
			HzCheckbox.Box {
				checked = function(): HzCheckbox.Checked
					return logic.select_all_state(ids(), selection:get())
				end,
				hovered = hovered,
			},
		})
		table.insert(header, ui.row(cell))
	end
	for i, column in columns do
		local cell = layout(i)
		cell.role = "columnheader"
		cell.label = column.header
		cell.ref = header_cells
		cell.relative = true
		cell.overflow = nil
		cell.color = "$horizon.color.fg_subtle"
		if column.sortable then
			table.insert(cell, SortButton { column = column, sort = sort })
		else
			table.insert(cell, caps(column.header))
		end
		if props.resizable_columns then
			table.insert(cell, Handle {
				column = column,
				width = function(): number
					local s = spec(i)
					if s.width then
						return s.width
					end
					-- A flexible column starts from where it is.
					local el = header_cells:elements()[i]
					return if el and el.width then el.width else logic.flex_min(s)
				end,
				set = function(w: number)
					widths:set_key(column.key, w)
				end,
			})
		end
		table.insert(header, ui.row(cell))
	end
	table.insert(header, disclosure.hairline())
	local header_node = ui.row(header)

	local function activate(row: any)
		if props.on_row_activate then
			props.on_row_activate(row)
		end
	end

	-- The rows' viewport: all of them, or what `max_height` leaves.
	local cap = if props.max_height then props.max_height - 2 - (if sticky then header_h else 0) else math.huge -- hz-literal: the border's two hairlines
	local function rows_height(count: number): number
		return math.max(0, math.min(count * row_h + (if sticky then 0 else header_h), cap))
	end

	local list = ui.list {
		data = sorted,
		key = "id",
		height = row_h,
		keyboard = true,
		virtualize = if sticky then nil else "ancestor",
		w_full = true,
		grow = if props.fill then 1 else nil,
		min_h = if props.fill then 0 else nil,
		h = if sticky and not props.fill
			then function(): number
				return rows_height(#sorted:get())
			end
			else nil,
		-- (Three parameters: each row is built once and follows its item as
		-- state, its root the list slot's own, which the keyboard focuses.)
		row = function(item: any, _: any, row: any): Node
			local id = key_of(item)
			local function selected(): boolean
				return table.find(selection:get(), id) ~= nil
			end
			return GridRow {
				row = row,
				columns = columns,
				layout = layout,
				select_cell = select_cell,
				height = height_token,
				selectable = selectable,
				selected = selected,
				toggle = function()
					selection:set(logic.toggled(id, selection:peek()))
				end,
				activate = function()
					activate(row:peek())
				end,
			}
		end,
	}
	local body = if sticky
		then list
		else ui.scroll {
			w_full = true,
			grow = if props.fill then 1 else nil,
			min_h = if props.fill then 0 else nil,
			h = if props.fill
				then nil
				else function(): number
					return rows_height(#sorted:get())
				end,
			header_node,
			list,
		}

	local function skeleton(): Node
		local out: { [any]: any } = { w_full = true, aria_hidden = true }
		for r = 1, SKELETON_ROWS do
			local line: { [any]: any } = { w_full = true, h = height_token, relative = true, items = "center" }
			if select_cell then
				table.insert(line, ui.row(table.clone(select_cell)))
			end
			for j in columns do
				local cell = layout(j)
				table.insert(cell, ui.div {
					w = SKELETON[(r + j - 2) % #SKELETON + 1], -- hz-literal: web SKELETON_W[(i + j) % 5], counted from 1
					h = "$horizon.grid.skeleton",
					rounded = "$horizon.radius.chip",
					bg = "$horizon.color.hover_2",
				})
				table.insert(line, ui.row(cell))
			end
			table.insert(line, disclosure.hairline())
			table.insert(out, ui.row(line))
		end
		return ui.column(out)
	end

	local function empty(): Node
		local content = props.empty_state
		local node: Node
		if content == nil then
			node = HzEmptyState { size = "sm", icon = "search", title = "No results" }
		elseif type(content) == "string" then
			node = control.text {
				content,
				literal = true,
				wrap = true,
				text_align = "center",
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_muted",
			}
		else
			node = content
		end
		return ui.row {
			role = "row",
			w_full = true,
			min_h = "$horizon.size.list_row",
			px = "$horizon.space.12",
			py = "$horizon.space.24",
			items = "center",
			justify = "center",
			node,
		}
	end

	local state = ui.computed(function(): string
		return if is_loading() then "loading" elseif #rows:get() == 0 then "empty" else "rows"
	end)

	return ui.column {
		role = "grid",
		label = props.label,
		w_full = true,
		shrink = 0,
		h_full = props.fill or nil,
		bg = "$horizon.color.surface",
		rounded = "$horizon.radius.card",
		border = 1,
		border_color = "$horizon.color.line",
		overflow = "hidden",
		class = "hz-data-grid",
		ui.scroll_x {
			ref = viewport,
			w_full = true,
			grow = if props.fill then 1 else nil,
			ui.column {
				h_full = props.fill or nil,
				w = function(): number
					return math.max(viewport.width or 0, min_total:get())
				end,
				ui.show(function(): boolean
					return sticky or state:get() ~= "rows"
				end, header_node),
				ui.switch(state, {
					rows = body,
					loading = function(): Node
						return skeleton()
					end,
					empty = function(): Node
						return empty()
					end,
				}),
			},
		},
	}
end)

return setmetatable({ logic = logic }, {
	__call = function(_, props: Props): Node
		return HzDataGrid(props)
	end,
})
