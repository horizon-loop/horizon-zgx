-- HzSidebar: app navigation (desktop `HzSidebar`, Components/Navigation/
-- HzSidebar.swift; web: horizon-ui `Sidebar`, components/overlays/
-- Sidebar.tsx). A 48 tall header (the `header` slot and a collapse button),
-- sections of list-row tall rows (icon, label, badge, a disclosure chevron)
-- with a raised highlight under the hovered row and the active row on
-- `selected`, and a `footer` slot under a hairline; panel colour, a hairline
-- on the right, 240 wide. `collapsed` makes it a 48 wide icons-only rail with
-- tooltips (rows without icons and nested rows leave it; section titles
-- become grooves).
--
-- Keyboard: Up/Down, Home/End move focus between the visible rows (one Tab
-- stop); Return/Space activate (select a row, or open/close one with
-- children); Right opens a row with children, Left closes it or moves to its
-- parent.
--
--   HzSidebar { sections = HzSidebar.defaults, selection = page,
--     header = function(collapsed) … end, footer = function(collapsed) … end }

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")
local HzIconButton = require("@self/icon_button")
local HzKbd = require("@self/kbd")
local HzTooltip = require("@self/tooltip")

-- What sits at a row's right end: a short text (a count) or a shortcut
-- drawn as keycaps (native `HzSidebarBadge`).
export type Badge = { text: string } | { shortcut: { string } }

-- One row (native `HzSidebarItem`). Rows with `children` open and close
-- instead of being selected.
export type Item = {
	id: string,
	label: string,
	icon: icons.Name?,
	badge: Badge?,
	children: { Item }?,
	default_open: boolean?,
}

-- A group of rows with an optional caps title (native `HzSidebarSection`).
export type Section = { id: string, title: string?, items: { Item } }

export type Props = {
	sections: { Section }?,
	-- The active row's id: a state the sidebar reads and writes, or a plain
	-- value (it keeps its own, starting there).
	selection: any,
	-- Icons-only rail: a state, or a plain boolean (it keeps its own).
	collapsed: any,
	-- Pins the hover highlight on a row (static mocks, stories).
	highlighted: string?,
	-- The slots, told whether the sidebar is collapsed.
	header: ((collapsed: boolean) -> Node)?,
	footer: ((collapsed: boolean) -> Node)?,
	id: string?,
}

-- The web's default sections: New chat and Search, then Workspace and Recents.
local DEFAULTS: { Section } = {
	{
		id = "top",
		items = {
			{ id = "new-chat", label = "New chat", icon = "plus" },
			{ id = "search", label = "Search", icon = "search", badge = { shortcut = { "⌘", "K" } } },
		},
	},
	{
		id = "workspace",
		title = "Workspace",
		items = {
			{ id = "agents", label = "Agents", icon = "bot" },
			{ id = "runs", label = "Runs", icon = "play" },
			{ id = "datasets", label = "Datasets", icon = "database" },
			{ id = "evals", label = "Evals", icon = "test" },
		},
	},
	{
		id = "recents",
		title = "Recents",
		items = {
			{ id = "chat-flaky", label = "Fix flaky checkout test" },
			{ id = "chat-retry", label = "Explain retry backoff" },
			{ id = "chat-migration", label = "Draft schema migration plan" },
			{ id = "chat-cache", label = "Review cache invalidation" },
			{ id = "chat-query", label = "Profile a slow query" },
			{ id = "chat-release", label = "Summarize release notes" },
		},
	},
}

-- A row as the sections' rows list it: the item, how deep, and its parent.
-- (`rail`: built for the rail; a row is built again as the sidebar collapses
-- or expands, so its tooltip, which takes no function, follows.)
type Entry = { id: string, item: Item, depth: number, parent: string?, rail: boolean }

-- One sidebar per glide id: the raised highlight glides between a sidebar's
-- own rows only.
local made = 0

local function text(s: string, step: string, props: { [string]: any }?): Node
	local t: { [any]: any } = {
		s,
		literal = true,
		font = "$horizon.font.sans",
		text_size = `$horizon.text.{step}.size`,
		line_height = `$horizon.text.{step}.line`,
	}
	for k, v in props or {} do
		t[k] = v
	end
	return control.text(t)
end

local function badge(b: Badge): Node
	local keys = (b :: any).shortcut
	if keys then
		return HzKbd { keys = keys }
	end
	return text((b :: any).text, "xs", { color = "$horizon.color.fg_subtle", shrink = 0 })
end

