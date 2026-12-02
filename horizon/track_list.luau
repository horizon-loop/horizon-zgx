-- HzTrackList: a selectable list whose hover highlight is one raised keycap
-- gliding between rows (desktop `HzTrackList`,
-- Components/Data/HzTrackList.swift; web: horizon-ui `TrackList`,
-- components/data/TrackList.tsx). Rows `size.list_row` tall (`dense`:
-- `size.row`), 10 sideways, the icon (a subtle folder unless given), the
-- label (`text.md`) and description (`text.sm`, subtle) 10 apart, an
-- optional trailing note (`text.xs`, subtle) at the end, the key corner;
-- the selection is the `selected` fill. A click selects, a double click
-- activates. Keyboard (one Tab stop: the focused row, else the selected,
-- else the first): Up/Down, Home/End move (clamped, disabled rows
-- skipped), Space selects, Return selects and activates.
--
--   HzTrackList { items = projects, value = chosen, on_activate = open }
--
-- `items` is a list (or a list state written in place with `push`/`remove`/
-- `set_key`): rows are a keyed `ui.each` (`key = item.id`).

local control = require("@self/control")
local icons = require("@self/icons")
local roving = require("@self/roving")

export type Item = {
	id: string,
	label: string,
	-- Leading icon; nil shows the folder (16, subtle).
	icon: icons.Name?,
	description: string?,
	trailing: string?,
	disabled: boolean?,
}

export type Props = {
	items: any,
	-- The selected id: a state the list reads and writes, or a plain value
	-- (the list keeps its own, starting there or at `default_value`).
	value: any?,
	default_value: string?,
	dense: boolean?,
	-- The list's accessible name (native `accessibilityLabel`).
	label: string?,
	-- Pins the hover highlight on a row (static mocks and screenshots).
	highlighted: any?,
	on_activate: ((id: string) -> ())?,
	id: string?,
}

local RADIUS = "$horizon.radius.key"

local function text(s: string, size: string, color: string, extra: { [string]: any }?): Node
	local p: { [any]: any } = {
		s,
		literal = true,
		font = "$horizon.font.sans",
		text_size = `$horizon.text.{size}.size`,
		line_height = `$horizon.text.{size}.line`,
		color = color,
		truncate = true,
		min_w = 0,
	}
	for k, v in extra or {} do
		p[k] = v
	end
	return control.text(p)
end

return ui.component(function(props: Props): Node
	local items = if control.is_state(props.items) then props.items else ui.use_state(props.items or {})
	local selected = control.binding(props.value, props.default_value)
	local hovered = ui.use_state(nil :: string?)
	-- The row the keyboard is on (the roving tab stop once moved).
	local cursor = ui.use_state(nil :: string?)
	local focused = ui.use_state(false)
	local keyboard = ui.use_state(false)
	local glide = roving.glide()

	local function ids(): { string }
		local out = {}
		for _, it in items:get() do
			table.insert(out, it.id)
		end
		return out
	end
	local function is_disabled(id: string): boolean
		for _, it in items:get() do
			if it.id == id then
				return it.disabled == true
			end
		end
		return true
	end
	local function tab_stop(): string?
		return roving.tab_stop(cursor:get(), selected:get(), ids(), is_disabled)
	end
	-- The row under the highlight: pinned, else hovered, else the keyboard's.
	local function lit(): string?
		local id = control.value(props.highlighted) or hovered:get()
		if id == nil and focused:get() and keyboard:get() then
			id = tab_stop()
		end
		return if id ~= nil and not is_disabled(id) then id else nil
	end

	local function row(item: Item): Node
		local id = item.id
		local off = item.disabled == true
		local function on(): boolean
			return selected:get() == id
		end
		local parts: { string } = { item.label }
		if item.description then
			table.insert(parts, item.description)
		end
		if item.trailing then
			table.insert(parts, item.trailing)
		end
		local r: { [any]: any } = {
			role = "option",
			label = table.concat(parts, ", "),
			selected = on,
			class = "hz-track-row",
			relative = true,
			w_full = true,
			h = if props.dense then "$horizon.size.row" else "$horizon.size.list_row",
			px = "$horizon.space.10",
			gap = "$horizon.space.10",
			items = "center",
			rounded = RADIUS,
			cursor = if off then "not_allowed" else "default",
			opacity = if off then control.DISABLED_OPACITY else nil,
			on_hover = function(inside: boolean)
				if inside and not off then
					hovered:set(id)
				end
			end,
			on_click = function()
				if off then
					return
				end
				keyboard:set(false)
				cursor:set(id)
				selected:set(id)
			end,
			on_double_click = function()
				if not off and props.on_activate then
					props.on_activate(id)
				end
			end,
			ui.show(function(): boolean
				return lit() == id
			end, roving.highlight(glide, RADIUS)),
			roving.fill(on, "$horizon.color.selected", RADIUS),
			roving.ring(function(): boolean
				return focused:get() and keyboard:get() and tab_stop() == id
			end, RADIUS),
			if item.icon
				then icons.svg(item.icon, { tint = "$horizon.color.fg_subtle", aria_hidden = true })
				else icons.svg("folder", { tint = "$horizon.color.fg_subtle", aria_hidden = true }),
			text(item.label, "md", "$horizon.color.fg"),
		}
		if item.description then
			table.insert(r, text(item.description, "sm", "$horizon.color.fg_subtle", { grow = 1, basis = 0 }))
		else
			table.insert(r, ui.div { grow = 1 })
		end
		if item.trailing then
			table.insert(r, text(item.trailing, "xs", "$horizon.color.fg_subtle", { truncate = false, shrink = 0 }))
		end
		return ui.row(r)
	end

	return ui.column {
		id = props.id,
		role = "listbox",
		label = props.label or "List",
		relative = true,
		w_full = true,
		focusable = true,
		on_hover = function(inside: boolean)
			if not inside then
				hovered:set(nil)
			end
		end,
		on_focus = function()
			focused:set(true)
			-- Tab brings the ring; a click clears it as it selects.
			keyboard:set(true)
		end,
		on_blur = function()
			focused:set(false)
			keyboard:set(false)
		end,
		on_key = function(e): boolean
			if roving.modified(e) then
				return false
			end
			local key = roving.key(e.key)
			if key and key ~= "page_up" and key ~= "page_down" then
				local to = roving.target(key, tab_stop(), ids(), { is_disabled = is_disabled })
				if to == nil then
					return false
				end
				keyboard:set(true)
				cursor:set(to)
				return true
			end
			if e.key ~= "Enter" and e.key ~= " " then
				return false
			end
			local id = tab_stop()
			if id == nil then
				return false
			end
			keyboard:set(true)
			selected:set(id)
			if e.key == "Enter" and props.on_activate then
				props.on_activate(id)
			end
			return true
		end,
		ui.each(items, row, {
			key = function(item: Item): string
				return item.id
			end,
			w_full = true,
		}),
	}
end)
