-- HzPlanChecklist: an agent's plan as a checklist (web: horizon-ui
-- `PlanChecklist`, components/ai/PlanChecklist.tsx; A2UI `PlanChecklist`;
-- HorizonDesktop has none, so the web's names, with the Hz prefix). A
-- progress header (the list glyph, the title, "N of M", an xs bar), then
-- rows, or horizontal capsules, each with its status mark.
--
--   HzPlanChecklist { title = "Plan", items = {
--       { id = "read", label = "Read InvoiceService.kt", status = "done" },
--       { id = "edit", label = "Move rates onto RateTable", status = "active", children = { … } },
--   } }
--
-- An item is `{ id, label, status, detail?, children? }` (web `PlanItem`):
-- `status` is `pending active done skipped failed`; children nest one level.
-- Done and skipped count as resolved; the bar takes the AI hue while a step
-- is active. `variant = "capsules"` lays the steps out as tinted pills.
-- `on_toggle` makes each row a button that reports its id: the host
-- decides what a toggle means.

local HzProgressBar = require("@self/progress_bar")
local HzSpinner = require("@self/spinner")
local control = require("@self/control")
local icons = require("@self/icons")

export type Status = "pending" | "active" | "done" | "skipped" | "failed"
export type Item = { id: string, label: string, status: Status, detail: string?, children: { Item }? }
export type Props = {
	items: { Item }?,
	title: string?,
	variant: ("list" | "capsules")?,
	on_toggle: ((id: string) -> ())?,
}

local M = {}

-- web STATUS_TEXT.
M.SPOKEN = { pending = "Pending", active = "In progress", done = "Done", skipped = "Skipped", failed = "Failed" } :: {
	[Status]: string,
}

-- The steps done or skipped.
function M.resolved(items: { Item }): number
	local n = 0
	for _, i in items do
		if i.status == "done" or i.status == "skipped" then
			n += 1
		end
	end
	return n
end

function M.is_live(items: { Item }): boolean
	for _, i in items do
		if i.status == "active" then
			return true
		end
	end
	return false
end

