-- HzSettingsLayout: a settings window's body (desktop `HzSettingsLayout`,
-- `HzSettingsNode` and `HzSettingsTree`, Shell/HzSettingsLayout.swift; web:
-- horizon-ui `SettingsLayout`, components/shell/SettingsLayout.tsx), a
-- surface card (elevation 1, card corners, clipped):
-- - left, a `shell.settings.aside` column on `panel`: the small search
--   field 10 in, then the page tree (HzTree, no icons, no indent guides).
--   Typing filters the tree (fuzzy, matches marked) and shows every group
--   of the result open (toggles ignored meanwhile); Down moves into the
--   tree; nothing found says 'No settings match “q”'. The tree keeps its
--   own open groups, every group open at first.
-- - right, the page: a `shell.settings.header` header 24 in with the
--   breadcrumb title (lg semibold; parents muted, " › " subtle) and the
--   warning "Modified" badge 10 after it while `is_modified`; the page
--   (`content(selected_id)`, scrolling, 24 in, 8 under the header); a
--   `shell.settings.footer` footer under a hairline with Cancel (ghost),
--   Apply (secondary, enabled while modified) and OK (primary), 8 apart at
--   the trailing end, 24 in.
--
--   HzSettingsLayout { tree = pages, selected = page, is_modified = dirty, content = page_view }

local control = require("@self/control")
local hzDepth = require("@self/depth")
local HzBadge = require("@self/badge")
local HzButton = require("@self/button")
local HzFuzzy = require("@self/fuzzy")
local HzSearchField = require("@self/search_field")
local HzTree = require("@self/tree")

-- One page or group (native `HzSettingsNode`, web `SettingsNode`); `badge`
-- shows as a small neutral badge.
export type SettingsNode = {
	id: string,
	label: string,
	children: { SettingsNode }?,
	badge: string?,
}

export type Props = {
	-- A list, or a state of one.
	tree: any,
	-- The selected page's id: a state, or a plain value (as `default_selected`).
	selected: any?,
	default_selected: string?,
	-- The search text: a state the layout reads and writes (its own when not given).
	search: any?,
	-- Shows the Modified badge and enables Apply: a value, a state or a function.
	is_modified: any?,
	on_cancel: (() -> ())?,
	on_apply: (() -> ())?,
	on_ok: (() -> ())?,
	-- The page for the selected node id.
	content: ((selected_id: string) -> Node)?,
	id: string?,
}

local Tree = {}

-- The ids of every node with children, depth first (native `groupIDs`).
function Tree.group_ids(nodes: { any }): { string }
	local out: { string } = {}
	local function walk(list: { any })
		for _, node in list do
			if node.children and #node.children > 0 then
				table.insert(out, node.id)
				walk(node.children)
			end
		end
	end
	walk(nodes)
	return out
end

