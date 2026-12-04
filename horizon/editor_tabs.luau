-- HzEditorTabs: the open-files strip above the editor (web: horizon-ui
-- `EditorTabs`, components/shell/EditorTabs.tsx; desktop `HzEditorTabs`,
-- `HzEditorTab`, `HzEditorTabsLogic`, Shell/HzEditorTabs.swift).
-- `$horizon.shell.editor_tabs.h` tall, 6 from its ends, tabs 2 apart. A tab
-- is `$horizon.shell.editor_tabs.tab` tall with the control radius, 12
-- before its file icon, 7 between icon and label, 28 after the label for
-- its trailing slot: the close button (shown on hover, on keyboard focus,
-- and at rest on the selected tab), the dirty dot (which the close button
-- replaces on hover) or the pin. The selected tab is the raised highlight
-- (web HIGHLIGHT, the keycap); the others are muted and tint on hover.
-- Preview tabs are italic.
--
--   HzEditorTabs { tabs = open_files, active = current, on_close = function(id) … end }
--
-- `tabs` is a list (or a list state, its rows keyed by `id`) of
-- `{ id, label, kind?, is_dirty?, is_pinned?, is_preview? }`; `kind` is an
-- HzFileIcon kind, from the label's extension when nil. `active` is a state
-- of the selected id (or `default_active`, else the first tab). Without
-- `on_close` nothing closes (no close buttons, no keys). With
-- `on_reorder(from, to)` (positions from 1, `to` where the tab ends up) a
-- tab can be dragged to a new place, or moved with Alt and the arrow keys
-- (zgx's `ui.each` `reorder`); the caller moves its `tabs`. `actions` (a
-- node or a list) sits after the strip, 2 apart.
--
-- Too many tabs scroll sideways, fading 20 points at a clipped end. One
-- Tab stop: Left and Right move focus between tabs (focus scrolls the tab
-- into view), Return or Space open the focused one, Delete or Backspace
-- close it (focus moves to the next tab, else the previous), ⌘W closes the
-- active tab while focus is in the strip (docs/Gaps.md).

local HzFileIcon = require("@self/file_icon")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Tab = {
	id: string,
	label: string,
	kind: string?,
	is_dirty: boolean?,
	is_pinned: boolean?,
	is_preview: boolean?,
}

export type Props = {
	tabs: any,
	active: any?,
	default_active: string?,
	on_close: ((id: string) -> ())?,
	on_reorder: ((from: number, to: number) -> ())?,
	actions: (Node | { Node })?,
}

-- Native `HzEditorTabsLogic`: the tab that takes over when `id` closes (the
-- next one, else the previous; nil when it was the last), the tab ⌘W closes
-- (the active one, when it can be closed), whether the close button shows
-- at rest (on the selected tab unless it is dirty).
local Logic = {}

function Logic.neighbour(id: string, tabs: { Tab }): string?
	for i, t in tabs do
		if t.id == id then
			local next = tabs[i + 1] or tabs[i - 1]
			return if next then next.id else nil
		end
	end
	return nil
end

function Logic.close_target(active: string?, tabs: { Tab }): string?
	for _, t in tabs do
		if t.id == active and not t.is_pinned then
			return active
		end
	end
	return nil
end

function Logic.shows_close_at_rest(tab: Tab, selected: boolean): boolean
	return not tab.is_pinned and selected and not tab.is_dirty
end

