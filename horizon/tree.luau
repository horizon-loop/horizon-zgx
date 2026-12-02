-- HzTree: a file and project tree (desktop `HzTree` and `HzTreeKeyboard`,
-- Components/Data/HzTree.swift; web: horizon-ui `Tree`,
-- components/data/Tree.tsx). Rows `size.row` tall, indented 12 + 16 per
-- level: a chevron for a group, the file icon (`shows_icons = false` leaves
-- the slot out), the label in its VCS colour (deleted struck through,
-- ignored subtle; `label_matches` spans semibold, underlined in the success
-- colour), meta and a small neutral badge at the end; indent guides under
-- open groups; a raised highlight under the hovered row; the selection in
-- `selected`, or `selected_inactive` with `focused = false`.
--
-- Keyboard (selection follows focus): Up/Down, Home/End; Right opens a
-- group or enters an open one; Left closes it or goes to the parent;
-- Return activates; Space selects; typing jumps to a matching label (a
-- word builds while keys come within 0.7 s; a repeated letter cycles).
--
--   HzTree { nodes = project, expanded = open, selected = file, on_activate = open_file }
--
-- The visible rows are a keyed `ui.each` (`key = node.id`): opening or
-- closing a group inserts or removes its rows in place, the others keep
-- their element.

local control = require("@self/control")
local icons = require("@self/icons")
local roving = require("@self/roving")
local HzFileIcon = require("@self/file_icon")
local HzBadge = require("@self/badge")

export type Status = "none" | "modified" | "added" | "deleted" | "conflict" | "ignored"

export type Node = {
	id: string,
	label: string,
	-- HzFileIcon's kind (default "file"); an open "folder" draws "folder-open".
	kind: string?,
	-- An icon of horizon's own instead of the file icon.
	icon: icons.Name?,
	-- Non-empty makes it a group.
	children: { Node }?,
	status: Status?,
	meta: string?,
	badge: string?,
	disabled: boolean?,
	-- Character spans of the label to emphasise (a search hit): each
	-- `{ first, last }`, 1-based and inclusive, as `string.sub` takes them.
	label_matches: { { number } }?,
}

export type Props = {
	nodes: any,
	-- The open groups: a state of a set (`{ [id] = true }`) the tree reads
	-- and writes, or a plain set (or list of ids) it starts from (as
	-- `default_expanded`).
	expanded: any?,
	default_expanded: any?,
	-- The selected id: a state, or a plain value (as `default_selected`).
	selected: any?,
	default_selected: string?,
	-- false shows the inactive selection colour (default true).
	focused: any?,
	indent_guides: boolean?,
	shows_icons: boolean?,
	-- Pins the hover highlight on a row (static mocks and screenshots).
	highlighted: any?,
	-- The tree's accessible name (web `aria-label`).
	label: string?,
	on_activate: ((node: Node) -> ())?,
	id: string?,
}

