-- HzListGroup and HzRow: a card of rows, each a lead tile, a title over a
-- muted subtitle, a trailing slot and a chevron, hairlines between them
-- (native: horizon-native `HzListGroup`, `HzRow`, `HzRowLead`,
-- Components/HzList.swift; web: none, closest `TrackList`).
--
--   HzListGroup { HzRow { title = "Inbox", chevron = "chevronRight" }, HzRow { … } }
--   HzListGroup { items = files }   -- a list state of HzRow props tables, each with an `id`
--
-- Given `items`, the rows are a keyed `ui.each` (`key = item.id`): rows keep
-- their identity as the list is written with `push`/`remove`/`set_key`, and
-- only a row whose item changes is built again. `row(item, i, row)` builds a
-- row of your own (`row` the item as a state kept current, as `ui.each`
-- gives it); the default is `HzRow(item)`.

local control = require("@self/control")
local icons = require("@self/icons")
local tone = require("@self/tone")
local hzDepth = require("@self/depth")

-- Whether a row follows another in its group (it draws the hairline above
-- it): a boolean, or a function of the list for keyed rows.
local FOLLOWING = "horizon.list.following"

export type Lead = { icon: icons.Name, tone: tone.Tone?, large: boolean? }

export type RowProps = {
	title: string?,
	subtitle: string?,
	lead: Lead?,
	-- `"chevronRight"` for drill-in rows, `"chevronDown"` for open sections.
	chevron: icons.Name?,
	action: (() -> ())?,
	trailing: (Node | { Node })?,
	-- Replaces the title and subtitle.
	content: Node?,
	[number]: Node,
}

export type GroupProps = {
	items: any?,
	key: ((item: any) -> string | number)?,
	row: ((item: any, index: number, row: any) -> Node)?,
	[number]: Node,
}

-- The lead tile (native `HzRowLead`): the icon in the tone's ink on its
-- tint, a control-height square with the control corner; `large` is a
-- key-sized tile with the card corner (the native sheet-header tile).
local function lead(spec: Lead): Node
	local t = tone.of(spec.tone or "neutral")
	local side = if spec.large then "$horizon.size.key" else "$horizon.size.control_md"
	return ui.row {
		w = side,
		h = side,
		shrink = 0,
		items = "center",
		justify = "center",
		rounded = if spec.large then "$horizon.radius.card" else "$horizon.radius.control",
		bg = t.tint,
		aria_hidden = true,
		class = "hz-row-lead",
		-- hz-literal: the web's icon boxes are literals too, 16 and 20 large.
		icons.svg(spec.icon, { size = if spec.large then 20 else 16, tint = t.fg }),
	}
end

-- The title over the subtitle, one line each, ending in "…".
local function text(props: RowProps): Node
	return ui.column {
		grow = 1,
		min_w = 0,
		truncate = true,
		control.text {
			props.title or "",
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.base.size",
			line_height = "$horizon.text.base.line",
			weight = "$horizon.weight.medium",
			color = "$horizon.color.fg",
			truncate = true,
		},
		if props.subtitle
			then control.text {
				props.subtitle,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_muted",
				truncate = true,
			}
			else nil,
	}
end

-- A slot as a list: a node (zgx's `Node` is userdata) or a list of them.
local function list(v: (Node | { Node })?): { Node }
	if v == nil then
		return {}
	elseif type(v) == "table" then
		return v :: { Node }
	end
	return { v :: Node }
end

local HzRow = ui.component(function(props: RowProps): Node
	local following = ui.use_context(FOLLOWING, false)
	-- What sits right of the lead: text, trailing, chevron; its top edge
	-- carries the hairline, so it starts at the text (past the lead).
	local body: { [any]: any } = {
		grow = 1,
		min_w = 0,
		self = "stretch",
		relative = true,
		items = "center",
		gap = "$horizon.space.12",
		py = "$horizon.space.8",
		pr = "$horizon.space.12",
		ui.show(
			following,
			ui.div {
				absolute = true,
				top = 0,
				left = 0,
				right = 0,
				-- A 1-point hairline (the web's `hz-hairline-t`).
				h = 1,
				bg = "$horizon.color.line",
				aria_hidden = true,
				class = "hz-row-hairline",
			}
		),
		props.content or text(props),
	}
	local trailing = list(props.trailing)
	if #trailing > 0 then
		table.insert(body, ui.row { shrink = 0, items = "center", gap = "$horizon.space.12", table.unpack(trailing) })
	end
	if props.chevron then
		-- hz-literal: the web's chevron box is a literal 16 too.
		table.insert(body, icons.svg(props.chevron, { size = 16, tint = "$horizon.color.fg_muted", shrink = 0 }))
	end
	local inner: { [any]: any } = {
		grow = 1,
		min_h = "$horizon.size.list_row",
		items = "center",
		gap = "$horizon.space.12",
		pl = "$horizon.space.12",
	}
	if props.lead then
		table.insert(inner, lead(props.lead))
	end
	table.insert(inner, ui.row(body))
	if not props.action then
		return ui.row { w_full = true, role = "listitem", ui.row(inner) }
	end
	-- A row with an action tints under the pointer and while pressed (native
	-- `HzPressStyle`, a rectangle: the group's corner clips it). Its focus
	-- ring is drawn inside it, as the group clips what is outside.
	return ui.button {
		w_full = true,
		variant = "ghost",
		px = "$horizon.space.0",
		py = "$horizon.space.0",
		gap = "$horizon.space.0",
		rounded = 0,
		hover = { bg = "$horizon.color.hover" },
		active = { bg = "$horizon.color.pressed" },
		focus = { border = "$horizon.focus.width", border_color = "$horizon.color.focus_ring", border_over = true },
		on_click = props.action,
		ui.row(inner),
	}
end)

-- A row of a group: told whether it follows another.
local function placed(node: Node, following: any): Node
	return ui.column { w_full = true, provide = { [FOLLOWING] = following }, node }
end

local function key(item: any): string | number
	return item.id
end

local HzListGroup = ui.component(function(props: GroupProps): Node
	local group: { [any]: any } = {
		w_full = true,
		overflow = "hidden",
		role = "list",
	}
	if props.items then
		local items = props.items
		local key_of = props.key or key
		local build = props.row
		table.insert(
			group,
			ui.each(items, function(item: any, i: number, row: any): Node
				local k = key_of(item)
				-- Every row but the list's first: followed, so a removal or a
				-- move redraws only the rows whose place changed.
				local following = ui.computed(function(): boolean
					local first = items:get()[1]
					return first ~= nil and key_of(first) ~= k
				end)
				local node = if build
					then build(item, i, row)
					else ui.presence(function()
						return row:get()
					end, function(it: RowProps): Node
						-- (State values are read-only; a component's props are its own.)
						return HzRow(table.clone(it))
					end)
				return placed(node, following)
			end, { key = key_of, w_full = true })
		)
	else
		for i, child in props.children or {} do
			table.insert(group, placed(child, i > 1))
		end
	end
	return ui.column(hzDepth("card", group))
end)

return {
	HzListGroup = HzListGroup,
	HzRow = HzRow,
}