local HzSidebar = ui.component(function(props: Props): Node
	local sections = props.sections or DEFAULTS
	local selection = control.binding(props.selection, nil)
	local collapsed = control.binding(props.collapsed, false)
	local opened: { [string]: boolean } = {}
	for _, s in sections do
		for _, it in s.items do
			if it.default_open then
				opened[it.id] = true
			end
		end
	end
	local open = ui.use_state(opened)
	local hovered = ui.use_state(nil :: string?)
	-- Rows by id, to move focus to a parent (Left).
	local refs: { [string]: any } = {}
	made += 1
	local glide = `horizon.sidebar.{made}`

	local function is_open(id: string): boolean
		return open:get()[id] == true
	end
	local function set_open(id: string, on: boolean)
		local next = table.clone(open:peek())
		next[id] = if on then true else nil
		open:set(next)
	end
	local function activate(it: Item)
		if it.children and #it.children > 0 and not collapsed:peek() then
			set_open(it.id, not (open:peek()[it.id] == true))
		else
			selection:set(it.id)
		end
	end

	local function row(e: Entry): Node
		local it = e.item
		local kids = it.children ~= nil and #it.children > 0
		local ref = ui.ref()
		refs[it.id] = ref
		local function active(): boolean
			return selection:get() == it.id
		end
		local function lit(): boolean
			return (props.highlighted or hovered:get()) == it.id
		end
		local function rail(): boolean
			return collapsed:get()
		end
		local function opened_now(): boolean
			return kids and not rail() and is_open(it.id)
		end
		local node: { [any]: any } = {
			ref = ref,
			role = "button",
			label = it.label,
			selected = active,
			expanded = if kids then opened_now else nil,
			focusable = true,
			cursor = "pointer",
			relative = true,
			w_full = true,
			h = "$horizon.size.list_row",
			shrink = 0,
			items = "center",
			gap = "$horizon.space.10",
			rounded = "$horizon.radius.key",
			justify = function(): string
				return if rail() then "center" else "start"
			end,
			pl = function(): string
				return if rail() then "$horizon.space.0"
					elseif e.depth > 0 then "$horizon.space.32"
					else "$horizon.space.10"
			end,
			pr = function(): string
				return if rail() then "$horizon.space.0" else "$horizon.space.10"
			end,
			bg = function(): string
				return if active() then "$horizon.color.selected" else "transparent"
			end,
			color = function(): string
				return if active() or lit() then "$horizon.color.fg" else "$horizon.color.fg_muted"
			end,
			focus = control.ring,
			on_hover = function(inside: boolean)
				if inside then
					hovered:set(it.id)
				elseif hovered:peek() == it.id then
					hovered:set(nil)
				end
			end,
			on_click = function()
				activate(it)
			end,
			on_key = function(k): boolean
				-- Space activates as Return does (a plain focusable row takes
				-- only Return as a click).
				if k.key == " " then
					activate(it)
					return true
				end
				if rail() then
					return false
				end
				if k.key == "ArrowRight" and kids then
					set_open(it.id, true)
					return true
				elseif k.key == "ArrowLeft" then
					if kids and open:peek()[it.id] then
						set_open(it.id, false)
						return true
					elseif e.parent then
						local el = refs[e.parent] and refs[e.parent]:peek()
						if el then
							el:focus()
						end
						return true
					end
				end
				return false
			end,
			-- The raised highlight under the hovered row (web `useGlide`, native
			-- `hzRaisedHighlight`): one per sidebar, gliding between rows.
			ui.show(
				function(): boolean
					return lit() and not active()
				end,
				ui.div(hzDepth("key", {
					absolute = true,
					left = 0,
					top = 0,
					right = 0,
					bottom = 0,
					rounded = "$horizon.radius.key",
					pointer_events = "none",
					aria_hidden = true,
					class = "hz-sidebar-highlight",
					layout_id = if ui.prefers.reduced_motion:peek() then nil else glide,
				}))
			),
		}
		-- The rail's rows: an HzTooltip to the right (native `.trailing`).
		if e.rail then
			for k, v in HzTooltip.props(it.label, { side = "right" }) do
				node[k] = v
			end
		end
		if it.icon then
			table.insert(node, icons.svg(it.icon, { aria_hidden = true }))
		end
		local rest: { Node } = {
			text(it.label, "base", {
				grow = 1,
				min_w = 0,
				truncate = true,
				weight = function(): string
					return if active() then "$horizon.weight.medium" else "$horizon.weight.regular"
				end,
			}),
		}
		if it.badge then
			table.insert(rest, badge(it.badge))
		end
		if kids then
			table.insert(
				rest,
				icons.svg("chevronRight", {
					-- hz-literal: the web's `!size-3.5` chevron (a literal box there too).
					size = 14,
					tint = "$horizon.color.fg_subtle",
					aria_hidden = true,
					rotate = function(): number
						-- hz-literal: a quarter turn, the web's `rotate-90`.
						return if opened_now() then 90 else 0
					end,
				})
			)
		end
		-- Label, badge and chevron leave the rail.
		local wide: { [any]: any } = { grow = 1, min_w = 0, items = "center", gap = "$horizon.space.10" }
		for _, n in rest do
			table.insert(wide, n)
		end
		table.insert(
			node,
			ui.show(function(): boolean
				return not rail()
			end, ui.row(wide))
		)
		return ui.row(node)
	end

	-- A section's visible rows, open children included, in focus order.
	local function entries(s: Section): any
		return ui.computed(function(): { Entry }
			local out: { Entry } = {}
			local narrow = collapsed:get()
			local function walk(items: { Item }, depth: number, parent: string?)
				for _, it in items do
					if not narrow or (it.icon ~= nil and depth == 0) then
						table.insert(out, { id = it.id, item = it, depth = depth, parent = parent, rail = narrow })
						if not narrow and it.children and is_open(it.id) then
							walk(it.children, depth + 1, it.id)
						end
					end
				end
			end
			walk(s.items, 0, nil)
			return out
		end)
	end

	local nav: { [any]: any } = {
		role = "group",
		label = "Sidebar",
		focus_group = "vertical",
		w_full = true,
		gap = "$horizon.space.4",
		px = "$horizon.space.8",
		pb = "$horizon.space.8",
	}
	for _, s in sections do
		local list = entries(s)
		local group: { [any]: any } = {
			w_full = true,
			gap = "$horizon.space.2",
			hidden = function(): boolean
				return #list:get() == 0
			end,
		}
		if s.title then
			local title = s.title :: string
			table.insert(
				group,
				ui.switch(function(): string
					return if collapsed:get() then "rail" else "wide"
				end, {
					rail = function(): Node
						return ui.div {
							mx = "$horizon.space.8",
							my = "$horizon.sidebar.groove_my",
							h = 1, -- hz-literal: the web's `h-px` hairline groove
							bg = "$horizon.gradient.groove.top",
							aria_hidden = true,
						}
					end,
					wide = function(): Node
						return ui.row {
							px = "$horizon.space.10",
							pt = "$horizon.space.12",
							pb = "$horizon.space.4",
							role = "heading",
							heading = 3, -- hz-literal: a heading level (web h3)
							label = title,
							text(string.upper(title), "xs", {
								font = "$horizon.font.mono",
								letter_spacing = "$horizon.text.xs.caps",
								weight = "$horizon.weight.caps",
								color = "$horizon.color.fg_subtle",
								truncate = true,
							}),
						}
					end,
				})
			)
		end
		table.insert(
			group,
			ui.each(list, row, {
				key = function(e: Entry): string
					return if e.rail then `{e.id}:rail` else e.id
				end,
				gap = "$horizon.space.2",
				direction = "column",
				w_full = true,
			})
		)
		table.insert(nav, ui.column(group))
	end

	local function slot(f: ((boolean) -> Node)?, rail: boolean): Node?
		return if f then f(rail) else nil
	end
	local function button(rail: boolean): Node
		return HzIconButton {
			icon = "panelLeft",
			size = "sm",
			label = if rail then "Expand sidebar" else "Collapse sidebar",
			action = function()
				collapsed:set(not collapsed:peek())
			end,
		}
	end
	local header = ui.switch(function(): string
		return if collapsed:get() then "rail" else "wide"
	end, {
		rail = function(): Node
			return ui.column {
				w_full = true,
				h = "$horizon.sidebar.header",
				shrink = 0,
				items = "center",
				justify = "center",
				gap = "$horizon.space.4",
				button(true),
				slot(props.header, true),
			}
		end,
		wide = function(): Node
			return ui.row {
				w_full = true,
				h = "$horizon.sidebar.header",
				shrink = 0,
				items = "center",
				gap = "$horizon.space.4",
				px = "$horizon.space.8",
				ui.row { grow = 1, min_w = 0, items = "center", slot(props.header, false) },
				button(false),
			}
		end,
	})
	local footer = ui.switch(function(): string
		return if collapsed:get() then "rail" else "wide"
	end, {
		rail = function(): Node
			return ui.row { w_full = true, justify = "center", slot(props.footer, true) }
		end,
		wide = function(): Node
			return ui.row { w_full = true, min_w = 0, slot(props.footer, false) }
		end,
	})

	return ui.column {
		id = props.id,
		role = "group",
		relative = true,
		h_full = true,
		shrink = 0,
		overflow = "hidden",
		w = function(): string
			return if collapsed:get() then "$horizon.sidebar.rail" else "$horizon.sidebar.w"
		end,
		bg = hzDepth.glass_fill("$horizon.color.panel", "$horizon.glass.pane"),
		header,
		ui.scroll { grow = 1, min_h = 0, w_full = true, ui.column(nav) },
		ui.row {
			relative = true,
			w_full = true,
			shrink = 0,
			p = "$horizon.space.8",
			ui.div {
				absolute = true,
				left = 0,
				right = 0,
				top = 0,
				h = 1, -- hz-literal: the web's `hz-hairline-t`, a 1px line
				bg = "$horizon.color.line",
			},
			footer,
		},
		-- The hairline on the right (web `hz-hairline-r`).
		ui.div {
			absolute = true,
			top = 0,
			bottom = 0,
			right = 0,
			w = 1, -- hz-literal: a 1px hairline
			bg = "$horizon.color.line",
		},
	}
end)

return setmetatable({ defaults = DEFAULTS }, {
	__call = function(_, props: Props): Node
		return HzSidebar(props)
	end,
})
