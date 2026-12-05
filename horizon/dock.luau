-- HzDockBar and HzDockPanel: the tool-window launcher stripe and the
-- floating tool-window panel (web: horizon-ui `DockBar`, `DockPanel`,
-- components/shell/DockBar.tsx, DockPanel.tsx; desktop `HzDockBar`,
-- `HzDockBarItem`, `HzDockPanel`, `HzDockPanelTab`, Shell/HzDock.swift).
--
--   HzDockBar { side = "left", top = { { id = "files", label = "Files", icon = "folderTree" } },
--       bottom = { { id = "issues", label = "Issues", icon = "warning", badge = 3 } },
--       pressed = open_ids, on_press = function(id, next) … end }
--   HzDockPanel { title = "Console", tabs = { { id = "out", label = "Output" } }, on_hide = hide, content }
--
-- The bar: `$horizon.shell.dock.w` wide, 32-point buttons 4 apart from 4
-- below its top, `top` items first and `bottom` items at its end. The open
-- (pressed) items are the raised highlight (web HIGHLIGHT, the keycap; the
-- hover tint over it while hovered); the rest are muted icons that tint on
-- hover. A badge is the count bubble at the button's top right. One Tab
-- stop; Up and Down move between the buttons; each has its label as a
-- tooltip toward the content. Uncontrolled it keeps one active item
-- (`default_active`); `active` (a state of an id, nil for none) controls
-- that: clicking the active item closes it. `pressed` (a list of ids, or a
-- state or function of one: several open at once) hands every click to
-- `on_press(id, next)`, `next` whether it should now be pressed;
-- `on_press` hears every click either way.
--
-- The panel: a `$horizon.shell.dock_panel.header` header (the title sm
-- semibold 14 from its start, `actions` and a Hide button 8 from its end, 4
-- apart), optional underline tabs (HzTabs), and a scrolling body (its
-- children). `scrolls = false` makes the body a plain column its children
-- fill (`grow`, `h_full`): for content that scrolls itself (a chat thread,
-- a terminal), as the web's `h-full` children fill its body; a zgx scroll
-- view's content is only as tall as its children make it. On its own it is
-- a panel-coloured card (elevation 1, card radius); inside an HzAppFrame
-- slot it renders flush and the slot owns that chrome. Hide calls
-- `on_hide` and, in a frame, collapses the slot.

local HzCounter = require("@self/counter")
local HzIconButton = require("@self/icon_button")
local HzTabs = require("@self/tabs").HzTabs
local HzTooltip = require("@self/tooltip")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Side = "left" | "right"

export type Item = {
	id: string,
	label: string,
	icon: icons.Name,
	badge: number?,
	is_disabled: boolean?,
}

export type BarProps = {
	side: Side?,
	top: { Item },
	bottom: { Item }?,
	active: any?,
	default_active: string?,
	pressed: any?,
	on_press: ((id: string, next: boolean) -> ())?,
}

export type Tab = { id: string, label: string, count: number? }

export type PanelProps = {
	title: string,
	tabs: { Tab }?,
	active_tab: any?,
	default_active_tab: string?,
	actions: (Node | { Node })?,
	on_hide: (() -> ())?,
	scrolls: boolean?,
	[number]: Node,
	children: { Node }?,
}

-- What an HzAppFrame slot tells the panel in it (web FramePanelContext,
-- desktop `hzFramePanel`): `{ hide }`; the slot owns the panel's chrome.
local FRAME = "horizon.frame.panel"

