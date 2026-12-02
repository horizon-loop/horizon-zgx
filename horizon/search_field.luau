-- HzSearchField: the search input, an HzField with a magnifier, a clear
-- button while filled, the `shortcut` keycaps while empty and a 14-point
-- spinner (subtle) while `loading` (web: horizon-ui `SearchField`,
-- components/inputs/SearchField.tsx; desktop HzSearchField).
--
--   local query = ui.state("query", "")
--   HzSearchField { text = query, shortcut = { "⌘", "K" } }
--   HzSearchField { on_open = open_palette, shortcut = { "⌘", "K" } }
--
-- With `on_open` and no `text` it is read-only, a button in disguise (the
-- desktop's `readOnly`): the same well and placeholder, focusable; a click
-- or Return calls `on_open("")`, a printable key `on_open(key)` (the query
-- to start from). Focus alone does nothing, so Escape stays closed.

local control = require("@self/control")
local icons = require("@self/icons")
local well = require("@self/well")
local HzField = require("@self/field")
local HzKbd = require("@self/kbd")
local HzSpinner = require("@self/spinner")

export type Props = {
	placeholder: string?,
	text: any?,
	shortcut: { string }?,
	loading: any?,
	size: control.Size?,
	on_submit: ((text: string) -> ())?,
	on_clear: (() -> ())?,
	on_open: ((query: string) -> ())?,
	validation: any?,
	disabled: any?,
}

-- hz-literal: the magnifier's edge and the spinner's (web `[&_svg]:size-4`,
-- `<Spinner size={14} />`): literals there too.
local ICON = 16
local SPIN = 14

-- What a key press on a read-only field opens it with (desktop
-- HzSearchFieldLogic.openQuery): Return "", a printable character (not a
-- space) itself; anything else, or with ⌘, Ctrl or Alt held, nothing.
local function open_query(e: KeyEvent): string?
	if e.cmd or e.ctrl or e.alt or e.meta then
		return nil
	elseif e.key == "Enter" then
		return ""
	elseif utf8.len(e.key) == 1 and e.key ~= " " and not string.find(e.key, "%c") then
		return e.key
	end
	return nil
end

-- The read-only field: a focusable well showing the placeholder.
local ReadOnly = ui.component(function(props: Props): Node
	local size: control.Size = props.size or "md"
	local focused = ui.use_state(false)
	local hovered = ui.use_state(false)
	local function is_disabled(): boolean
		return control.value(props.disabled) == true
	end
	local open = props.on_open :: (string) -> ()
	local p = well.apply({
		role = "button",
		label = props.placeholder or "Search",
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
			if not is_disabled() then
				open("")
			end
		end,
		on_key = function(e: KeyEvent): boolean
			local query = if is_disabled() then nil else open_query(e)
			if query == nil then
				return false
			end
			open(query)
			return true
		end,
		icons.svg("search", { size = ICON, tint = "$horizon.color.fg_subtle" }),
		control.text {
			props.placeholder or "Search",
			grow = 1,
			truncate = true,
			font = well.TEXT.font,
			text_size = well.TEXT.text_size,
			line_height = well.TEXT.line_height,
			color = "$horizon.color.fg_subtle",
		},
	}, {
		focused = focused,
		hovered = hovered,
		disabled = is_disabled,
		validation = well.validation(props.validation, well.context()),
	})
	if props.shortcut and #props.shortcut > 0 then
		table.insert(p, HzKbd { keys = props.shortcut })
	end
	return ui.row(p)
end)

return ui.component(function(props: Props): Node
	if props.text == nil and props.on_open then
		return ReadOnly(props)
	end
	local loading = props.loading
	local function is_loading(): boolean
		return control.value(loading) == true
	end
	local empty_trailing: Node? = nil
	if props.shortcut and #props.shortcut > 0 then
		-- The keycaps show while empty and not loading.
		empty_trailing = ui.show(function(): boolean
			return not is_loading()
		end, HzKbd { keys = props.shortcut })
	end
	local trailing: Node? = nil
	if loading ~= nil and loading ~= false then
		trailing = ui.show(is_loading, ui.row {
			color = "$horizon.color.fg_subtle",
			shrink = 0,
			HzSpinner { size = SPIN },
		})
	end
	return HzField {
		placeholder = props.placeholder or "Search",
		text = control.binding(props.text, ""),
		icon = "search",
		size = props.size,
		on_submit = props.on_submit,
		on_clear = props.on_clear,
		clearable = true,
		disabled = props.disabled,
		validation = props.validation,
		empty_trailing = empty_trailing,
		trailing = trailing,
	}
end)
