-- HzWorkflowGraph: a flow diagram (web: horizon-ui `WorkflowGraph`,
-- components/ai/WorkflowGraph.tsx; desktop `HzWorkflowGraph`,
-- Components/AI/HzWorkflowGraph.swift). Nodes ranked by the longest path
-- through the edges, joined by rounded elbow connectors with arrowheads, on
-- a dotted card-radius well; edges into a running node are dashed in the AI
-- hue and flow toward it. Each node is a card button: a kind chip, its
-- label over its detail, a status dot; a running node carries the AI ring
-- and glow.
--
--   HzWorkflowGraph { nodes = FLOW.nodes, edges = FLOW.edges, on_node_click = open_step }
--
-- `nodes`: `{ id, label, kind? ("trigger" "agent" "tool" "condition"
-- "output"; "tool" by default), status? ("idle" "running" "done" "error"),
-- detail? }`; `edges`: `{ from, to, label? }`; `direction = "vertical"`
-- (or `"horizontal"`). The graph is one Tab stop (the node last focused);
-- the arrow keys move along it (ahead / back to the first follower /
-- predecessor, else the nearest node of the next / previous rank; across
-- within the rank); Return, Space and a click run `on_node_click(id)`.
-- The dashes flow only while a node runs and motion isn't reduced (still
-- otherwise, as the web's under reduced motion).

local HzStatusDot = require("@self/status_dot")
local icons = require("@self/icons")
local control = require("@self/control")

export type Kind = "trigger" | "agent" | "tool" | "condition" | "output"
export type Status = "idle" | "running" | "done" | "error"
export type Node_ = { id: string, label: string, kind: Kind?, status: Status?, detail: string? }
export type Edge = { from: string, to: string, label: string? }
export type Direction = "vertical" | "horizontal"
export type Props = {
	nodes: { Node_ },
	edges: { Edge }?,
	direction: Direction?,
	on_node_click: ((id: string) -> ())?,
}

export type Placed = { id: string, rank: number, index: number, u: number, v: number, x: number, y: number }
export type LaidEdge = { edge: Edge, points: { { number } }, label: { number }? }
export type Layout = {
	placed: { [string]: Placed },
	rows: { { string } },
	edges: { LaidEdge },
	next: { [string]: { string } },
	prev: { [string]: { string } },
	width: number,
	height: number,
}

local M = {}

local function pt(token: string): number
	return control.points(token)
end

