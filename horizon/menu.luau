-- HzMenu: the tray menu HzDropdownMenu and hzContextMenu open (web:
-- horizon-ui `MenuPanel`, components/overlays/Menu.tsx and inputs/list.ts;
-- desktop HzMenuPanel and HzMenuItem, Overlays/HzMenu.swift).
--
--   HzMenu { items = {
--       HzMenu.item("copy", "Copy path", { icon = "copy", shortcut = "⌘⇧C", action = copy }),
--       HzMenu.submenu("edit", "Edit", { HzMenu.item("rename", "Rename", { shortcut = "F2" }) }, { icon = "edit" }),
--       HzMenu.separator("sep"),
--       HzMenu.checkbox("wrap", "Wrap lines", wrapping),
--       HzMenu.item("delete", "Delete", { icon = "trash", danger = true }),
--   } }
--
-- Items are plain tables (`kind` default "item"), so the constructors are a
-- convenience: `{ id, label, icon?, shortcut?, disabled?, danger?, action? }`,
-- `{ kind = "checkbox", id, label, is_on (state), shortcut? }`, `{ kind =
-- "radio", id, selection (state), options = { { value, label } } }`, `{ kind
-- = "submenu", id, label, icon?, items, is_initially_open? }`, `{ kind =
-- "separator", id }`, `{ kind = "label", id, label }`.
--
-- The tray (web `hz-tray rounded-hz-tray p-hz-tray-pad min-w-[240px]`, padding
-- `tray_pad`): rows
-- `size.list_row` tall, 10 in at the sides, 8 between parts, text md; a 16
-- lead slot on every row when any row has an icon, a check or a dot (icon
-- fg_muted, a check, a 6-point dot); the shortcut mono sm fg_subtle 24
-- after the label; a chevron on submenu rows; danger rows in danger_fg
-- (never a fill); disabled rows dimmed and skipped. Separators a groove
-- line 10 in, in an 18-point block; labels caps xs fg_subtle.
--
-- One raised keycap highlight glides (`horizon.duration.2`) to the row the
-- pointer or the keyboard is on, and rests on a submenu's row while it is
-- open. Keys while it has focus: Up/Down (no wrap), Home/End (PageUp/
-- PageDown), Return or Space run the row, Right opens a submenu and Left
-- closes it, Escape closes the menu, typing jumps to the next row starting
-- with what was typed (within a second; one key repeated cycles). Running a
-- row closes the menu first (`on_dismiss`, told whether by the keyboard),
-- then does its action; a checkbox toggles `is_on`, a radio row sets
-- `selection`. A submenu opens beside its row (pointer, click, Right,
-- Return or Space).

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Item = { [string]: any }
export type Props = {
	items: { Item },
	-- The first enabled row starts highlighted (a menu opened from the keyboard).
	highlights_first: boolean?,
	-- Take keyboard focus as it mounts (default true; a static mock passes false).
	takes_focus: boolean?,
	-- A row was run or Escape pressed; `by_keyboard`: focus goes back to the trigger.
	on_dismiss: ((by_keyboard: boolean) -> ())?,
	-- (A submenu's: Left closes it.)
	on_close_submenu: (() -> ())?,
	-- Names the panel node (`#id`).
	id: string?,
	-- Built in `HzMenu.popover`'s panel, which wears the tray: the tray
	-- paints nothing of its own.
	panel: boolean?,
}

type Row = {
	key: string,
	label: string,
	lead: string, -- "none" | "blank" | "icon" | "check" | "radio"
	icon: string?,
	on: (() -> boolean)?,
	shortcut: string?,
	disabled: boolean,
	danger: boolean,
	submenu: { Item }?,
	opens: boolean,
	perform: () -> (),
	-- Its top inside the tray's padding.
	top: number,
}

local M = {}

function M.item(id: string, label: string, opts: { [string]: any }?): Item
	local out: Item = if opts then table.clone(opts) else {}
	out.id, out.label = id, label
	return out
end

function M.checkbox(id: string, label: string, is_on: any, opts: { [string]: any }?): Item
	local out = M.item(id, label, opts)
	out.kind, out.is_on = "checkbox", is_on
	return out
end

function M.radio(id: string, selection: any, options: { { value: string, label: string } }): Item
	return { kind = "radio", id = id, selection = selection, options = options }
end

function M.submenu(id: string, label: string, items: { Item }, opts: { [string]: any }?): Item
	local out = M.item(id, label, opts)
	out.kind, out.items = "submenu", items
	return out
end

function M.separator(id: string): Item
	return { kind = "separator", id = id }
end

function M.label(id: string, label: string): Item
	return { kind = "label", id = id, label = label }
end

local function noop() end

-- The rows and what lies between them, with each part's top (heights from
-- tokens: a row, a separator's block, a label's line and padding).
local function layout(items: { Item }): ({ { [string]: any } }, { Row })
	local row_h = control.points("$horizon.size.list_row")
	-- hz-literal: a separator block is the 1-point groove and its margins.
	local sep_h = 1 + 2 * (control.metric("horizon.menu.separator") :: number)
	local label_h = control.points("$horizon.text.xs.line")
		+ control.points("$horizon.space.8")
		+ control.points("$horizon.space.4")
	local lead = false
	for _, item in items do
		local kind = item.kind or "item"
		if kind == "checkbox" or kind == "radio" or ((kind == "item" or kind == "submenu") and item.icon) then
			lead = true
		end
	end
	local function slot(icon: string?): string
		return if icon then "icon" elseif lead then "blank" else "none"
	end
	local parts, rows = {}, {}
	local y = 0
	local function add(row: Row)
		row.top = y
		table.insert(rows, row)
		table.insert(parts, { kind = "row", index = #rows })
		y += row_h
	end
	for _, item in items do
		local kind = item.kind or "item"
		if kind == "item" then
			add({
				key = item.id,
				label = item.label,
				lead = slot(item.icon),
				icon = item.icon,
				shortcut = item.shortcut,
				disabled = item.disabled == true,
				danger = item.danger == true,
				opens = false,
				perform = item.action or noop,
				top = 0,
			})
		elseif kind == "checkbox" then
			local state = item.is_on
			add({
				key = item.id,
				label = item.label,
				lead = "check",
				on = function(): boolean
					return control.value(state) == true
				end,
				shortcut = item.shortcut,
				disabled = item.disabled == true,
				danger = false,
				opens = false,
				perform = function()
					-- (A plain value shows as it is: a mock.)
					if control.is_state(state) then
						state:set(not state:peek())
					end
				end,
				top = 0,
			})
		elseif kind == "radio" then
			local selection = item.selection
			for _, option in item.options do
				add({
					key = `{item.id}.{option.value}`,
					label = option.label,
					lead = "radio",
					on = function(): boolean
						return control.value(selection) == option.value
					end,
					disabled = false,
					danger = false,
					opens = false,
					perform = function()
						if control.is_state(selection) then
							selection:set(option.value)
						end
					end,
					top = 0,
				})
			end
		elseif kind == "submenu" then
			add({
				key = item.id,
				label = item.label,
				lead = slot(item.icon),
				icon = item.icon,
				disabled = item.disabled == true,
				danger = false,
				submenu = item.items,
				opens = item.is_initially_open == true,
				perform = noop,
				top = 0,
			})
		elseif kind == "separator" then
			table.insert(parts, { kind = "separator", id = item.id })
			y += sep_h
		elseif kind == "label" then
			table.insert(parts, { kind = "label", id = item.id, label = item.label })
			y += label_h
		else
			error(`HzMenu: no item kind "{kind}"`)
		end
	end
	return parts, rows
end

-- Whether a key is a character typeahead takes (no command modifiers).
local function typed(e: KeyEvent): boolean
	return #e.key == 1 and not (e.cmd or e.ctrl or e.alt or e.meta) and string.match(e.key, "%C") ~= nil
end

-- zgx's popover for a menu (HzDropdownMenu, hzContextMenu, a submenu): its
-- own panel wears the tray (`hzDepth.panel`), as zgx shows it in a window
-- of its own; build an `HzMenu { panel = true, … }` in it.
function M.popover(props: { [any]: any }): Node
	props.p = 0
	props.w = "max-content"
	return ui.popover(hzDepth.panel("tray", props))
end

local HzMenu
HzMenu = ui.component(function(props: Props): Node
	local parts, rows = layout(props.items)
	local dismiss = props.on_dismiss or noop
	local function first_enabled(): number
		for i, row in rows do
			if not row.disabled then
				return i
			end
		end
		return 0
	end
	local initial_sub = ""
	for _, row in rows do
		if row.opens and row.submenu then
			initial_sub = row.key
			break
		end
	end
	-- 0: none.
	local highlighted = ui.use_state(if props.highlights_first then first_enabled() else 0)
	local open_sub = ui.use_state(initial_sub)
	local sub_focus = ui.use_state(false)
	local search = { text = "", at = 0 }
	local panel = ui.ref()

	local function index_of(key: string): number
		for i, row in rows do
			if row.key == key then
				return i
			end
		end
		return 0
	end
	-- The row the highlight is on: an open submenu's, else the highlighted.
	local function shown(): number
		local sub = open_sub:get()
		if sub ~= "" then
			return index_of(sub)
		end
		return highlighted:get()
	end
	local function focus_panel()
		local el = panel:peek()
		if el then
			el:focus({ scroll = false })
		end
	end

	local function activate(i: number, by_keyboard: boolean)
		local row = rows[i]
		if not row or row.disabled then
			return
		end
		highlighted:set(i)
		if row.submenu then
			sub_focus:set(by_keyboard)
			open_sub:set(row.key)
			return
		end
		dismiss(by_keyboard)
		row.perform()
	end

	local function enabled(): { number }
		local out = {}
		for i, row in rows do
			if not row.disabled then
				table.insert(out, i)
			end
		end
		return out
	end

	local function typeahead(ch: string)
		local list = enabled()
		if #list == 0 then
			return
		end
		local now = ui.now()
		-- hz-literal: Radix's typeahead window, a second (a literal there too).
		search.text = if now - search.at > 1000 then ch else search.text .. ch
		search.at = now
		local lowered = string.lower(search.text)
		local first = string.sub(lowered, 1, 1)
		local repeated = string.gsub(lowered, "%" .. first, "") == ""
		local needle = if repeated then first else lowered
		local current = highlighted:peek()
		local start = 0
		for j, i in list do
			if i == current then
				start = j
			end
		end
		-- One character (or one repeated) looks from the next row on; a word
		-- keeps the current row if it still matches.
		for step = (if #needle == 1 then 1 else 0), #list do
			local i = list[(start - 1 + step) % #list + 1]
			if string.sub(string.lower(rows[i].label), 1, #needle) == needle then
				highlighted:set(i)
				if open_sub:peek() ~= "" then
					open_sub:set("")
				end
				return
			end
		end
	end

	local function on_key(e: KeyEvent): boolean
		local list = enabled()
		if e.key == "Escape" then
			dismiss(true)
			return true
		end
		if #list == 0 then
			return false
		end
		local current = highlighted:peek()
		local at = 0
		for j, i in list do
			if i == current then
				at = j
			end
		end
		-- While a typeahead search runs, Space is part of it.
		if e.key == " " and search.text ~= "" and ui.now() - search.at <= 1000 then -- hz-literal: a second
			typeahead(" ")
			return true
		end
		local key = e.key
		if key == "ArrowDown" then
			highlighted:set(if at == 0 then list[1] else list[math.min(at + 1, #list)])
		elseif key == "ArrowUp" then
			highlighted:set(if at == 0 then list[#list] else list[math.max(at - 1, 1)])
		elseif key == "Home" or key == "PageUp" then
			highlighted:set(list[1])
		elseif key == "End" or key == "PageDown" then
			highlighted:set(list[#list])
		elseif key == "Enter" or key == " " then
			if current ~= 0 then
				activate(current, true)
			end
			return true
		elseif key == "ArrowRight" then
			if current ~= 0 and rows[current].submenu then
				activate(current, true)
			end
			return true
		elseif key == "ArrowLeft" then
			if props.on_close_submenu then
				props.on_close_submenu()
				return true
			end
			return false
		elseif typed(e) then
			typeahead(e.key)
			return true
		else
			return false
		end
		if open_sub:peek() ~= "" then
			open_sub:set("")
		end
		return true
	end

	local function hover(i: number, inside: boolean)
		if not inside then
			return
		end
		local row = rows[i]
		if row.disabled then
			if open_sub:peek() == "" then
				highlighted:set(0)
			end
			return
		end
		highlighted:set(i)
		if row.submenu then
			if open_sub:peek() ~= row.key then
				sub_focus:set(false)
				open_sub:set(row.key)
			end
		elseif open_sub:peek() ~= "" then
			open_sub:set("")
		end
	end

	-- The highlight's top: set at once as it appears, gliding between rows
	-- (not under reduced motion or static rendering).
	local still = ui.use_context("horizon.static", false)
	local function first_shown(): number
		local sub = open_sub:peek()
		return if sub ~= "" then index_of(sub) else highlighted:peek()
	end
	local at = ui.use_state(if first_shown() ~= 0 then rows[first_shown()].top else 0)
	-- What it showed last: from none it appears in place, it glides only
	-- from row to row.
	local last = { shown = first_shown() }
	ui.effect(function()
		local i = shown()
		local was = last.shown
		last.shown = i
		if i == 0 then
			return
		end
		local target = rows[i].top
		if at:peek() == target then
			return
		end
		local motion = if still then nil else control.motion("horizon.duration.2", "horizon.ease.out")
		if not motion or was == 0 then
			at:set(target)
			return
		end
		local moving = anime.animate(at, { value = target, duration = motion.duration, ease = motion.ease })
		ui.on_cleanup(function()
			moving:cancel()
		end)
	end)
	-- Focus to the tray as it mounts, and again before the next frame (the
	-- popover focuses its own panel as it opens).
	if props.takes_focus ~= false and not still then
		ui.effect(function()
			local el = panel:get()
			if el then
				el:focus({ scroll = false })
				local stop = ui.after(0, function()
					el:focus({ scroll = false })
				end)
				ui.on_cleanup(stop)
			end
		end)
	end

	local pad = "$horizon.tray_pad"
	local tray: { [any]: any } = {
		id = props.id,
		ref = panel,
		role = "menu",
		focusable = true,
		relative = true,
		min_w = "$horizon.menu.min_w",
		w = "max-content",
		color = "$horizon.color.fg",
		font = "$horizon.font.sans",
		on_key = on_key,
		on_hover = function(inside: boolean)
			if not inside and open_sub:peek() == "" then
				highlighted:set(0)
			end
		end,
		-- The highlight, under the rows.
		ui.show(
			function(): boolean
				return shown() ~= 0
			end,
			ui.div(hzDepth("key", {
				absolute = true,
				left = control.points(pad),
				right = control.points(pad),
				top = function(): number
					return control.points(pad) + at:get()
				end,
				h = "$horizon.size.list_row",
				aria_hidden = true,
				pointer_events = "none",
			}))
		),
	}
	for _, part in parts do
		if part.kind == "separator" then
			table.insert(
				tray,
				ui.div {
					aria_hidden = true,
					shrink = 0,
					my = "$horizon.menu.separator",
					mx = "$horizon.space.10",
					h = 1,
					bg = "$horizon.gradient.groove.top",
				}
			)
		elseif part.kind == "label" then
			table.insert(
				tray,
				control.text {
					string.upper(part.label),
					literal = true,
					role = "heading",
					label = part.label,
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
		else
			local i = part.index
			local row = rows[i]
			local ink = if row.danger then "$horizon.color.danger_fg" else "$horizon.color.fg"
			local cells: { [any]: any } = {
				role = if row.lead == "check"
					then "menuitemcheckbox"
					elseif row.lead == "radio" then "menuitemradio"
					else "menuitem",
				label = row.label,
				id = `menu-row-{row.key}`,
				checked = row.on,
				disabled = row.disabled or nil,
				h = "$horizon.size.list_row",
				px = "$horizon.space.10",
				gap = "$horizon.space.8",
				items = "center",
				shrink = 0,
				color = ink,
				opacity = if row.disabled then control.DISABLED_OPACITY else nil,
				cursor = if row.disabled then "not_allowed" else "default",
				on_hover = function(inside: boolean)
					hover(i, inside)
				end,
				on_click = function()
					activate(i, false)
				end,
			}
			-- The lead slot. hz-literal: the web's 16 slot and 6 dot (`size-4`, `size-1.5`).
			if row.lead == "icon" then
				table.insert(
					cells,
					icons.svg(row.icon :: any, {
						size = 16,
						tint = if row.danger then "$horizon.color.danger_fg" else "$horizon.color.fg_muted",
					})
				)
			elseif row.lead == "check" then
				table.insert(
					cells,
					ui.row {
						w = 16,
						h = 16,
						shrink = 0,
						ui.show(row.on :: any, icons.svg("check", { size = 16, tint = "$horizon.color.fg" })),
					}
				)
			elseif row.lead == "radio" then
				table.insert(
					cells,
					ui.row {
						w = 16,
						h = 16,
						shrink = 0,
						items = "center",
						justify = "center",
						ui.show(
							row.on :: any,
							ui.div { w = 6, h = 6, rounded = "$radius.full", bg = "$horizon.color.fg" }
						),
					}
				)
			elseif row.lead == "blank" then
				table.insert(cells, ui.div { w = 16, h = 16, shrink = 0 })
			end
			table.insert(
				cells,
				control.text {
					row.label,
					literal = true,
					grow = 1,
					min_w = 0,
					truncate = true,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.md.size",
					line_height = "$horizon.text.md.line",
				}
			)
			if row.shortcut then
				table.insert(
					cells,
					control.text {
						row.shortcut,
						literal = true,
						aria_hidden = true,
						shrink = 0,
						pl = "$horizon.space.24",
						font = "$horizon.font.mono",
						text_size = "$horizon.text.sm.size",
						line_height = "$horizon.text.sm.line",
						color = "$horizon.color.fg_subtle",
					}
				)
			end
			if row.submenu then
				table.insert(cells, icons.svg("chevronRight", { size = 16, tint = "$horizon.color.fg_subtle" }))
			end
			if row.submenu then
				cells.w_full = true
			end
			local node = ui.row(cells)
			if row.submenu then
				local key = row.key
				local items = row.submenu
				-- The popover's own state (zgx's `build` needs a state for
				-- `open`), kept in step with `open_sub` both ways: the menu
				-- opens it, and its closing (Escape, a click outside) shuts it.
				local sub_open = ui.use_state(open_sub:peek() == key)
				ui.effect(function()
					local want = open_sub:get() == key
					if sub_open:peek() ~= want then
						sub_open:set(want)
					end
				end)
				ui.effect(function()
					if not sub_open:get() and open_sub:peek() == key then
						open_sub:set("")
					end
				end)
				node = M.popover {
					open = sub_open,
					anchor = node,
					label = row.label,
					autofocus = false,
					placement = { side = "right", align = "start", offset = control.points("$horizon.space.4") },
					build = function(): Node
						return HzMenu {
							items = items,
							panel = true,
							highlights_first = sub_focus:peek(),
							takes_focus = sub_focus:peek(),
							on_dismiss = dismiss,
							on_close_submenu = function()
								open_sub:set("")
								focus_panel()
							end,
						}
					end,
				}
			end
			table.insert(tray, node)
		end
	end
	local look = if props.panel then tray else hzDepth("tray", tray)
	return ui.column(control.contain(look, { radius = "$horizon.radius.tray", inset = pad }))
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzMenu(props)
	end,
})