-- The web's demo stripes (fixtures.ts DEMO_STRIPE_LEFT / _RIGHT; native
-- `HzDockBarItem.demoLeft` / `demoRight`), with their counts.
local DEMO = {
	left = {
		top = {
			{ id = "files", label = "Files", icon = "folderTree" },
			{ id = "history", label = "History", icon = "gitCommit" },
			{ id = "outline", label = "Outline", icon = "tree" },
		},
		bottom = {
			{ id = "console", label = "Console", icon = "terminal" },
			-- hz-literal: the demo's issue count, a count.
			{ id = "issues", label = "Issues", icon = "warning", badge = 3 },
		},
	},
	right = {
		top = {
			{ id = "apollo", label = "Apollo", icon = "sparkles" },
			{ id = "database", label = "Database", icon = "database" },
			{ id = "build", label = "Build", icon = "build" },
		},
		-- hz-literal: the demo's notification count, a count.
		bottom = { { id = "notifications", label = "Notifications", icon = "bell", badge = 2 } },
	},
} :: { [Side]: { top: { Item }, bottom: { Item } } }

-- A component scope for a button built by a function (its `ui.use_state`).
local Scope = ui.component(function(p: { build: () -> Node }): Node
	return p.build()
end)

local function contains(list: any, id: string): boolean
	for _, v in list or {} do
		if v == id then
			return true
		end
	end
	return false
end

local HzDockBar = ui.component(function(props: BarProps): Node
	local side: Side = props.side or "left"
	local pressed = props.pressed
	local active = if control.is_state(props.active) then props.active else ui.use_state(props.default_active or "")
	local function is_on(id: string): boolean
		if pressed ~= nil then
			return contains(control.value(pressed), id)
		end
		return active:get() == id
	end
	local function click(id: string)
		local on = if pressed ~= nil then contains(control.value(pressed), id) else active:peek() == id
		if pressed == nil then
			if on then
				active:set(if control.is_state(props.active) then nil else "")
			else
				active:set(id)
			end
		end
		if props.on_press then
			props.on_press(id, not on)
		end
	end

	local function button(item: Item): Node
		return Scope {
			build = function(): Node
				local hovered = ui.use_state(false)
				local disabled = item.is_disabled == true
				local function on(): boolean
					return is_on(item.id)
				end
				local p: { [any]: any } = {
					w = "$horizon.shell.dock.button",
					h = "$horizon.shell.dock.button",
					shrink = 0,
					relative = true,
					items = "center",
					justify = "center",
					rounded = "$horizon.radius.field",
					role = "button",
					label = if item.badge ~= nil then `{item.label}, {item.badge}` else item.label,
					selected = on,
					focusable = not disabled,
					disabled = disabled,
					focus = control.ring,
					opacity = if disabled then control.DISABLED_OPACITY else 1,
					color = function(): string
						return if on() or (hovered:get() and not disabled)
							then "$horizon.color.fg"
							else "$horizon.color.fg_muted"
					end,
					on_hover = function(inside: boolean)
						hovered:set(inside)
					end,
					on_click = function()
						if not disabled then
							click(item.id)
						end
					end,
					on_key = function(e): boolean
						if (e.key == "Enter" or e.key == " ") and not disabled then
							click(item.id)
							return true
						end
						return false
					end,
					-- The raised highlight while open.
					ui.show(
						on,
						ui.div(hzDepth("key", {
							absolute = true,
							left = 0,
							top = 0,
							right = 0,
							bottom = 0,
							rounded = "$horizon.radius.field",
							pointer_events = "none",
							aria_hidden = true,
						}))
					),
					-- The hover tint, over the highlight too (web `hover:bg-hz-hover`,
					-- `hover:bg-hz-key-hover`).
					ui.show(
						function(): boolean
							return hovered:get() and not disabled
						end,
						ui.div {
							absolute = true,
							left = 0,
							top = 0,
							right = 0,
							bottom = 0,
							rounded = "$horizon.radius.field",
							bg = "$horizon.color.hover",
							pointer_events = "none",
							aria_hidden = true,
						}
					),
					icons.svg(item.icon, { size = "$horizon.shell.dock.icon" }),
				}
				if item.badge ~= nil then
					local offset = -control.points("$horizon.shell.counter.dock_offset")
					table.insert(
						p,
						ui.div {
							absolute = true,
							top = offset,
							right = offset,
							HzCounter.render({ count = item.badge }, { small = true, hidden = true }),
						}
					)
				end
				for k, v in HzTooltip.props(item.label, { side = if side == "left" then "right" else "left" }) do
					p[k] = v
				end
				return ui.row(p)
			end,
		}
	end

	local column: { [any]: any } = {
		grow = 1,
		min_h = 0,
		gap = "$horizon.space.4",
		items = "center",
		role = "toolbar",
		label = if side == "left" then "Left tool window buttons" else "Right tool window buttons",
		focus_group = "vertical",
	}
	for _, item in props.top do
		table.insert(column, button(item))
	end
	table.insert(column, ui.div { grow = 1 })
	for _, item in props.bottom or {} do
		table.insert(column, button(item))
	end
	return ui.column {
		w = "$horizon.shell.dock.w",
		shrink = 0,
		py = "$horizon.space.4",
		role = "group",
		label = if side == "left" then "Left tool windows" else "Right tool windows",
		ui.column(column),
	}
end)