-- The trailing slot's box: 6 from the tab's end, centred.
local function slot(child: Node): Node
	return ui.row {
		absolute = true,
		-- (Insets take points: a token there isn't resolved.)
		right = control.points("$horizon.space.6"),
		top = 0,
		bottom = 0,
		items = "center",
		child,
	}
end

-- A component scope for a row built by a function (its `ui.use_state`).
local Scope = ui.component(function(p: { build: () -> Node }): Node
	return p.build()
end)

local HzEditorTabs = ui.component(function(props: Props): Node
	local tabs = props.tabs
	local function all(): { Tab }
		return control.value(tabs) or {}
	end
	local first = all()[1]
	local active = control.binding(props.active, props.default_active or (if first then first.id else ""))
	local on_close = props.on_close
	local refs: { [string]: any } = {}

	local function close(id: string, from_keyboard: boolean)
		if not on_close then
			return
		end
		local next = if from_keyboard then Logic.neighbour(id, all()) else nil
		on_close(id)
		local ref = if next then refs[next] else nil
		local el = if ref then ref:peek() else nil
		if el then
			el:focus()
		end
	end

	local function view(tab: Tab): Node
		local ref = ui.ref()
		refs[tab.id] = ref
		local hovered = ui.use_state(false)
		local focused = ui.use_state(false)
		local close_hovered = ui.use_state(false)
		local function selected(): boolean
			return active:get() == tab.id
		end
		local function lit(): boolean
			return hovered:get() or focused:get()
		end
		local kind = tab.kind or HzFileIcon.kind_from_name(tab.label)
		local slots: { Node } = {}
		local trailing: Node? = nil
		if tab.is_pinned then
			trailing = slot(ui.row {
				w = "$horizon.shell.editor_tabs.slot",
				h = "$horizon.shell.editor_tabs.slot",
				items = "center",
				justify = "center",
				aria_hidden = true,
				-- The web's pin takes the tab's icon box (`[&_svg]:size-3.5`) less its
				-- `p-0.5` on each side.
				icons.svg("pin", {
					size = control.points("$horizon.shell.editor_tabs.icon") - 2 * control.points("$horizon.space.2"), -- hz-literal: two sides
					tint = "$horizon.color.fg_subtle",
				}),
			})
		else
			local parts: { Node } = {}
			if on_close then
				table.insert(
					parts,
					ui.show(
						function(): boolean
							return lit() or Logic.shows_close_at_rest(tab, selected())
						end,
						ui.row {
							w = "$horizon.shell.editor_tabs.slot",
							h = "$horizon.shell.editor_tabs.slot",
							items = "center",
							justify = "center",
							rounded = "$horizon.radius.chip",
							role = "button",
							label = `Close {tab.label}`,
							bg = function(): string
								-- (Fully transparent at rest: the tab shows.)
								return if close_hovered:get() then "$horizon.color.hover_2" else "transparent"
							end,
							color = function(): string
								return if close_hovered:get() then "$horizon.color.fg" else "$horizon.color.fg_subtle"
							end,
							on_hover = function(inside: boolean)
								close_hovered:set(inside)
							end,
							on_click = function()
								close(tab.id, false)
							end,
							icons.svg("close", { size = "$horizon.shell.editor_tabs.close" }),
						}
					)
				)
			end
			if tab.is_dirty then
				table.insert(
					parts,
					ui.show(
						function(): boolean
							return not (on_close ~= nil and lit())
						end,
						ui.row {
							class = "hz-tab-dot-slot",
							w = "$horizon.shell.editor_tabs.slot",
							h = "$horizon.shell.editor_tabs.slot",
							items = "center",
							justify = "center",
							aria_hidden = true,
							pointer_events = "none",
							ui.div {
								class = "hz-tab-dot",
								w = "$horizon.dot",
								h = "$horizon.dot",
								rounded = "$radius.full",
								bg = "$horizon.color.fg_subtle",
							},
						}
					)
				)
			end
			-- Each in its own slot, one over the other (one shows at a time).
			for _, part in parts do
				table.insert(slots, slot(part))
			end
		end
		if trailing then
			table.insert(slots, trailing)
		end

		return ui.row {
			ref = ref,
			class = "hz-editor-tab",
			relative = true,
			shrink = 0,
			h = "$horizon.shell.editor_tabs.tab",
			pl = "$horizon.space.12",
			pr = "$horizon.shell.editor_tabs.pr",
			gap = "$horizon.shell.editor_tabs.gap",
			items = "center",
			rounded = "$horizon.radius.control",
			role = "tab",
			selected = selected,
			label = if tab.is_dirty then `{tab.label}, unsaved changes` else tab.label,
			focusable = true,
			focus = control.ring,
			bg = function(): string
				-- (Fully transparent at rest and when selected: the
				-- highlight below, or the strip, shows.)
				return if hovered:get() and not selected() then "$horizon.color.hover_2" else "transparent"
			end,
			color = function(): string
				return if selected() or hovered:get() then "$horizon.color.fg" else "$horizon.color.fg_muted"
			end,
			on_hover = function(inside: boolean)
				hovered:set(inside)
			end,
			on_focus = function()
				focused:set(true)
			end,
			on_blur = function()
				focused:set(false)
			end,
			on_click = function()
				active:set(tab.id)
			end,
			on_key = function(e): boolean
				if e.key == "Enter" or e.key == " " then
					active:set(tab.id)
					return true
				elseif (e.key == "Delete" or e.key == "Backspace") and on_close and not tab.is_pinned then
					close(tab.id, true)
					return true
				end
				return false
			end,
			-- The raised highlight under the selected tab.
			ui.show(
				selected,
				ui.div(hzDepth("key", {
					absolute = true,
					left = 0,
					top = 0,
					right = 0,
					bottom = 0,
					rounded = "$horizon.radius.control",
					pointer_events = "none",
					aria_hidden = true,
				}))
			),
			HzFileIcon { kind = kind :: any, size = control.points("$horizon.shell.editor_tabs.icon") },
			control.text {
				tab.label,
				literal = true,
				truncate = true,
				italic = tab.is_preview == true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.base.size",
				line_height = "$horizon.text.base.line",
			},
			table.unpack(slots),
		}
	end
	-- Each tab in a component of its own: its hover and focus are its state.
	local function build(tab: Tab): Node
		return Scope {
			build = function(): Node
				return view(tab)
			end,
		}
	end

	local fade = control.points("$horizon.shell.editor_tabs.fade")
	local strip = ui.scroll_x {
		grow = 1,
		min_w = 0,
		h = "$horizon.shell.editor_tabs.tab",
		fade_x = { fade, fade },
		fade_overflow = true,
		ui.row {
			role = "tablist",
			label = "Open files",
			gap = "$horizon.space.2",
			items = "center",
			focus_group = "horizontal",
			on_key = function(e): boolean
				if e.key == "w" and (e.cmd or e.meta) and on_close then
					local target = Logic.close_target(active:peek(), all())
					if target then
						close(target, true)
						return true
					end
				end
				return false
			end,
			ui.each(tabs, build, {
				key = function(t: Tab): string
					return t.id
				end,
				reorder = props.on_reorder,
				item_label = function(t: Tab): string
					return t.label
				end,
			}),
		},
	}

	local bar: { [any]: any } = {
		h = "$horizon.shell.editor_tabs.h",
		w_full = true,
		shrink = 0,
		px = "$horizon.space.6",
		gap = "$horizon.space.4",
		items = "center",
		strip,
	}
	local actions = props.actions
	if actions then
		local list = if type(actions) == "table" then actions :: { Node } else { actions :: Node }
		local p: { [any]: any } = { shrink = 0, gap = "$horizon.space.2", items = "center" }
		for _, a in list do
			table.insert(p, a)
		end
		table.insert(bar, ui.row(p))
	end
	return ui.row(bar)
end)

return setmetatable({ Logic = Logic }, {
	__call = function(_, props: Props): Node
		return HzEditorTabs(props)
	end,
})