-- web LABEL: a row's text colour by status.
local LABEL: { [Status]: string } = {
	pending = "$horizon.color.fg_muted",
	-- (Active: the web's `hz-ai-shimmer`, at rest; Gaps.md.)
	active = "$horizon.depth.shimmer",
	done = "$horizon.color.fg",
	skipped = "$horizon.color.fg_subtle",
	failed = "$horizon.color.fg",
}

-- web PILL: a capsule's fill and text by status.
local PILL: { [Status]: { bg: string, fg: string } } = {
	pending = { bg = "$horizon.color.hover_2", fg = "$horizon.color.fg_muted" },
	active = { bg = "$horizon.depth.ai_tint", fg = "$horizon.color.fg" },
	done = { bg = "$horizon.color.success_tint", fg = "$horizon.color.success_fg" },
	skipped = { bg = "$horizon.color.hover_2", fg = "$horizon.color.fg_subtle" },
	failed = { bg = "$horizon.color.danger_tint", fg = "$horizon.color.danger_fg" },
}

-- The drawn check (web `DrawCheck`: stroke 3.5, round, on a 24 box).
local CHECK =
	[[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round"><path d="M5 12.5 9.5 17 19 7.5"/></svg>]]

-- hz-literal: the mark per size (web `size-5` / `size-4`, the glyph
-- `size-3` / `size-2.5`, the spinner 16 / 14), the list glyph (`size-4`):
-- literals there too.
local MARK = {
	md = { box = 20, glyph = 12, spin = 16 },
	sm = { box = 16, glyph = 10, spin = 14 },
}
local HEAD_ICON = 16

-- The round status mark (web `Mark`).
function M.mark(status: Status, size: "sm" | "md"): Node
	local m = MARK[size]
	local inner: Node
	if status == "done" then
		inner = ui.row {
			w = m.box,
			h = m.box,
			items = "center",
			justify = "center",
			rounded = "$radius.full",
			bg = "$horizon.color.success",
			ui.svg { code = CHECK, w = m.glyph, h = m.glyph, tint = "$horizon.color.on_fill" },
		}
	elseif status == "active" then
		inner = HzSpinner { size = m.spin, tone = "ai" }
	elseif status == "failed" then
		inner = icons.svg("error", { size = m.box, tint = "$horizon.color.danger_fg" })
	elseif status == "skipped" then
		inner = ui.row {
			w = m.box,
			h = m.box,
			items = "center",
			justify = "center",
			rounded = "$radius.full",
			border = 1,
			border_color = "$horizon.color.line_strong",
			icons.svg("minus", { size = m.glyph, tint = "$horizon.color.fg_subtle" }),
		}
	else
		inner = ui.div {
			w = m.box,
			h = m.box,
			rounded = "$radius.full",
			border = 1,
			border_color = "$horizon.color.line_strong",
		}
	end
	return ui.row {
		w = m.box,
		h = m.box,
		shrink = 0,
		items = "center",
		justify = "center",
		aria_hidden = true,
		inner,
	}
end

local function row(item: Item, depth: number, on_toggle: ((string) -> ())?): Node
	local body: { Node } = {
		-- web `mt-px`: the mark a point down, which the row's height counts.
		ui.column { shrink = 0, ui.div { h = 1 }, M.mark(item.status, "md") },
		ui.column {
			grow = 1,
			min_w = 0,
			control.rich {
				literal = true,
				wrap = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.base.size",
				line_height = "$horizon.text.base.line",
				color = LABEL[item.status],
				ui.span { item.label, literal = true, strike = item.status == "skipped" },
			},
			if item.detail
				then control.text {
					item.detail,
					literal = true,
					wrap = true,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.sm.size",
					line_height = "$horizon.text.sm.line",
					color = "$horizon.color.fg_muted",
				}
				else nil,
		},
	}
	-- web ROW: `items-start gap-2.5 rounded-hz-key py-1`, nested rows `pl-1`.
	local line: { [any]: any } = {
		w_full = true,
		min_w = 0,
		items = "start",
		gap = "$horizon.space.10",
		py = "$horizon.space.4",
		pl = if depth > 0 then "$horizon.space.4" else nil,
		rounded = "$horizon.radius.key",
		label = `{M.SPOKEN[item.status]}: {item.label}`,
	}
	for _, n in body do
		table.insert(line, n)
	end
	local head: Node
	if on_toggle then
		line.role = "button"
		line.focusable = true
		line.focus = control.ring
		line.hover = { bg = "$horizon.color.hover_2" }
		line.on_click = function()
			on_toggle(item.id)
		end
		head = ui.row(line)
	else
		head = ui.row(line)
	end
	local kids = item.children or {}
	if #kids == 0 then
		return head
	end
	local nested: { Node } = {}
	for _, c in kids do
		table.insert(nested, row(c, depth + 1, on_toggle))
	end
	-- web: `ml-2.5 border-l border-hz-line-strong pl-3`.
	return ui.column {
		w_full = true,
		head,
		ui.column {
			w_full = true,
			ml = "$horizon.space.10",
			pl = "$horizon.space.12",
			border_sides = { 0, 0, 0, 1 },
			border_color = "$horizon.color.line_strong",
			table.unpack(nested),
		},
	}
end

local function capsule(item: Item, on_toggle: ((string) -> ())?): Node
	local pill = PILL[item.status]
	local p: { [any]: any } = {
		h = "$horizon.plan.capsule",
		max_w = "$horizon.plan.capsule_max",
		pl = "$horizon.space.8",
		pr = "$horizon.space.12",
		gap = "$horizon.space.6",
		items = "center",
		rounded = "$radius.full",
		bg = pill.bg,
		label = `{M.SPOKEN[item.status]}: {item.label}`,
		M.mark(item.status, "sm"),
		control.rich {
			literal = true,
			truncate = true,
			min_w = 0,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			color = if item.status == "active" then LABEL.active else pill.fg,
			ui.span { item.label, literal = true, strike = item.status == "skipped" },
		},
	}
	if on_toggle then
		p.role = "button"
		p.focusable = true
		p.focus = control.ring
		-- hz-literal: the web's `hover:brightness-95`, a literal there too.
		p.hover = { brightness = 0.95 }
		p.on_click = function()
			on_toggle(item.id)
		end
	end
	return ui.row(p)
end

local HzPlanChecklist = ui.component(function(props: Props): Node
	local items = props.items or {}
	local title = props.title
	local resolved = M.resolved(items)
	local steps: { Node } = {}
	for _, i in items do
		table.insert(steps, if props.variant == "capsules" then capsule(i, props.on_toggle) else row(i, 0, props.on_toggle))
	end
	return ui.column {
		w_full = true,
		gap = "$horizon.space.10",
		ui.column {
			w_full = true,
			gap = "$horizon.space.6",
			-- web `flex items-baseline`: the heading's baseline is its icon's
			-- foot (16, the flex item's first child), so the count's sm line
			-- sits 4.6 lower and the row is 21 tall.
			ui.row {
				w_full = true,
				items = "start",
				gap = "$horizon.space.12",
				ui.row {
					items = "center",
					gap = "$horizon.space.6",
					role = "heading",
					icons.svg("listChecks", { size = HEAD_ICON, tint = "$horizon.color.fg_muted" }),
					control.text {
						title or "",
						literal = true,
						font = "$horizon.font.sans",
						text_size = "$horizon.text.base.size",
						line_height = "$horizon.text.base.line",
						weight = "$horizon.weight.medium",
						color = "$horizon.color.fg",
					},
				},
				ui.div { grow = 1 },
				ui.column {
					shrink = 0,
					pt = "$horizon.space.4",
					control.text {
						`{resolved} of {#items}`,
						literal = true,
						tabular = true,
						font = "$horizon.font.sans",
						text_size = "$horizon.text.sm.size",
						line_height = "$horizon.text.sm.line",
						color = "$horizon.color.fg_muted",
					},
					ui.div { h = 1 },
				},
			},
			HzProgressBar {
				value = resolved,
				total = math.max(1, #items),
				size = "xs",
				tone = if M.is_live(items) then "ai" else "neutral",
				label = `{title or "Plan"} progress`,
			},
		},
		if props.variant == "capsules"
			then ui.row { w_full = true, flex_wrap = true, gap = "$horizon.space.6", label = title, table.unpack(steps) }
			else ui.column { w_full = true, label = title, table.unpack(steps) },
	}
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzPlanChecklist(props)
	end,
})
