-- HzChangeTable: a field / before / after diff, a coloured change marker on
-- each row (web: horizon-ui `ChangeTable`, components/data/ChangeTable.tsx).
--
--   HzChangeTable { rows = {
--       { id = "1", field = "replicas", before = "2", after = "4", change = "modified" },
--       { id = "3", field = "retry.backoff", before = "-", after = "exponential", change = "added" },
--   } }
--   HzChangeTable { rows = changes, show_unchanged = false }
--
-- A card-radius box with a hairline border on the surface. The header row
-- (`horizon.change_table.header`) is the panel with a hairline below: caps
-- labels "Field", "Before", "After" (mono xs, fg_subtle), 12 in. Columns
-- share the width 1 : 1.5 : 1.5. A row is at least `size.row` tall, a
-- hairline below; its cells are 12 in, 4 above and below, mono sm. The
-- field is fg on one line ending in "…"; before and after wrap and are
-- tinted by the change: `modified` strikes the old value through on
-- danger_tint (danger_fg) and sets the new on success_tint (success_fg),
-- `added` dims the old (fg_subtle) and tints the new, `removed` strikes the
-- old and dims the new, `unchanged` shows both muted. A 2-point bar down
-- the row's left edge is vcs_added, vcs_deleted or vcs_modified (none when
-- unchanged). `before` and `after` are strings or nodes.
--
-- `rows` is a list or a list state, keyed by `id` (a row that changes is
-- built again where it is); `show_unchanged` (default true; a value, a
-- state or a function) hides the unchanged rows. A grid named "Changes":
-- each row's field cell is named with its change too (the web's
-- VisuallyHidden).

local control = require("@self/control")
local disclosure = require("@self/disclosure")

export type Change = "added" | "removed" | "modified" | "unchanged"
export type Row = { id: string, field: string, before: any, after: any, change: Change }
export type Props = { rows: any, show_unchanged: any?, label: string? }

type Look = { bg: string?, color: string, strike: boolean? }

-- ChangeTable.tsx MARKER, BEFORE and AFTER.
local MARKER: { [Change]: string? } = {
	added = "$horizon.color.vcs_added",
	removed = "$horizon.color.vcs_deleted",
	modified = "$horizon.color.vcs_modified",
	unchanged = nil,
}
local STRUCK: Look = { bg = "$horizon.color.danger_tint", color = "$horizon.color.danger_fg", strike = true }
local NEW: Look = { bg = "$horizon.color.success_tint", color = "$horizon.color.success_fg" }
local DIM: Look = { color = "$horizon.color.fg_subtle" }
local SAME: Look = { color = "$horizon.color.fg_muted" }
local BEFORE: { [Change]: Look } = { added = DIM, removed = STRUCK, modified = STRUCK, unchanged = SAME }
local AFTER: { [Change]: Look } = { added = NEW, removed = DIM, modified = NEW, unchanged = SAME }

-- hz-literal: the columns' shares (web COLS `minmax(0,1fr) minmax(0,1.5fr)
-- minmax(0,1.5fr)`), literals there too.
local SHARE = { 1, 1.5, 1.5 }
local HEADERS = { "Field", "Before", "After" }

local function cell(i: number, extra: { [any]: any }): { [any]: any }
	extra.grow = SHARE[i]
	extra.basis = 0
	extra.min_w = 0
	return extra
end

local function value(v: any, look: Look, i: number): Node
	local content: Node = if type(v) == "string" or type(v) == "number"
		then control.rich {
			-- (A span: zgx strikes runs, not texts.)
			ui.span { tostring(v), literal = true, strike = look.strike or nil },
			wrap = true,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
		}
		else v
	return ui.row(cell(i, {
		role = "cell",
		min_h = "$horizon.size.row",
		px = "$horizon.space.12",
		py = "$horizon.space.4",
		items = "center",
		bg = look.bg,
		color = look.color,
		content,
	}))
end

local function row(r: Row): Node
	assert(BEFORE[r.change], `HzChangeTable: change is added, removed, modified or unchanged, not "{r.change}"`)
	local marker = MARKER[r.change]
	return ui.row {
		role = "row",
		w_full = true,
		relative = true,
		items = "stretch",
		class = "hz-change-row",
		-- (The hairline first: the tinted cells cover it, as they cover the
		-- web row's inset shadow.)
		disclosure.hairline(),
		ui.row(cell(1, {
			role = "cell",
			label = `{r.field}, {r.change}`,
			min_h = "$horizon.size.row",
			px = "$horizon.space.12",
			py = "$horizon.space.4",
			items = "center",
			color = "$horizon.color.fg",
			control.text {
				r.field,
				literal = true,
				truncate = true,
				min_w = 0,
				font = "$horizon.font.mono",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
			},
		})),
		-- hz-literal: column indices.
		value(r.before, BEFORE[r.change], 2),
		value(r.after, AFTER[r.change], 3),
		-- (Last: positioned, the web's marker paints over the cells.)
		if marker
			then ui.div {
				absolute = true,
				left = 0,
				top = 0,
				bottom = 0,
				w = "$horizon.change_table.marker",
				bg = marker,
				aria_hidden = true,
			}
			else nil,
	}
end

return ui.component(function(props: Props): Node
	local rows = if control.is_state(props.rows) then props.rows else ui.use_state(props.rows or {})
	local shown = ui.computed(function(): { Row }
		local all = rows:get()
		local show = control.value(props.show_unchanged)
		if show == nil or show == true then
			return all
		end
		local out = {}
		for _, r in all do
			if r.change ~= "unchanged" then
				table.insert(out, r)
			end
		end
		return out
	end)
	local header: { [any]: any } = {
		role = "row",
		w_full = true,
		h = "$horizon.change_table.header",
		shrink = 0,
		relative = true,
		items = "center",
		bg = "$horizon.color.panel",
		color = "$horizon.color.fg_subtle",
		disclosure.hairline(),
	}
	for i, title in HEADERS do
		table.insert(header, ui.row(cell(i, {
			role = "columnheader",
			label = title,
			px = "$horizon.space.12",
			control.text {
				string.upper(title),
				literal = true,
				truncate = true,
				font = "$horizon.font.mono",
				text_size = "$horizon.text.xs.size",
				line_height = "$horizon.text.xs.line",
				letter_spacing = "$horizon.text.xs.caps",
				weight = "$horizon.weight.caps",
			},
		})))
	end
	return ui.column {
		role = "grid",
		label = props.label or "Changes",
		w_full = true,
		shrink = 0,
		bg = "$horizon.color.surface",
		rounded = "$horizon.radius.card",
		border = 1,
		border_color = "$horizon.color.line",
		overflow = "hidden",
		color = "$horizon.color.fg",
		class = "hz-change-table",
		ui.row(header),
		ui.each(shown, function(item: Row): Node
			return row(item)
		end, {
			key = function(item: Row): string
				return item.id
			end,
			w_full = true,
		}),
	}
end)