-- One visible row, top to bottom (native `HzTreeKeyboard.Row`), with what
-- its row draws.
export type Row = {
	id: string,
	label: string,
	parent: string?,
	depth: number,
	has_children: boolean,
	is_open: boolean,
	is_disabled: boolean,
	-- A top-level entry after the first (the web's `gap-px` above it).
	gap: boolean,
	kind: string?,
	icon: string?,
	status: Status?,
	meta: string?,
	badge: string?,
	matches: { { number } }?,
}

-- What a key does (native `HzTreeKeyboard.Effect`): `select`, `open`
-- (with `open`, whether to open or close), `activate`, or `none` (handled,
-- nothing changes).
export type Effect = { kind: "select" | "open" | "activate" | "none", id: string?, open: boolean? }

local RADIUS = "$horizon.radius.chip"
local COLOR: { [string]: string } = {
	none = "$horizon.color.fg",
	modified = "$horizon.color.vcs_modified",
	added = "$horizon.color.vcs_added",
	deleted = "$horizon.color.vcs_deleted",
	conflict = "$horizon.color.vcs_conflict",
	ignored = "$horizon.color.fg_subtle",
}
-- hz-literal: how long a typeahead word builds (web Tree `now - t.at > 700`,
-- native `0.7` s), a literal in both.
local TYPEAHEAD_MS = 700

local Keyboard = {}

-- The visible rows of `nodes` with the `expanded` groups (a set) open.
function Keyboard.rows(nodes: { Node }, expanded: { [string]: boolean }): { Row }
	local out: { Row } = {}
	local function walk(list: { Node }, depth: number, parent: string?)
		for i, node in list do
			local kids = node.children ~= nil and #node.children > 0
			local open = kids and not node.disabled and expanded[node.id] == true
			table.insert(out, {
				id = node.id,
				label = node.label,
				parent = parent,
				depth = depth,
				has_children = kids,
				is_open = open,
				is_disabled = node.disabled == true,
				gap = depth == 0 and i > 1,
				kind = node.kind,
				icon = node.icon,
				status = node.status,
				meta = node.meta,
				badge = node.badge,
				matches = node.label_matches,
			})
			if open then
				walk(node.children :: { Node }, depth + 1, node.id)
			end
		end
	end
	walk(nodes, 0, nil)
	return out
end

-- The effect of `key` (a zgx key name) with `selected` the current row:
-- Up/Down move over the enabled rows (from nothing: the first), Home/End
-- jump to the ends; Right opens a closed group or enters an open one; Left
-- closes an open group or goes to the parent; Return activates; Space
-- selects the first row when nothing is selected. Nil for keys the rules
-- leave alone (typing jumps by `typeahead`).
function Keyboard.effect(key: string, rows: { Row }, selected: string?): Effect?
	local enabled: { Row } = {}
	for _, r in rows do
		if not r.is_disabled then
			table.insert(enabled, r)
		end
	end
	if #enabled == 0 then
		return nil
	end
	local cur: number? = nil
	for i, r in enabled do
		if r.id == selected then
			cur = i
		end
	end
	local function at(i: number): Effect
		return { kind = "select", id = enabled[math.clamp(i, 1, #enabled)].id }
	end
	if key == "ArrowDown" then
		return at(if cur then cur + 1 else 1)
	elseif key == "ArrowUp" then
		return at(if cur then cur - 1 else 1)
	elseif key == "Home" then
		return at(1)
	elseif key == "End" then
		return at(#enabled)
	end
	if cur == nil then
		return if key == "Enter" or key == " " then at(1) else nil
	end
	local row = enabled[cur]
	if key == "ArrowRight" then
		if row.has_children and not row.is_open then
			return { kind = "open", id = row.id, open = true }
		end
		if row.has_children then
			for i, r in rows do
				if r.id == row.id then
					local child = rows[i + 1]
					if child and not child.is_disabled then
						return { kind = "select", id = child.id }
					end
				end
			end
		end
		return { kind = "none" }
	elseif key == "ArrowLeft" then
		if row.has_children and row.is_open then
			return { kind = "open", id = row.id, open = false }
		end
		if row.parent then
			return { kind = "select", id = row.parent }
		end
		return { kind = "none" }
	elseif key == "Enter" then
		return { kind = "activate", id = row.id }
	elseif key == " " then
		return { kind = "none" }
	end
	return nil
end

-- The row typing `typed` (lowercased) jumps to: the next enabled row whose
-- label starts with it, searching after the current row for a first
-- character (so repeating it cycles) and from the current row while a word
-- builds.
function Keyboard.typeahead(typed: string, rows: { Row }, selected: string?): string?
	local enabled: { Row } = {}
	local cur: number? = nil
	for _, r in rows do
		if not r.is_disabled then
			table.insert(enabled, r)
			if r.id == selected then
				cur = #enabled
			end
		end
	end
	if cur == nil then
		return nil
	end
	local start = math.min(cur + (if utf8.len(typed) == 1 then 1 else 0), #enabled + 1)
	for n = 0, #enabled - 1 do
		local r = enabled[(start - 1 + n) % #enabled + 1]
		if string.sub(string.lower(r.label), 1, #typed) == typed then
			return r.id
		end
	end
	return nil
end

-- A set of ids from a set or a list.
local function set_of(v: any): { [string]: boolean }
	local out = {}
	for k, x in v or {} do
		if type(k) == "number" then
			out[x] = true
		elseif x then
			out[k] = true
		end
	end
	return out
end

local function find(list: { Node }, id: string): Node?
	for _, node in list do
		if node.id == id then
			return node
		end
		local hit = node.children and find(node.children, id)
		if hit then
			return hit
		end
	end
	return nil
end

local function text_props(color: string): { [any]: any }
	return {
		font = "$horizon.font.sans",
		text_size = "$horizon.text.base.size",
		line_height = "$horizon.text.base.line",
		color = color,
	}
end

-- The label in its status colour; deleted struck through, matches
-- semibold and underlined in the success colour (web `Highlight`).
local function label_of(r: Row): Node
	local color = COLOR[r.status or "none"] or COLOR.none
	local strike = r.status == "deleted"
	if not strike and not r.matches then
		local p = text_props(color)
		p[1] = r.label
		p.literal = true
		p.truncate = true
		return control.text(p)
	end
	local p = text_props(color)
	p.truncate = true
	local function run(s: string, strong: boolean)
		if s == "" then
			return
		end
		-- hz-literal: the web's match underline (`decoration-2 underline-offset-2`), literals there too.
		table.insert(p, ui.span {
			s,
			strike = strike,
			-- (A span's weight is a number: the token's, read here.)
			weight = if strong then ui.theme.get("horizon.weight.semibold") else nil,
			underline = if strong then true else nil,
			underline_color = if strong then "$horizon.color.success" else nil,
			underline_thickness = if strong then 2 else nil,
			underline_offset = if strong then 2 else nil,
		})
	end
	local at = 1
	for _, m in r.matches or {} do
		local first, last = math.max(m[1], at), math.min(m[2], #r.label) -- hz-literal: a span's second bound
		if first <= last then
			run(string.sub(r.label, at, first - 1), false)
			run(string.sub(r.label, first, last), true)
			at = last + 1
		end
	end
	run(string.sub(r.label, at), false)
	return control.rich(p)
end

local HzTree = ui.component(function(props: Props): Node
	local source = props.nodes
	local function nodes(): { Node }
		return control.value(source) or {}
	end
	local expanded = if control.is_state(props.expanded)
		then props.expanded
		else ui.use_state(set_of(props.expanded or props.default_expanded))
	local selected = control.binding(props.selected, props.default_selected)
	local hovered = ui.use_state(nil :: string?)
	local focused = ui.use_state(false)
	local keyboard = ui.use_state(false)
	local typed = ui.use_state("")
	local glide = roving.glide()
	local guides = props.indent_guides ~= false
	local shows_icons = props.shows_icons ~= false

	local rows = ui.computed(function(): { Row }
		return Keyboard.rows(nodes(), expanded:get())
	end)

	-- The typed word lasts 0.7 s past its last key: the effect owns the
	-- timer, which each key starts again; once it fires nothing runs.
	ui.effect(function()
		if typed:get() == "" then
			return
		end
		local stop = ui.after(TYPEAHEAD_MS, function()
			typed:set("")
		end)
		ui.on_cleanup(stop)
	end)

	local function toggle(id: string, open: boolean)
		local set = table.clone(expanded:peek())
		set[id] = if open then true else nil
		expanded:set(set)
	end
	local function select(id: string)
		selected:set(id)
	end
	local function activate(id: string)
		local node = find(nodes(), id)
		if node and props.on_activate then
			props.on_activate(node)
		end
	end
	local function is_focused(): boolean
		local f = control.value(props.focused)
		return f ~= false
	end

	-- Where depth `d`'s row content starts (web `INDENT_BASE + INDENT_STEP * d`).
	local base = control.points("$horizon.space.12")
	local step = control.points("$horizon.space.16")
	local function pad(depth: number): number
		return base + step * depth
	end

	local function row(item: Row, _: number, live: any): Node
		local id = item.id
		local function r(): Row
			return live:get()
		end
		local function on(): boolean
			return selected:get() == id
		end
		-- The chevron's turn (web `rotate-90` with `hz-transition`): eased on
		-- a toggle, at once as the row is built or under reduced motion.
		-- hz-literal: degrees, no size.
		local OPEN_TURN = 90
		local turn = ui.use_state(if item.is_open then OPEN_TURN else 0)
		ui.effect(function()
			local target = if r().is_open then OPEN_TURN else 0
			if turn:peek() == target then
				return
			end
			local motion = control.motion("horizon.duration.1", "horizon.ease.out")
			if not motion then
				turn:set(target)
				return
			end
			local moving = anime.animate(turn, { value = target, duration = motion.duration, ease = motion.ease })
			ui.on_cleanup(function()
				moving:cancel()
			end)
		end)

		local chevron = ui.row {
			w = "$horizon.space.16",
			h = "$horizon.space.16",
			shrink = 0,
			items = "center",
			justify = "center",
			aria_hidden = true,
			class = "hz-tree-chevron",
			on_click = function()
				local now = r()
				keyboard:set(false)
				if not now.is_disabled then
					toggle(id, not now.is_open)
				end
			end,
			-- (A double click on the chevron is two toggles, not an activation.)
			on_double_click = function() end,
			-- hz-literal: the web's chevron glyph is a literal 12 too.
			icons.svg("chevronRight", {
				size = 12,
				tint = "$horizon.color.fg_subtle",
				rotate = function(): number
					return turn:get()
				end,
			}),
		}
		local content: { [any]: any } = {
			grow = 1,
			min_w = 0,
			h_full = true,
			items = "center",
			gap = "$horizon.space.6",
			pr = "$horizon.space.8",
			ui.show(function(): boolean
				return r().has_children
			end, chevron, ui.div { w = "$horizon.space.16", h = "$horizon.space.16", shrink = 0 }),
		}
		if shows_icons then
			table.insert(
				content,
				ui.presence(function(): string
					local now = r()
					if now.icon then
						return `icon:{now.icon}`
					end
					local kind = now.kind or "file"
					return if now.is_open and kind == "folder" then "folder-open" else kind
				end, function(which: string): Node
					local named = string.match(which, "^icon:(.+)$")
					if named then
						return icons.svg(named :: any, {
							tint = COLOR[r().status or "none"] or COLOR.none,
							aria_hidden = true,
							class = "hz-tree-icon",
						})
					end
					return ui.row { shrink = 0, class = "hz-tree-icon", HzFileIcon { kind = which } }
				end)
			)
		end
		-- The label (and its end: meta, badge), built again only when what
		-- it shows changes.
		table.insert(
			content,
			ui.presence(function(): string
				local now = r()
				local spans = {}
				for _, m in now.matches or {} do
					table.insert(spans, `{m[1]}-{m[2]}`) -- hz-literal: a span's second bound
				end
				return table.concat({ now.label, now.status or "none", table.concat(spans, ","), now.meta or "", now.badge or "" }, "\0")
			end, function(): Node
				local now = r()
				local line: { [any]: any } = {
					grow = 1,
					min_w = 0,
					items = "center",
					gap = "$horizon.space.6",
					ui.row { grow = 1, min_w = 0, label_of(now) },
				}
				if now.meta then
					local p = text_props("$horizon.color.fg_subtle")
					p[1] = now.meta
					p.literal = true
					p.text_size = "$horizon.text.xs.size"
					p.line_height = "$horizon.text.xs.line"
					p.shrink = 0
					table.insert(line, control.text(p))
				end
				if now.badge then
					table.insert(line, ui.row { shrink = 0, HzBadge { text = now.badge, tone = "neutral", size = "sm" } })
				end
				return ui.row(line)
			end, { grow = 1, min_w = 0 })
		)

		local box: { [any]: any } = {
			role = "treeitem",
			label = function(): string
				local now = r()
				return if now.status and now.status ~= "none" then `{now.label} ({now.status})` else now.label
			end,
			selected = on,
			expanded = function(): boolean?
				local now = r()
				return if now.has_children then now.is_open else nil
			end,
			class = "hz-tree-row",
			relative = true,
			w_full = true,
			h = "$horizon.size.row",
			items = "center",
			rounded = RADIUS,
			opacity = function(): number
				return if r().is_disabled then control.DISABLED_OPACITY else 1
			end,
			on_hover = function(inside: boolean)
				if inside and not r().is_disabled then
					hovered:set(id)
				end
			end,
			on_click = function()
				keyboard:set(false)
				if r().is_disabled then
					return
				end
				select(id)
			end,
			on_double_click = function()
				local now = r()
				if now.is_disabled then
					return
				end
				if now.has_children then
					toggle(id, not now.is_open)
				end
				activate(id)
			end,
			ui.show(function(): boolean
				local now = r()
				return not now.is_disabled and (control.value(props.highlighted) or hovered:get()) == id
			end, roving.highlight(glide, RADIUS)),
		}
		if guides then
			-- The guides of the open groups this row is inside: a line 8 past
			-- each ancestor's indent (web `left: padLeft(depth) + 8`), the
			-- rows of a group meeting edge to edge into one.
			table.insert(
				box,
				ui.presence(function(): number
					return r().depth
				end, function(depth: number): Node
					local lines: { [any]: any } = {
						absolute = true,
						left = 0,
						top = 0,
						right = 0,
						bottom = 0,
						pointer_events = "none",
						aria_hidden = true,
					}
					for d = 0, depth - 1 do
						table.insert(lines, ui.div {
							absolute = true,
							left = pad(d) + control.points("$horizon.space.8"),
							top = 0,
							bottom = 0,
							w = 1,
							bg = "$horizon.color.line_soft",
							class = "hz-tree-guide",
						})
					end
					return ui.div(lines)
				end, { absolute = true, left = 0, top = 0, right = 0, bottom = 0, pointer_events = "none" })
			)
		end
		table.insert(
			box,
			roving.fill(on, function(): string
				return if is_focused() then "$horizon.color.selected" else "$horizon.color.selected_inactive"
			end, RADIUS)
		)
		table.insert(
			box,
			roving.ring(function(): boolean
				return on() and focused:get() and keyboard:get()
			end, RADIUS)
		)
		table.insert(box, ui.div {
			shrink = 0,
			w = function(): number
				return pad(r().depth)
			end,
		})
		table.insert(box, ui.row(content))
		return ui.column {
			w_full = true,
			ui.show(function(): boolean
				return r().gap
			end, ui.div { h = 1, w_full = true }),
			ui.row(box),
		}
	end

	local function on_key(e): boolean
		if roving.modified(e) then
			return false
		end
		local visible = rows:peek()
		local any = false
		for _, v in visible do
			if not v.is_disabled then
				any = true
			end
		end
		if not any then
			return false
		end
		keyboard:set(true)
		local current = selected:peek()
		local effect = Keyboard.effect(e.key, visible, current)
		if effect then
			if effect.kind == "select" then
				select(effect.id :: string)
			elseif effect.kind == "open" then
				toggle(effect.id :: string, effect.open == true)
			elseif effect.kind == "activate" then
				activate(effect.id :: string)
			end
			return true
		end
		local on_row = false
		for _, v in visible do
			if v.id == current and not v.is_disabled then
				on_row = true
			end
		end
		if not on_row then
			return false
		end
		local ch = string.lower(e.key)
		if utf8.len(ch) ~= 1 or string.find(ch, "^%s$") then
			return false
		end
		local word = typed:peek() .. ch
		typed:set(word)
		local hit = Keyboard.typeahead(word, visible, current)
		if hit then
			select(hit)
		end
		return true
	end

	return ui.column {
		id = props.id,
		role = "tree",
		label = props.label or "Tree",
		relative = true,
		w_full = true,
		p = "$horizon.space.6",
		focusable = true,
		on_hover = function(inside: boolean)
			if not inside then
				hovered:set(nil)
			end
		end,
		on_focus = function()
			focused:set(true)
			keyboard:set(true)
		end,
		on_blur = function()
			focused:set(false)
			keyboard:set(false)
			typed:set("")
		end,
		on_key = on_key,
		ui.each(rows, row, {
			key = function(r: Row): string
				return r.id
			end,
			w_full = true,
		}),
	}
end)

return setmetatable({ Keyboard = Keyboard }, {
	__call = function(_, props: Props): Node
		return HzTree(props)
	end,
})