-- The layered layout (web `layoutFlow`). Cycles are broken by dropping DFS
-- back edges; a node's rank is the longest path reaching it; each rank is
-- centred on a shared axis and ordered by the mean position of its
-- predecessors. Edges are elbows between adjacent ranks; edges that skip
-- ranks (or run backwards) travel in a lane beside the graph. "u" runs
-- along the ranks (the flow), "v" across them.
function M.layout(nodes: { Node_ }, edges: { Edge }, direction: Direction): Layout
	local node_w, node_h = pt("$horizon.flow.node_w"), pt("$horizon.flow.node_h")
	local pad, sibling = pt("$horizon.flow.pad"), pt("$horizon.flow.sibling_gap")
	local lane_gap, lane_step = pt("$horizon.flow.lane_gap"), pt("$horizon.flow.lane_step")
	local label_room = pt("$horizon.flow.label_room")
	local gap = pt(`$horizon.flow.rank_gap.{direction}`)
	local half, quarter = gap / 2, gap / 4 -- hz-literal: the web's `gap / 2`, `gap / 4`

	local ids: { [string]: boolean } = {}
	for _, n in nodes do
		ids[n.id] = true
	end
	local valid: { Edge } = {}
	for _, e in edges do
		if ids[e.from] and ids[e.to] and e.from ~= e.to then
			table.insert(valid, e)
		end
	end

	local out: { [string]: { string } } = {}
	local fwd: { [string]: { string } } = {}
	for _, n in nodes do
		out[n.id], fwd[n.id] = {}, {}
	end
	for _, e in valid do
		table.insert(out[e.from], e.to)
	end
	local state: { [string]: number } = {}
	local post: { string } = {}
	local function visit(id: string)
		state[id] = 1
		for _, t in out[id] do
			if state[t] ~= 1 then -- (1: a back edge, closing a cycle)
				table.insert(fwd[id], t)
				if not state[t] then
					visit(t)
				end
			end
		end
		state[id] = 2 -- hz-literal: DFS done mark (web `state` 2)
		table.insert(post, id)
	end
	for _, n in nodes do
		if not state[n.id] then
			visit(n.id)
		end
	end

	local rank: { [string]: number } = {}
	for _, n in nodes do
		rank[n.id] = 0
	end
	for i = #post, 1, -1 do
		local id = post[i]
		for _, t in fwd[id] do
			rank[t] = math.max(rank[t], rank[id] + 1)
		end
	end
	local preds: { [string]: { string } } = {}
	for _, n in nodes do
		preds[n.id] = {}
	end
	for _, n in nodes do
		for _, t in fwd[n.id] do
			table.insert(preds[t], n.id)
		end
	end

	local rank_count = 0
	for _, n in nodes do
		rank_count = math.max(rank_count, rank[n.id] + 1)
	end
	local rows: { { string } } = {}
	for r = 1, rank_count do
		rows[r] = {}
	end
	for _, n in nodes do
		table.insert(rows[rank[n.id] + 1], n.id)
	end

	local vertical = direction == "vertical"
	local u_size = if vertical then node_h else node_w
	local v_size = if vertical then node_w else node_h
	local function row_span(n: number): number
		return n * v_size + math.max(0, n - 1) * sibling
	end
	local lane_count = 0
	for _, e in valid do
		if rank[e.to] ~= rank[e.from] + 1 then
			lane_count += 1
		end
	end
	local u0 = if lane_count > 0 then pad + half + label_room else pad
	local widest = 0
	for _, row in rows do
		widest = math.max(widest, row_span(#row))
	end
	-- hz-literal: halves (each rank centred, the web's `/ 2`) and ranks counted from the second (indices).
	local v: { [string]: number } = {}
	local function centre(row: { string })
		for i, id in row do
			v[id] = pad + (widest - row_span(#row)) / 2 + (i - 1) * (v_size + sibling)
		end
	end
	for _, row in rows do
		centre(row)
	end
	for r = 2, #rows do
		local keyed = {}
		for i, id in rows[r] do
			local p = preds[id]
			local b = v[id]
			if #p > 0 then
				local sum = 0
				for _, q in p do
					sum += v[q]
				end
				b = sum / #p
			end
			table.insert(keyed, { id = id, i = i, b = b })
		end
		table.sort(keyed, function(a, b)
			if a.b ~= b.b then
				return a.b < b.b
			end
			return a.i < b.i
		end)
		local sorted = {}
		for _, k in keyed do
			table.insert(sorted, k.id)
		end
		rows[r] = sorted
		centre(sorted)
	end

	-- hz-literal: a point's second coordinate (`[2]`, an index).
	local function xy(u: number, cv: number): { number }
		return if vertical then { cv, u } else { u, cv }
	end
	local placed: { [string]: Placed } = {}
	for r, row in rows do
		for index, id in row do
			local u = u0 + (r - 1) * (u_size + gap)
			local p = xy(u, v[id])
			placed[id] = { id = id, rank = r - 1, index = index, u = u, v = v[id], x = p[1], y = p[2] }
		end
	end

	local lane_base = pad + widest + lane_gap
	local lane = 0
	local labelled_into: { [string]: number } = {}
	for _, e in valid do
		if e.label then
			labelled_into[e.to] = (labelled_into[e.to] or 0) + 1
		end
	end
	-- hz-literal: halves (an edge leaves and enters a node's middle) and a point's coordinates by index.
	local laid: { LaidEdge } = {}
	for _, edge in valid do
		local a, b = placed[edge.from], placed[edge.to]
		local s = { a.u + u_size, a.v + v_size / 2 }
		local t = { b.u, b.v + v_size / 2 }
		local adjacent = b.rank == a.rank + 1
		local mid, pre = s[1] + half, t[1] - half
		local pts: { { number } }
		if adjacent then
			pts = if s[2] == t[2] then { s, t } else { s, { mid, s[2] }, { mid, t[2] }, t }
		else
			local lv = lane_base + lane * lane_step
			lane += 1
			pts = { s, { mid, s[2] }, { mid, lv }, { pre, lv }, { pre, t[2] }, t }
		end
		local crowded = (labelled_into[edge.to] or 0) > 1
		local at = if not crowded
			then xy(t[1] - quarter, t[2])
			elseif adjacent then xy(s[1] + quarter, s[2])
			else xy((mid + pre) / 2, pts[3][2])
		local points = {}
		for _, p in pts do
			table.insert(points, xy(p[1], p[2]))
		end
		table.insert(laid, { edge = edge, points = points, label = if edge.label then at else nil })
	end

	local next: { [string]: { string } } = {}
	local prev: { [string]: { string } } = {}
	for _, n in nodes do
		next[n.id], prev[n.id] = {}, {}
	end
	for _, e in valid do
		table.insert(next[e.from], e.to)
		table.insert(prev[e.to], e.from)
	end
	local function order(a: string, b: string): boolean
		local pa, pb = placed[a], placed[b]
		if pa.rank ~= pb.rank then
			return pa.rank < pb.rank
		end
		return pa.index < pb.index
	end
	for _, m in { next, prev } do
		for _, list in m do
			table.sort(list, order)
		end
	end

	-- hz-literal: the padding on both sides (`* 2`) and a point's second coordinate.
	local ranks_span = rank_count * u_size + math.max(0, rank_count - 1) * gap
	local lanes = if lane_count > 0 then lane_gap + lane_count * lane_step else 0
	local size = xy(u0 * 2 + ranks_span, pad * 2 + widest + lanes)
	return { placed = placed, rows = rows, edges = laid, next = next, prev = prev, width = size[1], height = size[2] }
end

export type Move = "ahead" | "back" | "before" | "after"

-- The move an arrow key makes in a graph flowing in `direction` (ahead is
-- Down in a vertical graph, Right in a horizontal one), or nil.
function M.move(key: string, direction: Direction): Move?
	local vertical = direction == "vertical"
	if key == (if vertical then "ArrowDown" else "ArrowRight") then
		return "ahead"
	elseif key == (if vertical then "ArrowUp" else "ArrowLeft") then
		return "back"
	elseif key == (if vertical then "ArrowRight" else "ArrowDown") then
		return "after"
	elseif key == (if vertical then "ArrowLeft" else "ArrowUp") then
		return "before"
	end
	return nil
end

-- Where `move` takes focus from `id` (native `HzWorkflowLayout.target`).
function M.target(layout: Layout, id: string, move: Move): string?
	local here = layout.placed[id]
	if not here then
		return nil
	end
	local row = layout.rows[here.rank + 1]
	local function nearest(rank: number): string?
		local r = layout.rows[rank + 1]
		if not r or #r == 0 then
			return nil
		end
		local best = r[1]
		for _, c in r do
			if math.abs(layout.placed[c].v - here.v) < math.abs(layout.placed[best].v - here.v) then
				best = c
			end
		end
		return best
	end
	if move == "ahead" then
		return layout.next[id][1] or nearest(here.rank + 1)
	elseif move == "back" then
		return layout.prev[id][1] or nearest(here.rank - 1)
	elseif move == "after" then
		return row[here.index + 1]
	end
	return row[here.index - 1]
end

-- The rounded polyline (web `roundedPath`): each interior corner a
-- quadratic curve starting and ending `r` (or half a segment) from it.
function M.rounded_path(points: { { number } }, r: number): any
	-- hz-literal: a point's coordinates by index, the second point on, two or more points.
	local pts: { { number } } = {}
	for i, p in points do
		if i == 1 or p[1] ~= points[i - 1][1] or p[2] ~= points[i - 1][2] then
			table.insert(pts, p)
		end
	end
	local path = ui.path()
	if #pts < 2 then
		return path
	end
	path = path:move(pts[1][1], pts[1][2])
	for i = 2, #pts - 1 do
		local a, b, c = pts[i - 1], pts[i], pts[i + 1]
		local la = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) -- hz-literal: squares
		local lc = math.sqrt((c[1] - b[1]) ^ 2 + (c[2] - b[2]) ^ 2) -- hz-literal: squares
		local k = math.min(r, la / 2, lc / 2) -- hz-literal: half a segment, as the web's
		path = path:line(b[1] + (a[1] - b[1]) / la * k, b[2] + (a[2] - b[2]) / la * k)
			:quad(b[1], b[2], b[1] + (c[1] - b[1]) / lc * k, b[2] + (c[2] - b[2]) / lc * k)
	end
	local last = pts[#pts]
	return path:line(last[1], last[2])
end

-- The arrowhead (web marker `M0 0 L8 4 L0 8 Z`, its tip on the end point),
-- turned along the last segment.
local function arrow(points: { { number } }, size: number): any
	-- hz-literal: a point's coordinates by index (`[2]`), the marker's half height.
	local tip = points[#points]
	local from = points[#points - 1]
	for i = #points - 1, 1, -1 do
		if points[i][1] ~= tip[1] or points[i][2] ~= tip[2] then
			from = points[i]
			break
		end
	end
	local dx, dy = tip[1] - from[1], tip[2] - from[2]
	local len = math.max(math.sqrt(dx * dx + dy * dy), 1)
	local ux, uy = dx / len, dy / len
	local h = size / 2 -- hz-literal: the marker's half height (4 of 8)
	local bx, by = tip[1] - ux * size, tip[2] - uy * size
	return ui.path():move(bx - uy * h, by + ux * h):line(tip[1], tip[2]):line(bx + uy * h, by - ux * h):close()
end

local KIND_ICON: { [Kind]: icons.Name } = {
	trigger = "zap",
	agent = "sparkles",
	tool = "tool",
	condition = "branch",
	output = "flag",
}
-- Each kind's chip (web KIND_CHIP): fill and glyph.
local KIND_CHIP: { [Kind]: { fill: string, glyph: string } } = {
	trigger = { fill = "$horizon.color.hover_2", glyph = "$horizon.color.fg_muted" },
	agent = { fill = "$horizon.depth.ai_tint", glyph = "$horizon.color.ai_2" },
	tool = { fill = "$horizon.color.info_tint", glyph = "$horizon.color.info_fg" },
	condition = { fill = "$horizon.color.warning_tint", glyph = "$horizon.color.warning_fg" },
	output = { fill = "$horizon.color.success_tint", glyph = "$horizon.color.success_fg" },
}
local KIND_TEXT: { [Kind]: string } = {
	trigger = "Trigger",
	agent = "Agent",
	tool = "Tool",
	condition = "Condition",
	output = "Output",
}
-- web FLOW_STATUS_TEXT.
M.STATUS_TEXT = { idle = "Not started", running = "Running", done = "Done", error = "Failed" } :: { [Status]: string }
local DOT = { idle = "idle", running = "ai", done = "success", error = "error" }

-- A node's card (web `NODE_LOOK`): a hairline ring and elevation 1 lifting
-- to 2 on hover; running, the AI ring (its middle colour, docs/Gaps.md)
-- and glow; error, the danger ring.
local function look(status: Status, props: { [any]: any })
	props.bg = "$horizon.color.surface"
	props.rounded = "$horizon.radius.card"
	if status == "running" then
		props.border = 1
		props.border_over = true
		props.border_color = "$horizon.depth.ai_ring"
		props.shadow = "$horizon.shadow.ai_glow"
		props.inset_shadow = "$horizon.inset.ai_glow"
		return
	end
	props.outline = 1
	props.outline_offset = 0
	props.outline_color = if status == "error" then "$horizon.depth.ring_danger" else "$horizon.color.line"
	props.shadow = "$horizon.shadow.elevation1"
	props.inset_shadow = "$horizon.inset.elevation1"
	props.hover = { shadow = "$horizon.shadow.elevation2", inset_shadow = "$horizon.inset.elevation2" }
end

local function followers(id: string, layout: Layout, by_id: { [string]: Node_ }, edges: { Edge }): string
	local names = {}
	for _, t in layout.next[id] do
		local label
		for _, e in edges do
			if e.from == id and e.to == t then
				label = e.label
				break
			end
		end
		table.insert(names, by_id[t].label .. (if label then ` ({label})` else ""))
	end
	return if #names == 0 then "No next steps" else "Next: " .. table.concat(names, ", ")
end

-- The graph's dot grid (web `hz-grid-bg`): a dot of `grid_dot` radius in
-- the middle of every `grid` square tile, from the top left.
local function dots(c: any, w: number, h: number)
	local step, r = pt("$horizon.flow.grid"), pt("$horizon.flow.grid_dot")
	local y = step / 2 -- hz-literal: the tile's middle (radial-gradient's centre)
	while y < h + r do
		local x = step / 2 -- hz-literal: the tile's middle
		while x < w + r do
			c:circle(x, y, r, "$horizon.depth.grid_dot")
			x += step
		end
		y += step
	end
end

M.Graph = ui.component(function(props: Props): Node
	local nodes = props.nodes or {}
	local edges = props.edges or {}
	local direction: Direction = props.direction or "vertical"
	local layout = M.layout(nodes, edges, direction)
	local by_id: { [string]: Node_ } = {}
	for _, n in nodes do
		by_id[n.id] = n
	end
	local node_w, node_h = pt("$horizon.flow.node_w"), pt("$horizon.flow.node_h")

	-- The connectors, made once: the rounded elbow and its arrowhead; into
	-- a running node, dashed in the AI hue.
	local corner, head, stroke = pt("$horizon.flow.corner"), pt("$horizon.flow.arrow"), pt("$horizon.flow.stroke")
	local dash = { pt("$horizon.flow.dash"), pt("$horizon.flow.dash_gap") }
	local drawn = {}
	local flowing = false
	for _, e in layout.edges do
		local into = by_id[e.edge.to].status == "running"
		flowing = flowing or into
		table.insert(drawn, { path = M.rounded_path(e.points, corner), head = arrow(e.points, head), flowing = into })
	end

	-- The dashes move one period toward the target each `flow.period` (web
	-- `hz-animate-flow`): only while a node runs and motion isn't reduced.
	local phase = ui.use_state(0)
	ui.effect(function()
		if not flowing or ui.prefers.reduced_motion:get() then
			phase:set(0)
			return
		end
		local moving = anime.animate(phase, {
			value = { 0, -(dash[1] + dash[2]) }, -- hz-literal: the dash pair's second (gap) by index
			duration = ui.theme.get("horizon.flow.period") :: number,
			ease = "linear",
			loop = true,
		})
		ui.on_cleanup(function()
			moving:cancel()
		end)
	end)

	local box: { [any]: any } = {
		role = "group",
		label = "Workflow",
		focus_group = "both",
		relative = true,
		shrink = 0,
		w = layout.width,
		h = layout.height,
		ui.canvas {
			absolute = true,
			left = 0,
			top = 0,
			w = layout.width,
			h = layout.height,
			pointer_events = "none",
			aria_hidden = true,
			draw = function(c)
				local offset = if flowing then phase:get() else 0
				for _, d in drawn do
					local color = if d.flowing then "$horizon.color.ai_2" else "$horizon.color.line_strong"
					c:stroke(d.path, color, stroke, {
						cap = "round",
						dash = if d.flowing then dash else nil,
						dash_offset = if d.flowing then offset else nil,
					})
					c:fill(d.head, color)
				end
			end,
		},
	}

	-- Edge labels: a chip centred on its point (web `-translate-x-1/2
	-- -translate-y-1/2 rounded-hz-chip bg-hz-surface px-1.5 text-hz-xs
	-- ring-1 ring-hz-line`), in a node-wide box centred there.
	local line = pt("$horizon.text.xs.line")
	for _, e in layout.edges do
		if e.label and e.edge.label then
			table.insert(
				box,
				ui.row {
					absolute = true,
					left = e.label[1] - node_w / 2, -- hz-literal: centred (the web's -50%)
					top = e.label[2] - line / 2, -- hz-literal: centred (the web's -50%)
					w = node_w,
					h = line,
					justify = "center",
					items = "center",
					pointer_events = "none",
					aria_hidden = true,
					ui.row {
						px = "$horizon.space.6",
						rounded = "$horizon.radius.chip",
						bg = "$horizon.color.surface",
						outline = 1,
						outline_offset = 0,
						outline_color = "$horizon.color.line",
						control.text {
							e.edge.label,
							literal = true,
							font = "$horizon.font.sans",
							text_size = "$horizon.text.xs.size",
							line_height = "$horizon.text.xs.line",
							color = "$horizon.color.fg_muted",
						},
					},
				}
			)
		end
	end

	-- The nodes, in visual order (the focus order).
	local refs: { [string]: any } = {}
	for _, row in layout.rows do
		for _, id in row do
			local node = by_id[id]
			local p = layout.placed[id]
			local status: Status = node.status or "idle"
			local kind: Kind = node.kind or "tool"
			local chip = KIND_CHIP[kind]
			local ref = ui.ref()
			refs[id] = ref
			local details = {}
			if node.detail then
				table.insert(details, node.detail)
			end
			table.insert(details, M.STATUS_TEXT[status])
			local card: { [any]: any } = {
				ref = ref,
				id = `flow-node-{id}`,
				role = "button",
				label = `{KIND_TEXT[kind]}: {node.label}, {table.concat(details, ", ")}`,
				description = followers(id, layout, by_id, edges),
				focusable = true,
				focus = control.ring,
				cursor = "pointer",
				absolute = true,
				left = p.x,
				top = p.y,
				w = node_w,
				h = node_h,
				px = "$horizon.space.12",
				gap = "$horizon.space.10",
				items = "center",
				on_click = function()
					if props.on_node_click then
						props.on_node_click(id)
					end
				end,
				on_key = function(e): boolean
					if e.alt or e.ctrl or e.meta or e.cmd then
						return false
					end
					local move = M.move(e.key, direction)
					if not move then
						return false
					end
					local target = M.target(layout, id, move)
					local el = if target then refs[target]:get() else nil
					if el then
						el:focus()
					end
					return true
				end,
				ui.row {
					w = "$horizon.flow.chip",
					h = "$horizon.flow.chip",
					shrink = 0,
					justify = "center",
					items = "center",
					rounded = "$horizon.radius.key",
					bg = chip.fill,
					aria_hidden = true,
					icons.svg(KIND_ICON[kind], { tint = chip.glyph }),
				},
				ui.column {
					grow = 1,
					min_w = 0,
					font = "$horizon.font.sans",
					control.text {
						node.label,
						literal = true,
						truncate = true,
						text_size = "$horizon.text.base.size",
						line_height = "$horizon.text.base.line",
						weight = "$horizon.weight.medium",
						color = "$horizon.color.fg",
					},
					if node.detail
						then control.text {
							node.detail,
							literal = true,
							truncate = true,
							text_size = "$horizon.text.sm.size",
							line_height = "$horizon.text.sm.line",
							color = "$horizon.color.fg_muted",
						}
						else nil,
				},
				-- The dot on the first line's middle, 12 from the top (web
				-- `self-start pt-3`).
				ui.column {
					self = "start",
					pt = "$horizon.space.12",
					shrink = 0,
					aria_hidden = true,
					ui.row {
						h = "$horizon.text.base.line",
						items = "center",
						HzStatusDot { status = DOT[status] :: any },
					},
				},
			}
			look(status, card)
			table.insert(box, ui.row(card))
		end
	end

	-- The well (web `rounded-hz-card bg-hz-surface ring-1 ring-hz-line
	-- hz-grid-bg`): the drawing centred, scrolling sideways when wider.
	return ui.column {
		relative = true,
		overflow = "hidden",
		items = "center",
		rounded = "$horizon.radius.card",
		bg = "$horizon.color.surface",
		outline = 1,
		outline_offset = 0,
		outline_color = "$horizon.color.line",
		ui.canvas {
			absolute = true,
			left = 0,
			top = 0,
			right = 0,
			bottom = 0,
			pointer_events = "none",
			aria_hidden = true,
			draw = dots,
		},
		ui.scroll_x { w = layout.width, max_w = "100%", h = layout.height, ui.div(box) },
	}
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return M.Graph(props)
	end,
})
