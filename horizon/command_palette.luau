-- HzCommandPalette: a searchable tray of files, symbols and actions with
-- fuzzy matching, result-type tabs and the keyboard (web: horizon-ui
-- `CommandPalette`, components/overlays/CommandPalette.tsx; desktop
-- HzCommandPalette, `hzCommandPalette`, Overlays/HzCommandPalette.swift).
--
--   local query = ui.state("palette.query", "")
--   HzCommandPalette { is_presented = palette_open, query = query }   -- a dialog; ⌘K toggles it
--   HzCommandPalette { query = query }                                -- the panel inline (previews)
--
-- Items `{ id, label, group?, kind? (an HzFileIcon kind), icon?, ai_icon?,
-- detail?, shortcut? = { "⌘", "N" }, on_select? }` (default: the web's
-- twenty, `HzCommandPalette.defaults`); `tabs` (default All, Files,
-- Symbols, Actions; the first shows everything, the others keep their
-- group; `{}` hides the strip).
--
-- The tray (`hz-tray`, tray radius, 8 in, `horizon.palette.width` wide): a
-- 48-tall search well (17 magnifier, text lg, the ⌘K keycap with `hotkey`);
-- the tabs (28-tall pills, the current one a raised key); the results, at
-- most 420 tall and scrolling: per group a caps label with its count, then
-- `size.palette_row` rows (16 icon in fg_muted, ai_2 for `ai_icon`; the
-- label at 14.5 with matched letters semibold and underlined in success;
-- at the end the ↵ keycap on the active row, else the shortcut in mono,
-- else the detail in caps); a "No results" state; the footer.
--
-- The query is fuzzy-matched (HzFuzzy): with a query rows sort by score,
-- grouped in the items' group order. The input keeps focus: Up/Down move
-- the active row (wrapping; the first after any change), Return runs it
-- (its `on_select`, then the palette closes), Tab / Shift-Tab cycle the
-- tabs, Escape closes; hovering a row makes it active, a click runs it.
-- Presented, it sits over the scrim 18% down the window, centred; a click
-- on the scrim closes it, focus goes back to where it was, and the query is
-- kept. `hotkey` (default) shows the ⌘K keycap; the key itself is a
-- `ui.command`, which zgx takes only at a script's top level, so the app
-- declares it there: `HzCommandPalette.hotkey(palette_open)` (⌘K / Ctrl+K
-- toggles it, View ▸ Command palette).

local HzFileIcon = require("@self/file_icon")
local HzFuzzy = require("@self/fuzzy")
local HzKbd = require("@self/kbd")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")
local well = require("@self/well")

export type Item = {
	id: string,
	label: string,
	group: string?,
	kind: string?,
	icon: icons.Name?,
	ai_icon: boolean?,
	detail: string?,
	shortcut: { string }?,
	on_select: (() -> ())?,
}
export type Props = {
	is_presented: any?,
	query: any?,
	items: { Item }?,
	tabs: { string }?,
	placeholder: string?,
	hotkey: boolean?,
	-- false: none.
	footer: (string | boolean)?,
	-- The current tab (a state; its own by default).
	tab: any?,
}

local DEFAULTS: { Item } = {
	{ id = "f1", label = "InvoiceService.kt", group = "Files", kind = "kotlin", detail = "billing" },
	{ id = "f2", label = "RateTable.kt", group = "Files", kind = "kotlin", detail = "billing" },
	{ id = "f3", label = "ledger.ts", group = "Files", kind = "ts", detail = "core" },
	{ id = "f4", label = "schema.sql", group = "Files", kind = "sql", detail = "db" },
	{ id = "f5", label = "package.json", group = "Files", kind = "json", detail = "root" },
	{ id = "f6", label = "README.md", group = "Files", kind = "md", detail = "root" },
	{ id = "f7", label = "billing-rates", group = "Files", kind = "folder", detail = "4 files" },
	{ id = "s1", label = "InvoiceService", group = "Symbols", icon = "box", detail = "class" },
	{ id = "s2", label = "computeRate", group = "Symbols", icon = "hash", detail = "function" },
	{ id = "s3", label = "RateTable", group = "Symbols", icon = "box", detail = "class" },
	{ id = "s4", label = "parseLedger", group = "Symbols", icon = "hash", detail = "function" },
	{ id = "s5", label = "LedgerEntry", group = "Symbols", icon = "type", detail = "type" },
	{ id = "s6", label = "DEFAULT_CURRENCY", group = "Symbols", icon = "hash", detail = "constant" },
	{ id = "a1", label = "New file", group = "Actions", icon = "plus", shortcut = { "⌘", "N" } },
	{ id = "a2", label = "Open settings", group = "Actions", icon = "settings", shortcut = { "⌘", "," } },
	{ id = "a3", label = "Toggle sidebar", group = "Actions", icon = "panelLeft" },
	{ id = "a4", label = "Ask Apollo", group = "Actions", icon = "sparkles", ai_icon = true, shortcut = { "⌘", "J" } },
	{ id = "a5", label = "Duplicate", group = "Actions", icon = "copyPlus", shortcut = { "⌘", "D" } },
	{ id = "a6", label = "Pin to sidebar", group = "Actions", icon = "pin", shortcut = { "⌥", "P" } },
	{ id = "a7", label = "Export…", group = "Actions", icon = "share", shortcut = { "⇧", "⌘", "E" } },
}
local DEFAULT_TABS = { "All", "Files", "Symbols", "Actions" }
local DEFAULT_FOOTER = "↵ open · esc close"
local DEFAULT_PLACEHOLDER = "Search files, symbols and actions"

