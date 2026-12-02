-- HzTimeline: a vertical list of events in time order on a 1-point rail (a
-- deployment history, an audit log) (web: horizon-ui `Timeline`,
-- components/data/Timeline.tsx; A2UI `Timeline`).
--
--   HzTimeline { items = {
--       { id = "build", title = "Build", time = "12:01:19", description = "Compiled 214 modules", status = "done" },
--       { id = "deploy", title = "Deploy", status = "active" },
--   } }
--
-- Each event: a 16 status node (2 down) then, 12 after it, the title
-- (text.md medium; fg_muted while pending) with its time at the far end
-- (mono xs, tabular, fg_subtle), the description under them (text.sm
-- fg_muted); 20 between events. The rail runs from under each node to the
-- next, centred on it, in the line colour. Nodes: done the success fill
-- with a check, error the danger fill with a cross (both on_fill, 10, the
-- web's 2.4 stroke), active the accent fill, pending the surface with a
-- strong hairline ring; `icon` replaces the glyph. The active node's pulse
-- ring (a loop) is not drawn: idle costs nothing (docs/Gaps.md). The
-- active event reads "In progress"; each event's status is read out.
--
-- `items` may be a list state, written in place (a keyed `ui.each`, by
-- `id`): an event whose item changes is rebuilt where it is. Nothing
-- slides in (the web's `hz-animate-slide-up` plays as each event mounts;
-- nothing animates on mount here).

local control = require("@self/control")
local icons = require("@self/icons")

export type Status = "done" | "active" | "pending" | "error"

export type Item = {
	id: string,
	title: string,
	time: string?,
	description: string?,
	status: Status?,
	icon: icons.Name?,
}

export type Props = {
	items: any,
}

-- Spoken status (web lib/stepStatus.ts STEP_STATUS_TEXT).
local SPOKEN: { [Status]: string } = { done = "Completed", active = "In progress", pending = "Pending", error = "Failed" }

local FILL: { [Status]: string } = {
	done = "$horizon.color.success",
	active = "$horizon.color.accent",
	error = "$horizon.color.danger",
	pending = "$horizon.color.surface",
}

-- The check and cross as the web draws them in a node: its 2.4 stroke.
-- hz-literal: the web's `strokeWidth={2.4}` on the node glyphs, a literal there too.
local function bold(name: icons.Name): string
	return (string.gsub(icons.code[name], 'stroke%-width="[%d.]+"', 'stroke-width="2.4"'))
end
local GLYPH: { [Status]: string } = { done = bold("check"), error = bold("x") }

local function node(item: Item): Node
	local status: Status = item.status or "pending"
	local glyph: Node? = nil
	if item.icon then
		glyph = icons.svg(item.icon, { size = "$horizon.timeline.glyph", tint = "$horizon.color.on_fill" })
	elseif GLYPH[status] then
		glyph = ui.svg {
			code = GLYPH[status],
			w = "$horizon.timeline.glyph",
			h = "$horizon.timeline.glyph",
			tint = "$horizon.color.on_fill",
		}
	end
	local p: { [any]: any } = {
		w = "$horizon.timeline.node",
		h = "$horizon.timeline.node",
		mt = "$horizon.space.2",
		shrink = 0,
		items = "center",
		justify = "center",
		rounded = "$radius.full",
		bg = FILL[status],
		aria_hidden = true,
		class = "hz-timeline-node",
		glyph,
	}
	if status == "pending" then
		-- Web `ring-1 ring-hz-line-strong`: a 1-point ring just outside.
		p.outline = 1
		p.outline_offset = 0
		p.outline_color = "$horizon.color.line_strong"
	end
	return ui.row(p)
end

local function event(item: Item, last: any): Node
	local status: Status = item.status or "pending"
	assert(SPOKEN[status], `HzTimeline: no status "{status}"`)
	local head: { [any]: any } = {
		w_full = true,
		items = "baseline",
		justify = "between",
		gap = "$horizon.space.12",
		control.text {
			item.title,
			literal = true,
			min_w = 0,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.md.size",
			line_height = "$horizon.text.md.line",
			weight = "$horizon.weight.medium",
			color = if status == "pending" then "$horizon.color.fg_muted" else "$horizon.color.fg",
		},
	}
	if item.time then
		table.insert(head, control.text {
			item.time,
			literal = true,
			shrink = 0,
			tabular = true,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			color = "$horizon.color.fg_subtle",
		})
	end
	local half = control.points("$horizon.timeline.node") / 2 -- hz-literal: the rail's centre on the node
	return ui.row {
		role = "listitem",
		label = `{SPOKEN[status]}: {item.title}`,
		w_full = true,
		relative = true,
		gap = "$horizon.space.12",
		pb = function()
			return if control.value(last) then "$horizon.space.0" else "$horizon.space.20"
		end,
		class = "hz-timeline-event",
		-- The rail to the next event (web `left-2 top-4 w-px -translate-x-1/2`).
		ui.show(
			function()
				return not control.value(last)
			end,
			ui.div {
				absolute = true,
				left = half,
				top = "$horizon.timeline.node",
				bottom = 0,
				w = 1,
				x = -0.5, -- hz-literal: half the rail's width (web `-translate-x-1/2`)
				bg = "$horizon.color.line",
				aria_hidden = true,
			}
		),
		node(item),
		ui.column {
			grow = 1,
			min_w = 0,
			ui.row(head),
			if item.description
				then control.text {
					item.description,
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
end

return ui.component(function(props: Props): Node
	local items = props.items
	local list: { [any]: any } = { w_full = true, role = "list", class = "hz-timeline" }
	if control.is_state(items) then
		table.insert(
			list,
			-- (A row follows its item as state: an event that changes is
			-- built again in place, as HzListGroup's rows are.)
			ui.each(items, function(item: Item, _: number, row: any): Node
				local id = item.id
				local last = ui.computed(function(): boolean
					local all = items:get()
					local final = all[#all]
					return final ~= nil and final.id == id
				end)
				return ui.presence(function()
					return row:get()
				end, function(it: Item): Node
					return event(it, last)
				end, { w_full = true })
			end, {
				key = function(item: Item): string
					return item.id
				end,
				w_full = true,
			})
		)
	else
		local all = items or {}
		for i, item in all do
			table.insert(list, event(item, i == #all))
		end
	end
	return ui.column(list)
end)