-- The labels from the root down to node `id` (the title's breadcrumb), nil
-- when it is not in the tree.
function Tree.path(id: string, nodes: { SettingsNode }): { string }?
	for _, node in nodes do
		if node.id == id then
			return { node.label }
		end
		local hit = node.children and Tree.path(id, node.children)
		if hit then
			table.insert(hit, 1, node.label)
			return hit
		end
	end
	return nil
end

-- A match's character spans as the byte spans HzTree's `label_matches`
-- take (`string.sub`'s): the same for ASCII labels.
local function byte_spans(label: string, ranges: { { number } }): { { number } }
	local out: { { number } } = {}
	for _, r in ranges do
		local first = utf8.offset(label, r[1]) :: number
		-- hz-literal: `[2]` is a span's last character, an index.
		local after = utf8.offset(label, r[2] + 1) :: number
		table.insert(out, { first, after - 1 })
	end
	return out
end

-- The tree's nodes (HzTree's) for `query` (trimmed): every node when it is
-- empty; otherwise those that fuzzy-match it (HzFuzzy, the web's
-- `fuzzyMatch`), have a matching descendant, or sit under a matching node,
-- with the matched characters marked.
function Tree.filter(nodes: { SettingsNode }, query: string, under_match: boolean?): { HzTree.Node }
	local out: { HzTree.Node } = {}
	for _, node in nodes do
		local match = if query == "" then nil else HzFuzzy.match(query, node.label)
		local kids = Tree.filter(node.children or {}, query, under_match or match ~= nil)
		if query == "" or under_match or match ~= nil or #kids > 0 then
			table.insert(out, {
				id = node.id,
				label = node.label,
				children = if #kids > 0 then kids else nil,
				badge = node.badge,
				label_matches = if match then byte_spans(node.label, match.ranges) else nil,
			})
		end
	end
	return out
end

local function set_of(ids: { string }): { [string]: boolean }
	local out = {}
	for _, id in ids do
		out[id] = true
	end
	return out
end

local function trim(s: string): string
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

local function text(step: string, color: string, extra: { [any]: any }): Node
	extra.font = "$horizon.font.sans"
	extra.text_size = `$horizon.text.{step}.size`
	extra.line_height = `$horizon.text.{step}.line`
	extra.color = color
	return control.text(extra)
end

local HzSettingsLayout = ui.component(function(props: Props): Node
	local source = props.tree
	local function tree(): { SettingsNode }
		return control.value(source) or {}
	end
	local first = tree()[1]
	local selected = control.binding(props.selected, props.default_selected or (if first then first.id else ""))
	local search = control.binding(props.search, "")
	local function is_modified(): boolean
		return control.value(props.is_modified) == true
	end

	-- The open groups (all at first); groups that appear as `tree` changes
	-- start open, ones the user closed stay closed.
	local known = set_of(Tree.group_ids(tree()))
	local open = ui.use_state(table.clone(known))
	ui.effect(function()
		local fresh = {}
		for _, id in Tree.group_ids(tree()) do
			if not known[id] then
				known[id] = true
				table.insert(fresh, id)
			end
		end
		if #fresh > 0 then
			local set = table.clone(open:peek())
			for _, id in fresh do
				set[id] = true
			end
			open:set(set)
		end
	end)

	local function query(): string
		return trim(search:get())
	end
	local nodes = ui.computed(function(): { HzTree.Node }
		return Tree.filter(tree(), query())
	end)
	-- What HzTree reads as its open groups (native `expandedBinding`): while
	-- searching, every group of the result, and its toggles are ignored.
	local shown = setmetatable({}, {
		__index = {
			get = function(_): { [string]: boolean }
				if query() ~= "" then
					return set_of(Tree.group_ids(nodes:get()))
				end
				return open:get()
			end,
			peek = function(_): { [string]: boolean }
				if trim(search:peek()) ~= "" then
					return set_of(Tree.group_ids(nodes:peek()))
				end
				return open:peek()
			end,
			set = function(_, value: { [string]: boolean })
				if trim(search:peek()) == "" then
					open:set(value)
				end
			end,
		},
	})

	local tree_box = ui.ref()
	local aside = ui.column {
		class = "hz-settings-aside",
		w = "$horizon.shell.settings.aside",
		shrink = 0,
		h_full = true,
		bg = "$horizon.color.panel",
		ui.row {
			p = "$horizon.space.10",
			w_full = true,
			shrink = 0,
			-- Down moves into the tree (the field's own keys come first).
			on_key = function(e: KeyEvent): boolean
				if e.key ~= "ArrowDown" or #nodes:peek() == 0 then
					return false
				end
				local el = tree_box:get()
				return el ~= nil and el:focus()
			end,
			HzSearchField { placeholder = "Search settings", text = search, size = "sm" },
		},
		ui.scroll {
			grow = 1,
			min_h = 0,
			w_full = true,
			ui.show(
				function(): boolean
					return #nodes:get() > 0
				end,
				ui.column {
					ref = tree_box,
					w_full = true,
					HzTree {
						nodes = function(): { HzTree.Node }
							return nodes:get()
						end,
						expanded = shown,
						selected = selected,
						indent_guides = false,
						shows_icons = false,
						label = "Settings pages",
					},
				},
				ui.show(
					function(): boolean
						return query() ~= ""
					end,
					text("sm", "$horizon.color.fg_subtle", {
						function(): string
							return `No settings match “{query()}”`
						end,
						literal = true,
						px = "$horizon.space.16",
						py = "$horizon.space.12",
					})
				)
			),
		},
	}

	-- The breadcrumb title: parents muted, " › " subtle, the page in fg.
	local function title(path: { string }): Node
		local p: { [any]: any } = {
			role = "heading",
			label = table.concat(path, ", "),
			class = "hz-settings-title",
			font = "$horizon.font.sans",
			text_size = "$horizon.text.lg.size",
			line_height = "$horizon.text.lg.line",
			weight = "$horizon.weight.semibold",
			color = "$horizon.color.fg",
			truncate = true,
		}
		for i, part in path do
			if i > 1 then
				table.insert(p, ui.span { " › ", color = "$horizon.color.fg_subtle" })
			end
			table.insert(p, ui.span { part, color = if i < #path then "$horizon.color.fg_muted" else nil })
		end
		return control.rich(p)
	end

	local page = ui.column {
		grow = 1,
		min_w = 0,
		h_full = true,
		ui.row {
			class = "hz-settings-header",
			w_full = true,
			h = "$horizon.shell.settings.header",
			shrink = 0,
			px = "$horizon.space.24",
			gap = "$horizon.space.10",
			items = "center",
			ui.presence(function(): string
				return table.concat(Tree.path(selected:get(), tree()) or {}, "\0")
			end, function(joined: string): Node
				return title(if joined == "" then {} else string.split(joined, "\0"))
			end, { min_w = 0 }),
			ui.show(is_modified, ui.row { shrink = 0, HzBadge { text = "Modified", tone = "warning", size = "sm" } }),
		},
		ui.scroll {
			grow = 1,
			min_h = 0,
			w_full = true,
			ui.presence(function(): string
				return selected:get()
			end, function(id: string): Node
				return ui.column {
					w_full = true,
					px = "$horizon.space.24",
					pt = "$horizon.space.8",
					pb = "$horizon.space.24",
					if props.content then props.content(id) else nil,
				}
			end, { w_full = true }),
		},
		ui.row {
			class = "hz-settings-footer",
			relative = true,
			w_full = true,
			h = "$horizon.shell.settings.footer",
			shrink = 0,
			px = "$horizon.space.24",
			gap = "$horizon.space.8",
			items = "center",
			justify = "end",
			-- The hairline over it (web `hz-hairline-t`, an inset line that
			-- takes no room).
			ui.div {
				absolute = true,
				left = 0,
				right = 0,
				top = 0,
				h = 1,
				bg = "$horizon.color.line",
				aria_hidden = true,
			},
			HzButton { title = "Cancel", variant = "ghost", action = props.on_cancel },
			HzButton {
				title = "Apply",
				variant = "secondary",
				disabled = function(): boolean
					return not is_modified()
				end,
				action = props.on_apply,
			},
			HzButton { title = "OK", variant = "primary", action = props.on_ok },
		},
	}

	return ui.row(hzDepth("card", {
		id = props.id,
		class = "hz-settings",
		w_full = true,
		h_full = true,
		overflow = "hidden",
		aside,
		page,
	}))
end)

return setmetatable({ Tree = Tree }, {
	__call = function(_, props: Props): Node
		return HzSettingsLayout(props)
	end,
})