export type Entry = {
	key: string,
	-- A group's label, or a row.
	group: string?,
	count: number?,
	-- A row's item, its place in `items` (a state holds data, never the
	-- items' functions).
	at: number?,
	ranges: { { number } }?,
	-- A row's place in the flat list, from 1.
	index: number?,
}

-- The sections for a query and tab (web CommandPalette `useMemo`, native
-- HzCommandPaletteModel.rebuild): entries in order and the flat rows.
local function model(items: { Item }, tabs: { string }, tab: string, query: string): ({ Entry }, { Entry })
	local filtered = {}
	for at, item in items do
		if tab == "" or tab == tabs[1] or item.group == tab then
			table.insert(filtered, { item = item, at = at })
		end
	end
	local scored = {}
	for order, f in filtered do
		local m = HzFuzzy.match(query, f.item.label)
		if m then
			table.insert(scored, { item = f.item, at = f.at, ranges = m.ranges, score = m.score, order = order })
		end
	end
	if query ~= "" then
		table.sort(scored, function(a, b)
			if a.score ~= b.score then
				return a.score > b.score
			end
			return a.order < b.order
		end)
	end
	local groups, seen = {}, {}
	for _, f in filtered do
		local g = f.item.group or ""
		if not seen[g] then
			seen[g] = true
			table.insert(groups, g)
		end
	end
	local entries, flat = {}, {}
	for _, g in groups do
		local rows = {}
		for _, s in scored do
			if (s.item.group or "") == g then
				table.insert(rows, s)
			end
		end
		if #rows > 0 then
			if g ~= "" then
				table.insert(entries, { key = `group:{g}`, group = g, count = #rows })
			end
			for _, s in rows do
				-- (Plain data in the state: the spans as "1-4,6-6".)
				local spans = {}
				for _, r in s.ranges do
					-- hz-literal: a range's two ends (string offsets, no size).
					table.insert(spans, `{r[1]}-{r[2]}`)
				end
				local entry =
					{ key = s.item.id, at = s.at, ranges = table.concat(spans, ","), index = #flat + 1 }
				table.insert(flat, entry)
				table.insert(entries, entry)
			end
		end
	end
	return entries, flat
end

-- The label with its matched spans semibold, underlined in success (web `Highlight`).
local function highlighted(label: string, encoded: string): Node
	local ranges = {}
	for a, b in string.gmatch(encoded, "(%d+)-(%d+)") do
		table.insert(ranges, { tonumber(a) :: number, tonumber(b) :: number })
	end
	local spans: { [any]: any } = {
		literal = true,
		truncate = true,
		grow = 1,
		min_w = 0,
		font = "$horizon.font.sans",
		text_size = "$horizon.palette.text",
		line_height = "$horizon.text.md.line",
		color = "$horizon.color.fg",
	}
	local at = 1
	local n = utf8.len(label) or #label
	local function sub(a: number, b: number): string
		local from = utf8.offset(label, a) :: number
		local to = (utf8.offset(label, b + 1) :: number) - 1
		return string.sub(label, from, to)
	end
	for _, r in ranges do
		if r[1] > at then
			table.insert(spans, ui.span { sub(at, r[1] - 1) })
		end
		table.insert(spans, ui.span {
			-- hz-literal: a range's two ends (string offsets, no size).
			sub(r[1], r[2]),
			weight = "$horizon.weight.semibold",
			underline = true,
			underline_color = "$horizon.color.success",
		})
		at = r[2] + 1
	end
	if at <= n then
		table.insert(spans, ui.span { sub(at, n) })
	end
	return control.rich(spans)
end

local function caps(text: string, extra: { [string]: any }?): Node
	local p: { [any]: any } = {
		string.upper(text),
		literal = true,
		label = text,
		font = "$horizon.font.mono",
		text_size = "$horizon.text.xs.size",
		line_height = "$horizon.text.xs.line",
		letter_spacing = "$horizon.text.xs.caps",
		weight = "$horizon.weight.caps",
		color = "$horizon.color.fg_subtle",
	}
	for k, v in extra or {} do
		p[k] = v
	end
	return control.text(p)
end

local Panel = ui.component(function(props: Props & { on_close: () -> (), inline: boolean }): Node
	local items = props.items or DEFAULTS
	local tabs = props.tabs or DEFAULT_TABS
	local query = control.binding(props.query, "")
	local tab = control.binding(props.tab, tabs[1] or "")
	local active = ui.use_state(1)
	local offset = ui.use_state(0)
	local focused = ui.use_state(false)
	local hovered = ui.use_state(false)
	local built = ui.computed(function()
		local entries, flat = model(items, tabs, tab:get(), query:get())
		return { entries = entries, flat = flat }
	end)
	local entries = ui.computed(function(): { Entry }
		return built:get().entries
	end)
	local function flat(): { Entry }
		return built:peek().flat
	end
	-- The first row is active after any change of query or tab.
	ui.effect(function()
		local n = #built:get().flat
		active:set(if n > 0 then 1 else 0)
		offset:set(0)
	end)

	local row_h = control.points("$horizon.size.palette_row")
	local label_h = control.points("$horizon.space.12")
		+ control.points("$horizon.text.xs.line")
		+ control.points("$horizon.space.4")
	local max = ui.theme.get("horizon.palette.max") :: number
	-- Each entry's top and the list's natural height.
	local function tops(): ({ [string]: number }, number)
		local out, y = {}, 0
		for _, e in entries:get() do
			out[e.key] = y
			y += if e.group then label_h else row_h
		end
		return out, y
	end
	-- Keep the active row in view (web `revealIn`).
	ui.effect(function()
		local i = active:get()
		local row = flat()[i]
		if not row then
			return
		end
		local at = tops()[row.key]
		-- hz-literal: the second value `tops` returns (a position, no size).
		local view = math.min(select(2, tops()), max)
		local now = offset:peek()
		if at < now then
			offset:set(at)
		elseif at + row_h > now + view then
			offset:set(at + row_h - view)
		end
	end)

	local function run(i: number)
		local row = flat()[i]
		if not row then
			return
		end
		props.on_close()
		local select = items[row.at :: number].on_select
		if select then
			select()
		end
	end
	local function cycle(dir: number): boolean
		-- hz-literal: a count (two tabs to cycle), no size.
		if #tabs < 2 then
			return false
		end
		local at = 1
		for i, t in tabs do
			if t == tab:peek() then
				at = i
			end
		end
		-- Inline, Tab leaves after the last tab and Shift-Tab before the first.
		if props.inline and ((dir > 0 and at == #tabs) or (dir < 0 and at == 1)) then
			return false
		end
		tab:set(tabs[(at - 1 + dir) % #tabs + 1])
		return true
	end
	local function on_key(e: KeyEvent): boolean
		local n = #flat()
		if e.key == "ArrowDown" or e.key == "ArrowUp" then
			if n > 0 then
				local i = active:peek()
				local step = if e.key == "ArrowDown" then 1 else -1
				active:set(if i <= 0 then (if step > 0 then 1 else n) else (i - 1 + step) % n + 1)
			end
			return true
		elseif e.key == "Enter" then
			run(active:peek())
			return true
		elseif e.key == "Tab" then
			return cycle(if e.shift then -1 else 1)
		elseif e.key == "Escape" then
			props.on_close()
			return true
		end
		return false
	end

	-- The search input (web FIELD_BARE `text-hz-lg`): the well's bare editor
	-- at the lg step.
	local input = well.bare({
		id = "palette-input",
		value = query,
		label = "Search",
		placeholder = props.placeholder or DEFAULT_PLACEHOLDER,
		role = "combobox",
		grow = 1,
		w = 0,
		min_w = 0,
		h = "100%",
		active_descendant = function(): string?
			local row = flat()[active:get()]
			return if row then `palette-row-{row.key}` else nil
		end,
		on_focus = function()
			focused:set(true)
		end,
		on_blur = function()
			focused:set(false)
		end,
		on_key = on_key,
	})
	input.text_size = "$horizon.text.lg.size"
	input.line_height = "$horizon.text.lg.line"
	-- The search well (web `hz-field h-12 rounded-hz-card pl-4 pr-2`).
	local field = well.apply({
		h = "$horizon.palette.field",
		pl = "$horizon.space.16",
		pr = "$horizon.space.8",
		gap = "$horizon.space.12",
		items = "center",
		shrink = 0,
		rounded = "$horizon.radius.card",
		icons.svg("search", {
			size = control.metric("horizon.palette.glyph") :: number,
			tint = "$horizon.color.fg_subtle",
		}),
		ui.input(input),
		if props.hotkey ~= false and not props.inline
			then ui.div { aria_hidden = true, HzKbd { keys = { "⌘K" }, size = "md" } }
			else nil,
	}, {
		focused = focused,
		hovered = hovered,
		disabled = function(): boolean
			return false
		end,
		validation = function(): well.Validation
			return "none"
		end,
	})

	local tray: { [any]: any } = {
		label = "Command palette",
		w = "$horizon.palette.width",
		color = "$horizon.color.fg",
		font = "$horizon.font.sans",
		ui.row(field),
	}

	if #tabs > 0 then
		local strip: { [any]: any } = {
			role = "tablist",
			label = "Result type",
			gap = "$horizon.space.4",
			px = "$horizon.space.4",
			pt = "$horizon.space.8",
			shrink = 0,
		}
		for _, t in tabs do
			local function on(): boolean
				return tab:get() == t
			end
			table.insert(
				strip,
				ui.row {
					role = "tab",
					label = t,
					selected = on,
					relative = true,
					h = "$horizon.palette.tab",
					px = "$horizon.space.12",
					items = "center",
					rounded = "$radius.full",
					cursor = "default",
					color = function(): string
						return if on() then "$horizon.color.fg" else "$horizon.color.fg_muted"
					end,
					hover = { color = "$horizon.color.fg" },
					on_click = function()
						tab:set(t)
					end,
					ui.show(
						on,
						ui.div(hzDepth("key", {
							absolute = true,
							left = 0,
							top = 0,
							right = 0,
							bottom = 0,
							rounded = "$radius.full",
							aria_hidden = true,
							pointer_events = "none",
						}))
					),
					control.text {
						t,
						literal = true,
						text_size = "$horizon.text.base.size",
						line_height = "$horizon.text.base.line",
					},
				}
			)
		end
		table.insert(tray, ui.row(strip))
	end

	local function entry(e: Entry): Node
		if e.group then
			return ui.row {
				justify = "between",
				px = "$horizon.space.12",
				pt = "$horizon.space.12",
				pb = "$horizon.space.4",
				role = "heading",
				caps(e.group :: string),
				caps(tostring(e.count)),
			}
		end
		local item = items[e.at :: number]
		local index = e.index :: number
		local function is_active(): boolean
			return active:get() == index
		end
		local cells: { [any]: any } = {
			id = `palette-row-{item.id}`,
			role = "option",
			label = item.label,
			selected = is_active,
			relative = true,
			h = "$horizon.size.palette_row",
			px = "$horizon.space.12",
			gap = "$horizon.space.12",
			items = "center",
			cursor = "default",
			on_pointer_move = function()
				if active:peek() ~= index then
					active:set(index)
				end
			end,
			on_click = function()
				run(index)
			end,
			ui.show(
				is_active,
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
		-- hz-literal: the web's 16 icon box (`[&_svg]:size-4`).
		if item.icon then
			table.insert(
				cells,
				icons.svg(item.icon, {
					size = 16,
					tint = if item.ai_icon then "$horizon.color.ai_2" else "$horizon.color.fg_muted",
				})
			)
		elseif item.kind then
			table.insert(cells, HzFileIcon { kind = item.kind, size = 16 })
		end
		table.insert(cells, highlighted(item.label, e.ranges or ""))
		local trailing: { [any]: any } = { shrink = 0 }
		table.insert(
			trailing,
			ui.show(is_active, ui.div { aria_hidden = true, HzKbd { keys = { "↵" }, size = "md" } })
		)
		local rest: Node? = nil
		if item.shortcut then
			rest = control.text {
				table.concat(item.shortcut),
				literal = true,
				aria_hidden = true,
				font = "$horizon.font.mono",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_subtle",
			}
		elseif item.detail then
			rest = caps(item.detail)
		end
		if rest then
			table.insert(
				trailing,
				ui.show(function(): boolean
					return not is_active()
				end, rest)
			)
		end
		table.insert(cells, ui.row(trailing))
		return ui.row(cells)
	end

	table.insert(
		tray,
		ui.scroll {
			role = "listbox",
			label = "Results",
			offset = offset,
			shrink = 0,
			h = function(): number
				local _, total = tops()
				return math.min(total, max)
			end,
			ui.each(entries, entry, {
				key = function(e: Entry): string
					return e.key
				end,
			}),
		}
	)
	table.insert(
		tray,
		ui.show(
			function(): boolean
				return #built:get().flat == 0
			end,
			ui.column {
				items = "center",
				gap = "$horizon.space.8",
				px = "$horizon.space.16",
				py = "$horizon.space.24",
				-- hz-literal: EmptyState sm's 40 tile and 20 glyph (literals there too).
				ui.row {
					w = 40,
					h = 40,
					items = "center",
					justify = "center",
					bg = "$horizon.color.hover_2",
					rounded = "$horizon.radius.card",
					icons.svg("search", { size = 20, tint = "$horizon.color.fg_muted" }),
				},
				control.text {
					function(): string
						return `No results for “{query:get()}”`
					end,
					literal = true,
					align = "center",
					text_size = "$horizon.text.md.size",
					line_height = "$horizon.text.md.line",
					weight = "$horizon.weight.semibold",
					color = "$horizon.color.fg",
				},
			}
		)
	)
	local footer = if props.footer == nil then DEFAULT_FOOTER else props.footer
	if type(footer) == "string" then
		table.insert(
			tray,
			control.text {
				footer,
				literal = true,
				px = "$horizon.space.12",
				pt = "$horizon.space.8",
				pb = "$horizon.space.4",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_subtle",
			}
		)
	end
	-- Glass if it is on as the palette is built (as it opens): flat, as a
	-- panel zgx anchors is (a gradient fill's stops can't follow the switch),
	-- at an in-window panel's alpha (no system material behind it).
	local look = if hzDepth.glass_on()
		then hzDepth.panel("tray", hzDepth.glass(tray, "$horizon.gradient.tray.bottom", "$horizon.glass.palette"))
		else hzDepth("tray", tray)
	return ui.column(control.contain(look, { radius = "$horizon.radius.tray", inset = "$horizon.tray_pad" }))
end)

local HzCommandPalette = ui.component(function(props: Props): Node
	local open = props.is_presented
	if open == nil then
		local inline = table.clone(props) :: any
		inline.inline = true
		inline.on_close = function() end
		return Panel(inline)
	end
	local function close()
		open:set(false)
	end
	local presented = table.clone(props) :: any
	presented.inline = false
	presented.on_close = close
	local top = ui.theme.get("horizon.palette.top") :: number
	return ui.div {
		theme = { backdrop = "{horizon.color.scrim}" },
		ui.modal {
			open = open,
			label = "Command palette",
			-- The window's height (a modal's panel takes no percentage of it), the
			-- palette 18% down it (web `top-[18vh]`).
			placement = { x = "center", y = "start" },
			-- zgx-lint: allow(window-size-layout)
			h = function(): number
				return (ui.window :: any).size:get().height
			end,
			-- zgx-lint: allow(window-size-layout)
			pt = function(): number
				-- hz-literal: rounding to the point (0.5), no size.
				return math.floor((ui.window :: any).size:get().height * top + 0.5)
			end,
			w = "$horizon.palette.width",
			px = 0,
			pb = 0,
			gap = 0,
			bg = "$horizon.depth.clear",
			border = 0,
			rounded = 0,
			shadow = false,
			-- Built as it opens; the query (the caller's state) is kept.
			build = function(): Node
				return Panel(presented)
			end,
		},
	}
end)

-- ⌘K (Ctrl+K) toggling `open`: a `ui.command` (View ▸ Command palette), at
-- the calling script's top level.
local function hotkey(open: any)
	ui.command {
		id = "horizon.command_palette",
		title = "Command palette",
		menu = "View",
		key = "cmd+k",
		run = function()
			open:set(not open:peek())
		end,
	}
end

return setmetatable({ defaults = DEFAULTS, default_tabs = DEFAULT_TABS, model = model, hotkey = hotkey }, {
	__call = function(_, props: Props): Node
		return HzCommandPalette(props)
	end,
})
