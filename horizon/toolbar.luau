-- HzToolbar, HzToolbarSeparator, HzToolbarSearch: a toolbar on a raised pill
-- tray (desktop `HzToolbar`, Components/Actions/HzToolbar.swift; web:
-- horizon-ui `Toolbar`, `ToolbarSeparator`, `ToolbarSearch`,
-- components/actions/Toolbar.tsx). Its keys (`HzKey`) default to round ghost
-- keys of the toolbar's size: the toolbar provides `horizon.toolbar = { size }`
-- to them. One Tab stop: Tab lands on the last key focused (else the first),
-- the left and right arrows (and Home, End) move between the keys.
--
--   HzToolbar { size = "sm", HzKey { icon = "pointer", label = "Select" },
--     HzToolbarSeparator {}, HzToolbarSearch { shortcut = { "⌘", "K" } } }

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")
local HzTray = require("@self/tray")
local HzGroove = require("@self/groove")
local HzKbd = require("@self/kbd")

export type Size = "sm" | "md"

export type Props = {
	size: Size?,
	-- The gap between keys: a `$horizon.space.*` token (default `space.4`).
	spacing: string?,
	-- Accessible name (default "Tools").
	label: string?,
	-- Keys and other children, and any row prop (id, …).
	[any]: any,
}

local OWN = { size = true, spacing = true, label = true, children = true }

local function HzToolbar(props: Props): Node
	local size: Size = props.size or "md"
	local tray: { [any]: any } = {
		padding = size,
		radius = "full",
		spacing = props.spacing or "$horizon.space.4",
		role = "toolbar",
		label = props.label or "Tools",
		focus_group = "horizontal",
		provide = { ["horizon.toolbar"] = { size = size } },
	}
	for k, v in props do
		if type(k) ~= "string" or not OWN[k] then
			tray[k] = v
		end
	end
	return HzTray(tray)
end

-- One-line divider between key groups: a vertical groove, 4 clear on each
-- side beyond the toolbar's gap.
local function HzToolbarSeparator(props: { [string]: any }?): Node
	return ui.row {
		mx = "$horizon.space.4",
		HzGroove { orientation = "vertical" },
	}
end

export type SearchProps = {
	placeholder: string?,
	-- Keycap glyphs shown at the end (`{ "⌘", "K" }`); none by default.
	shortcut: { string }?,
	-- Its width: a number or a token (default `$horizon.toolbar_search.w`, 230).
	width: any,
	on_open: (() -> ())?,
	disabled: boolean?,
	id: string?,
}

-- The search well pill with a shortcut keycap: clicking it (or Return or
-- Space while it has focus) runs `on_open`, a command palette's opener.
-- The key height of its toolbar (40, sm 30), `width` wide.
local HzToolbarSearch = ui.component(function(props: SearchProps): Node
	local toolbar = ui.use_context("horizon.toolbar", nil)
	local sm = toolbar ~= nil and toolbar.size == "sm"
	local placeholder = props.placeholder or "Search"
	local disabled = props.disabled == true
	local row: { [any]: any } = hzDepth("well", {
		id = props.id,
		role = "button",
		label = placeholder,
		focusable = not disabled,
		disabled = disabled,
		cursor = if disabled then nil else "pointer",
		w = props.width or "$horizon.toolbar_search.w",
		h = if sm then "$horizon.size.key_sm" else "$horizon.size.key",
		shrink = 0,
		pl = "$horizon.toolbar_search.pl",
		pr = "$horizon.space.6",
		gap = "$horizon.space.10",
		items = "center",
		rounded = "$radius.full",
		color = "$horizon.color.fg_subtle",
		opacity = if disabled then control.DISABLED_OPACITY else nil,
		focus = control.ring,
		on_click = if disabled then nil else props.on_open,
		-- Space opens it as Return does.
		on_key = function(k): boolean
			if k.key == " " and not disabled and props.on_open then
				props.on_open()
				return true
			end
			return false
		end,
		icons.svg("search", { aria_hidden = true }),
		control.text {
			placeholder,
			literal = true,
			grow = 1,
			min_w = 0,
			truncate = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.md.size",
			line_height = "$horizon.text.md.line",
		},
	})
	if props.shortcut and #props.shortcut > 0 then
		table.insert(row, HzKbd { keys = props.shortcut })
	end
	return ui.row(row)
end)

return {
	HzToolbar = ui.component(HzToolbar),
	HzToolbarSeparator = ui.component(HzToolbarSeparator),
	HzToolbarSearch = HzToolbarSearch,
}