local function nodes(v: (Node | { Node })?): { Node }
	if v == nil then
		return {}
	elseif type(v) == "table" then
		return v :: { Node }
	end
	return { v :: Node }
end

local HzDockPanel = ui.component(function(props: PanelProps): Node
	local frame = ui.use_context(FRAME, nil)
	local tabs = props.tabs or {}
	local first = tabs[1]
	local tab = control.binding(props.active_tab, props.default_active_tab or (if first then first.id else ""))

	local header: { [any]: any } = {
		h = "$horizon.shell.dock_panel.header",
		shrink = 0,
		pl = "$horizon.shell.dock_panel.pl",
		pr = "$horizon.space.8",
		gap = "$horizon.space.4",
		items = "center",
		control.text {
			props.title,
			literal = true,
			truncate = true,
			role = "heading",
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			weight = "$horizon.weight.semibold",
			color = "$horizon.color.fg",
		},
		ui.div { grow = 1 },
	}
	for _, a in nodes(props.actions) do
		table.insert(header, a)
	end
	table.insert(
		header,
		HzIconButton {
			icon = "minus",
			label = "Hide",
			size = "sm",
			action = function()
				if props.on_hide then
					props.on_hide()
				end
				if frame then
					frame.hide()
				end
			end,
		}
	)

	local panel: { [any]: any } = {
		grow = 1,
		min_w = 0,
		min_h = 0,
		role = "group",
		label = props.title,
		ui.row(header),
	}
	if #tabs > 0 then
		local items = {}
		for _, t in tabs do
			table.insert(items, { value = t.id, label = t.label, count = t.count })
		end
		table.insert(
			panel,
			HzTabs {
				items = items,
				selection = tab,
				variant = "underline",
				size = "sm",
				label = `{props.title} views`,
				list_inset = "$horizon.space.10",
			}
		)
	end
	local body: { [any]: any } = {
		grow = 1,
		min_h = 0,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.base.size",
		line_height = "$horizon.text.base.line",
		color = "$horizon.color.fg",
	}
	for _, child in props.children or {} do
		table.insert(body, child)
	end
	if props.scrolls == false then
		body.w_full = true
		table.insert(panel, ui.column(body))
	else
		table.insert(panel, ui.scroll(body))
	end
	if frame == nil then
		panel.overflow = "hidden"
		panel.rounded = "$horizon.radius.card"
		panel.bg = hzDepth.glass_fill("$horizon.color.panel", "$horizon.glass.pane")
		panel.shadow = "$horizon.shadow.elevation1"
		panel.inset_shadow = "$horizon.inset.elevation1"
	end
	return ui.column(panel)
end)

return {
	HzDockBar = HzDockBar,
	HzDockPanel = HzDockPanel,
	DEMO = DEMO,
	FRAME = FRAME,
}
