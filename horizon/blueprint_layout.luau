-- HzBlueprint's layout and rules: horizon-ui's components/ai/blueprintLayout.ts
-- ported line for line (as horizon-native's HzBlueprintLayout.swift and
-- horizon-gpui's blueprint_layout.rs are), so every runtime draws the same
-- diagram, plus the web Blueprint's rules outside the layout (native
-- `HzBlueprintLogic`): flow state, summary, breadcrumb, fit, zoom, focus.
--
-- One level of a nested diagram, laid out as layered blocks. The open level
-- (the whole diagram, or one group) is laid out along a base direction: left
-- to right on a wide canvas, top to bottom on a narrow one. Each group inside
-- it is a block laid out the other way, and so on down, so groups stay
-- compact. Within a level, items (nodes and blocks) are ranked by the longest
-- path through the edges between them (cycles broken at DFS back edges), and
-- each item is moved across the flow to line up with the nodes that point at
-- it, so most edges run straight. Edges that leave the open level end at
-- ports: "from X" before the level, "to Y" after it.
--
-- Every number here is blueprintLayout.ts's (or Blueprint.tsx's), a literal
-- there too: these are the measured contract (a2ui agent-components.md), not
-- styles. Step indices are 1-based (CONTRACT.md); the web's are from 0.

export type Kind = "agent" | "service" | "stream" | "function" | "store" | "library" | "external"
export type EdgeKind = "data" | "async" | "dependency"
export type BNode = { id: string, label: string, detail: string?, kind: Kind?, group: string? }
export type BGroup = { id: string, label: string, parent: string? }
export type BEdge = { from: string, to: string, label: string?, kind: EdgeKind? }
export type BStep = { from: string, to: string, text: string }
export type BFlow = { id: string, label: string, steps: { BStep } }
export type Box = { x: number, y: number, w: number, h: number }
export type Dir = "h" | "v"
export type Margin = { x: number, top: number, bottom: number }
export type LaidNode = { vid: string, box: Box, node: BNode }
-- `count` is everything inside (nodes and groups, the label's number); `nodes` the nodes alone.
export type LaidGroup = {
	vid: string,
	box: Box,
	group: BGroup,
	depth: number,
	count: number,
	nodes: number,
	collapsed: boolean,
}
export type LaidPort = { vid: string, box: Box, dir: "in" | "out", label: string }
-- A path step for a canvas: `move`/`line` to (x, y), `quad` through (cx, cy) to (x, y).
export type PathOp = { op: "move" | "line" | "quad", x: number, y: number, cx: number?, cy: number? }
export type LaidEdge = {
	-- `<from vid>><to vid>`: one drawn edge, which may stand for several edges between collapsed groups.
	key: string,
	from: string,
	to: string,
	-- The web's SVG path data (roundedPath), and the same path as canvas steps.
	d: string,
	ops: { PathOp },
	-- The route's corner points before rounding.
	points: { { number } },
	label: { x: number, y: number, text: string }?,
	kind: EdgeKind,
	members: { BEdge },
}
export type Layout = {
	nodes: { LaidNode },
	groups: { LaidGroup },
	ports: { LaidPort },
	edges: { LaidEdge },
	-- Boxes of the open level's top items, for the minimap.
	outline: { Box },
	width: number,
	height: number,
	-- The drawn item each node is part of at this level (none outside it),
	-- and the ports drawn: `M.visual_of` reads them.
	inside: { [string]: string },
	port_vids: { [string]: boolean },
}
export type Options = {
	nodes: { BNode },
	groups: { BGroup },
	edges: { BEdge },
	-- Id of the open group, or "" for the whole diagram.
	level: string,
	narrow: boolean,
	-- Canvas padding around the content.
	margin: Margin,
}

local M = {}

-- hz-literal: blueprintLayout.ts's constants (literals there too).
M.NODE_MIN_W = 124
M.NODE_H = 52
local GAP = { h = 40, v = 44 }
local CROSS_GAP = 20
-- How far apart an edge and its reverse twin run.
local TWIN_GAP = 10
local PAD = { top = 34, side = 12, bottom = 12 }
local PORT_H = 26
local CORNER = 8
local GUARD = 64

-- A string's length as JS counts it (UTF-16 units; one per character here).
local function len(s: string): number
	return utf8.len(s) or #s
end

-- JS `Math.round`: halves go up.
-- hz-literal: a half.
local function round(v: number): number
	return math.floor(v + 0.5)
end
M.round = round

-- hz-literal: a node is as wide as its text needs (13px label, 11px mono detail),
-- plus its kind chip (28 + 9 gap) and 10px sides; 124 to 200px (blueprintLayout.ts cardWidth).
local function card_width(label: string, detail: string, chip: boolean?): number
	return math.min(
		200,
		math.max(M.NODE_MIN_W, math.ceil(math.max(len(label) * 7.3, len(detail) * 6.6) + 20 + (if chip then 37 else 18)))
	)
end

-- hz-literal: edge chips are 11px text with 6px padding; Inter averages about 6px a character
-- at that size (blueprintLayout.ts chipWidth, portWidth).
function M.chip_width(text: string): number
	return math.ceil(len(text) * 6 + 12)
end
local function port_width(label: string, icon: boolean): number
	return math.ceil(len(label) * 6 + 22 + (if icon then 16 else 0))
end

-- An ordered map (JS `Map`: iteration in insertion order).
type OMap<V> = { keys: { string }, vals: { [string]: V } }
local function omap<V>(): OMap<V>
	return { keys = {}, vals = {} }
end
local function oset<V>(m: OMap<V>, k: string, v: V)
	if m.vals[k] == nil then
		table.insert(m.keys, k)
	end
	m.vals[k] = v
end

local function flip(d: Dir): Dir
	return if d == "h" then "v" else "h"
end

-- hz-literal: halves.
local function centre(b: Box): (number, number)
	return b.x + b.w / 2, b.y + b.h / 2
end

-- A number as JS writes it into a string (`-0` as `0`).
local function js(v: number): string
	if v == 0 then
		return "0"
	end
	if v == math.floor(v) and math.abs(v) < 1e15 then -- hz-literal: past it, JS writes exponents
		return string.format("%d", v)
	end
	return tostring(v)
end

M.num = js

-- hz-literal: `+(v).toFixed(2)`, two decimals.
local function fixed(v: number): number
	return tonumber(string.format("%.2f", v)) :: number
end

-- Rounded polyline (lib/roundedPath.ts): each interior corner becomes a
-- quadratic curve that starts and ends `r` away (or half a segment).
-- hz-literal: halves of the segments.
function M.rounded_path(points: { { number } }, r: number): (string, { PathOp })
	local pts: { { number } } = {}
	for i, p in points do
		if i == 1 or p[1] ~= points[i - 1][1] or p[2] ~= points[i - 1][2] then
			table.insert(pts, p)
		end
	end
	if #pts < 2 then
		return "", {}
	end
	local d = { `M{js(pts[1][1])} {js(pts[1][2])}` }
	local ops: { PathOp } = { { op = "move", x = pts[1][1], y = pts[1][2] } }
	for i = 2, #pts - 1 do
		local ax, ay = pts[i - 1][1], pts[i - 1][2]
		local bx, by = pts[i][1], pts[i][2]
		local cx, cy = pts[i + 1][1], pts[i + 1][2]
		local la = math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
		local lc = math.sqrt((cx - bx) ^ 2 + (cy - by) ^ 2)
		local k = math.min(r, la / 2, lc / 2)
		local x1, y1 = fixed(bx + ((ax - bx) / la) * k), fixed(by + ((ay - by) / la) * k)
		local x2, y2 = fixed(bx + ((cx - bx) / lc) * k), fixed(by + ((cy - by) / lc) * k)
		table.insert(d, ` L{js(x1)} {js(y1)} Q{js(bx)} {js(by)} {js(x2)} {js(y2)}`)
		table.insert(ops, { op = "line", x = x1, y = y1 })
		table.insert(ops, { op = "quad", cx = bx, cy = by, x = x2, y = y2 })
	end
	local last = pts[#pts]
	table.insert(d, ` L{js(last[1])} {js(last[2])}`)
	table.insert(ops, { op = "line", x = last[1], y = last[2] })
	return table.concat(d), ops
end

-- Points of an orthogonal route from box `s` to box `t`: straight where they
-- overlap across the line, an elbow when `t` lies ahead along the base
-- direction, an L that comes back into `t`'s near side otherwise. `shift`
-- moves a straight edge sideways, so an edge and its reverse twin run side by
-- side instead of on top of each other.
-- hz-literal: overlaps of 24 and 16 make a straight edge; halves (blueprintLayout.ts route).
local function route(s: Box, t: Box, dir: Dir, shift: number): { { number } }
	local scx, scy = centre(s)
	local tcx, tcy = centre(t)
	local ox = math.min(s.x + s.w, t.x + t.w) - math.max(s.x, t.x)
	local oy = math.min(s.y + s.h, t.y + t.h) - math.max(s.y, t.y)
	if ox >= 24 then
		local x = round(math.max(s.x, t.x) + ox / 2) + shift
		return if t.y >= s.y + s.h then { { x, s.y + s.h }, { x, t.y } } else { { x, s.y }, { x, t.y + t.h } }
	end
	if oy >= 16 then
		local y = round(math.max(s.y, t.y) + oy / 2) + shift
		return if t.x >= s.x + s.w then { { s.x + s.w, y }, { t.x, y } } else { { s.x, y }, { t.x + t.w, y } }
	end
	if dir == "h" then
		if t.x >= s.x + s.w then
			local mx = round((s.x + s.w + t.x) / 2)
			return { { s.x + s.w, scy }, { mx, scy }, { mx, tcy }, { t.x, tcy } }
		end
		local sx = if tcx < scx then s.x else s.x + s.w
		return { { sx, scy }, { tcx, scy }, { tcx, if scy > tcy then t.y + t.h else t.y } }
	end
	if t.y >= s.y + s.h then
		local my = round((s.y + s.h + t.y) / 2)
		return { { scx, s.y + s.h }, { scx, my }, { tcx, my }, { tcx, t.y } }
	end
	local sy = if tcy < scy then s.y else s.y + s.h
	return { { scx, sy }, { scx, tcy }, { if scx > tcx then t.x + t.w else t.x, tcy } }
end

type Block = {
	w: number,
	h: number,
	-- Every drawn box inside, relative to the block.
	boxes: OMap<Box>,
	items: { { item: Item, x: number, y: number } },
}
type Item = { vid: string, w: number, h: number, block: Block? }
type Drawn = { from: string, to: string, members: { BEdge } }
type Local = { from: string, to: string, members: { BEdge }, a: Item, b: Item }

-- The web's `layoutBlueprint`.
function M.layout(opts: Options): Layout
	local nodes, groups, edges, level, narrow, margin =
		opts.nodes, opts.groups, opts.edges, opts.level, opts.narrow, opts.margin
	local group_by_id: { [string]: BGroup } = {}
	for _, g in groups do
		group_by_id[g.id] = g
	end
	local function parent_of(gid: string?): string
		if gid and gid ~= "" and group_by_id[gid] then
			return group_by_id[gid].parent or ""
		end
		return ""
	end
	local function container_of(n: BNode): string
		return if n.group and n.group ~= "" and group_by_id[n.group] then n.group else ""
	end
	-- Whether container `c` sits at or below `ancestor` ("" is the root).
	local function within(c: string, ancestor: string): boolean
		local cur = c
		for _ = 1, GUARD do
			if cur == ancestor then
				return true
			end
			if cur == "" then
				return false
			end
			cur = parent_of(cur)
		end
		return false
	end
	local function depth_of(gid: string): number
		local d, cur = 0, gid
		while cur ~= "" and d < GUARD do
			d += 1
			cur = parent_of(cur)
		end
		return d
	end
	-- On a narrow canvas the overview shows its groups closed; opening one shows its insides.
	local function collapsed(gid: string): boolean
		return narrow and level == "" and parent_of(gid) == ""
	end
	local node_by_id: { [string]: BNode } = {}
	for _, n in nodes do
		node_by_id[n.id] = n
	end

	-- The drawn item a node is part of at this level, or nil when it is outside the open level.
	local function inside(node_id: string): string?
		local n = node_by_id[node_id]
		if not n or not within(container_of(n), level) then
			return nil
		end
		local vid = `n:{n.id}`
		local cur = container_of(n)
		while cur ~= level and cur ~= "" do
			if collapsed(cur) then
				vid = `g:{cur}`
			end
			cur = parent_of(cur)
		end
		return vid
	end

	-- Drawn edges: endpoints mapped to drawn items; edges leaving the level end at a port per outside node.
	local port_labels = omap() :: OMap<{ dir: "in" | "out", label: string }>
	local drawn = omap() :: OMap<Drawn>
	for _, e in edges do
		local a, b = inside(e.from), inside(e.to)
		if (not a and not b) or not node_by_id[e.from] or not node_by_id[e.to] then
			continue
		end
		local from, to = a, b
		if not from then
			from = `p:in:{e.from}`
			oset(port_labels, from, { dir = "in", label = `from {node_by_id[e.from].label}` })
		end
		if not to then
			to = `p:out:{e.to}`
			oset(port_labels, to, { dir = "out", label = `to {node_by_id[e.to].label}` })
		end
		if from == to then
			continue
		end
		local key = `{from}>{to}`
		local entry = drawn.vals[key] or { from = from :: string, to = to :: string, members = {} }
		table.insert(entry.members, e)
		oset(drawn, key, entry)
	end
	local drawn_edges: { Drawn } = {}
	for _, k in drawn.keys do
		table.insert(drawn_edges, drawn.vals[k])
	end
	local function label_of(members: { BEdge }): string?
		for _, m in members do
			if m.label and m.label ~= "" then
				return m.label
			end
		end
		return nil
	end

	local base_dir: Dir = if narrow then "v" else "h"

	-- hz-literal: halves, the 12 of a chip's sides and the 72 two stacked chips need (blueprintLayout.ts).
	local function layout_container(cid: string, dir: Dir): Block
		local items: { Item } = {}
		-- Items in first-appearance order: groups where their first node appears, then nodes.
		local seen: { [string]: boolean } = {}
		local function push(it: Item)
			if not seen[it.vid] then
				seen[it.vid] = true
				table.insert(items, it)
			end
		end
		for _, vid in port_labels.keys do
			local p = port_labels.vals[vid]
			if cid == level and p.dir == "in" then
				push { vid = vid, w = port_width(p.label, true), h = PORT_H }
			end
		end
		for _, n in nodes do
			local c = container_of(n)
			if not within(c, cid) then
				continue
			end
			if c == cid then
				push { vid = `n:{n.id}`, w = card_width(n.label, n.detail or "", true), h = M.NODE_H }
				continue
			end
			-- The child group of `cid` that holds this node.
			local child = c
			while parent_of(child) ~= cid do
				child = parent_of(child)
			end
			local vid = `g:{child}`
			if seen[vid] then
				continue
			end
			if collapsed(child) then
				push { vid = vid, w = card_width(group_by_id[child].label, "00 nodes"), h = M.NODE_H }
			else
				local inner = layout_container(child, flip(dir))
				push { vid = vid, w = inner.w + PAD.side * 2, h = inner.h + PAD.top + PAD.bottom, block = inner }
			end
		end
		for _, g in groups do
			-- Empty groups still show, after the rest.
			if parent_of(g.id) == cid and g.parent ~= g.id and not seen[`g:{g.id}`] then
				local inner = if collapsed(g.id) then nil else layout_container(g.id, flip(dir))
				if inner then
					push {
						vid = `g:{g.id}`,
						w = math.max(inner.w + PAD.side * 2, M.NODE_MIN_W),
						h = inner.h + PAD.top + PAD.bottom,
						block = inner,
					}
				else
					push { vid = `g:{g.id}`, w = card_width(g.label, ""), h = M.NODE_H }
				end
			end
		end
		for _, vid in port_labels.keys do
			local p = port_labels.vals[vid]
			if cid == level and p.dir == "out" then
				push { vid = vid, w = port_width(p.label, false), h = PORT_H }
			end
		end
		local index: { [Item]: number } = {}
		for i, it in items do
			index[it] = i
		end
		-- Which item holds a drawn item; its box inside that item (relative).
		local holder: { [string]: Item } = {}
		local rel_box: { [string]: Box } = {}
		for _, it in items do
			holder[it.vid] = it
			rel_box[it.vid] = { x = 0, y = 0, w = it.w, h = it.h }
			local block = it.block
			if block then
				for _, vid in block.boxes.keys do
					local b = block.boxes.vals[vid]
					holder[vid] = it
					rel_box[vid] = { x = b.x + PAD.side, y = b.y + PAD.top, w = b.w, h = b.h }
				end
			end
		end
		local loc: { Local } = {}
		for _, e in drawn_edges do
			if holder[e.from] and holder[e.to] and holder[e.from] ~= holder[e.to] then
				table.insert(loc, { from = e.from, to = e.to, members = e.members, a = holder[e.from], b = holder[e.to] })
			end
		end
		-- Rank by longest path, dropping DFS back edges.
		local out: { [Item]: { Item } } = {}
		local fwd: { [Item]: { Item } } = {}
		for _, i in items do
			out[i] = {}
			fwd[i] = {}
		end
		for _, e in loc do
			if not table.find(out[e.a], e.b) then
				table.insert(out[e.a], e.b)
			end
		end
		local state: { [Item]: number } = {}
		local order: { Item } = {}
		local function visit(i: Item)
			state[i] = 1
			for _, t in out[i] do
				if state[t] == 1 then
					continue
				end
				table.insert(fwd[i], t)
				if not state[t] then
					visit(t)
				end
			end
			state[i] = 2
			table.insert(order, i)
		end
		for _, i in items do
			if not state[i] then
				visit(i)
			end
		end
		local rank: { [Item]: number } = {}
		for _, i in items do
			rank[i] = 0
		end
		for k = #order, 1, -1 do
			local i = order[k]
			for _, t in fwd[i] do
				rank[t] = math.max(rank[t], rank[i] + 1)
			end
		end
		local top = 0
		for _, i in items do
			top = math.max(top, rank[i])
		end
		-- Ranks from 0, as the web's: `ranks[r + 1]` holds rank r.
		local ranks: { { Item } } = {}
		for r = 1, top + 1 do
			ranks[r] = {}
		end
		for _, i in items do
			table.insert(ranks[rank[i] + 1], i)
		end

		local function main(b: { w: number, h: number }): number
			return if dir == "h" then b.w else b.h
		end
		local function cross(b: { w: number, h: number }): number
			return if dir == "h" then b.h else b.w
		end
		local function cross_of(b: Box): number
			return if dir == "h" then b.y + b.h / 2 else b.x + b.w / 2 -- hz-literal: halves
		end
		-- Main-axis gap after each rank: room for the labels of the edges that cross it.
		local rank_size: { number } = {}
		local gaps: { number } = {}
		for ri, row in ranks do
			local size = 0
			for _, it in row do
				size = math.max(size, main(it))
			end
			rank_size[ri] = size
			local r = ri - 1
			local g: number = GAP[dir]
			for _, e in loc do
				local text = label_of(e.members)
				local ra, rb = rank[e.a], rank[e.b]
				if not text or math.min(ra, rb) ~= r or math.max(ra, rb) ~= r + 1 then
					continue
				end
				if dir == "h" then
					g = math.max(
						g,
						M.chip_width(text) + 12 -- hz-literal: a chip's sides
							- (if e.a.block then PAD.side else 0) - (if e.b.block then PAD.side else 0)
					)
				else
					-- A labelled edge and its labelled reverse share the gap: room for two chips, one above the other.
					for _, o in loc do
						if o.a == e.b and o.b == e.a and label_of(o.members) then
							g = math.max(g, 72) -- hz-literal: two chips stacked
							break
						end
					end
				end
			end
			gaps[ri] = g
		end

		-- Cross positions: each rank in barycentre order, each item pulled in line with the items that point at it.
		local placed_cross: { [Item]: number } = {}
		local function abs_cross(vid: string): number
			return placed_cross[holder[vid]] + cross_of(rel_box[vid])
		end
		for _, row in ranks do
			local want: { [Item]: number } = {}
			for _, it in row do
				local sum, count = 0, 0
				for _, e in loc do
					if e.b == it and placed_cross[e.a] ~= nil then
						sum += abs_cross(e.from) - cross_of(rel_box[e.to])
						count += 1
					end
				end
				if count > 0 then
					want[it] = sum / count
				end
			end
			table.sort(row, function(p: Item, q: Item): boolean
				local kp, kq = want[p] or math.huge, want[q] or math.huge
				if kp ~= kq then
					return kp < kq
				end
				return index[p] < index[q]
			end)
			local stop = -math.huge
			for _, it in row do
				local w = want[it]
				local pos = if stop == -math.huge
					then (w or 0)
					else math.max(w or (stop + CROSS_GAP), stop + CROSS_GAP)
				placed_cross[it] = pos
				stop = pos + cross(it)
			end
		end
		local min_cross = 0
		for _, v in placed_cross do
			min_cross = math.min(min_cross, v)
		end

		local placed: { { item: Item, x: number, y: number } } = {}
		local at = 0
		for ri, row in ranks do
			for _, it in row do
				local m = at + (rank_size[ri] - main(it)) / 2 -- hz-literal: centred
				local c = placed_cross[it] - min_cross
				table.insert(placed, { item = it, x = if dir == "h" then m else c, y = if dir == "h" then c else m })
			end
			at += rank_size[ri] + (if ri < #ranks then gaps[ri] else 0)
		end
		local boxes = omap() :: OMap<Box>
		local w, h = 0, 0
		for _, p in placed do
			local item, x, y = p.item, p.x, p.y
			oset(boxes, item.vid, { x = x, y = y, w = item.w, h = item.h })
			local block = item.block
			if block then
				for _, vid in block.boxes.keys do
					local b = block.boxes.vals[vid]
					oset(boxes, vid, { x = x + PAD.side + b.x, y = y + PAD.top + b.y, w = b.w, h = b.h })
				end
			end
			w = math.max(w, x + item.w)
			h = math.max(h, y + item.h)
		end
		return { w = w, h = h, boxes = boxes, items = placed }
	end

	local root = layout_container(level, base_dir)
	local abs: { [string]: Box } = {}
	for _, vid in root.boxes.keys do
		local b = root.boxes.vals[vid]
		abs[vid] = { x = b.x + margin.x, y = b.y + margin.top, w = b.w, h = b.h }
	end

	local laid_nodes: { LaidNode } = {}
	local laid_groups: { LaidGroup } = {}
	local laid_ports: { LaidPort } = {}
	local function nodes_in(gid: string): number
		local n = 0
		for _, node in nodes do
			if within(container_of(node), gid) then
				n += 1
			end
		end
		return n
	end
	local function count_in(gid: string): number
		local n = nodes_in(gid)
		for _, g in groups do
			if g.id ~= gid and within(g.id, gid) then
				n += 1
			end
		end
		return n
	end
	for _, vid in root.boxes.keys do
		local box = abs[vid]
		local kind = string.sub(vid, 1, 2) -- hz-literal: the vid's `n:`, `g:` or `p:`
		if kind == "n:" then
			table.insert(laid_nodes, { vid = vid, box = box, node = node_by_id[string.sub(vid, 3)] }) -- hz-literal: past `n:`
		elseif kind == "g:" then
			local g = group_by_id[string.sub(vid, 3)] -- hz-literal: past `g:`
			table.insert(laid_groups, {
				vid = vid,
				box = box,
				group = g,
				depth = depth_of(g.id),
				count = count_in(g.id),
				nodes = nodes_in(g.id),
				collapsed = collapsed(g.id),
			})
		else
			local p = port_labels.vals[vid]
			table.insert(laid_ports, { vid = vid, box = box, dir = p.dir, label = p.label })
		end
	end
	-- Outer groups first, so inner ones draw over them (a stable sort, as JS's).
	local at_: { [LaidGroup]: number } = {}
	for i, g in laid_groups do
		at_[g] = i
	end
	table.sort(laid_groups, function(a: LaidGroup, b: LaidGroup): boolean
		if a.depth ~= b.depth then
			return a.depth < b.depth
		end
		return at_[a] < at_[b]
	end)

	local laid_edges: { LaidEdge } = {}
	for _, e in drawn_edges do
		local twin = drawn.vals[`{e.to}>{e.from}`] ~= nil
		local shift = if twin then (if e.from < e.to then -TWIN_GAP else TWIN_GAP) else 0
		local pts = route(abs[e.from], abs[e.to], base_dir, shift)
		local text = label_of(e.members)
		local label = nil
		if text then
			-- hz-literal: on the longest segment: its middle, or a third of the way along for twins
			-- (which run opposite ways), so their two chips sit at opposite ends.
			local f = if twin then 0.3 else 0.5
			local best, at = 0, pts[1]
			for i = 2, #pts do
				local seg = math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2)
				if seg > best then
					best = seg
					at = {
						pts[i - 1][1] + (pts[i][1] - pts[i - 1][1]) * f,
						pts[i - 1][2] + (pts[i][2] - pts[i - 1][2]) * f,
					}
				end
			end
			label = { x = at[1], y = at[2], text = text }
		end
		local d, ops = M.rounded_path(pts, CORNER)
		table.insert(laid_edges, {
			key = `{e.from}>{e.to}`,
			from = e.from,
			to = e.to,
			d = d,
			ops = ops,
			points = pts,
			label = label,
			kind = e.members[1].kind or "data",
			members = e.members,
		})
	end

	local outline: { Box } = {}
	for _, p in root.items do
		local b = abs[p.item.vid]
		if b then
			table.insert(outline, b)
		end
	end
	local inside_of: { [string]: string } = {}
	for _, node in nodes do
		inside_of[node.id] = inside(node.id)
	end
	local port_vids: { [string]: boolean } = {}
	for _, vid in port_labels.keys do
		port_vids[vid] = true
	end

	return {
		nodes = laid_nodes,
		groups = laid_groups,
		ports = laid_ports,
		edges = laid_edges,
		outline = outline,
		inside = inside_of,
		port_vids = port_vids,
		width = root.w + margin.x * 2, -- hz-literal: both sides
		height = root.h + margin.top + margin.bottom,
	}
end

-- The drawn item standing for a node at this level: itself, a collapsed
-- group, a port, or nil when it is hidden (the web layout's `visualOf`).
function M.visual_of(layout: Layout, node_id: string, end_: "from" | "to"): string?
	local v = layout.inside[node_id]
	if v then
		return v
	end
	local port = `p:{if end_ == "from" then "in" else "out"}:{node_id}`
	return if layout.port_vids[port] then port else nil
end

-- ---- The Blueprint's rules outside the layout (web Blueprint.tsx; native HzBlueprintLogic) ----

export type View = { zoom: number, x: number, y: number }
export type EdgeState = "off" | "past" | "cur" | "next"

-- hz-literal: Blueprint.tsx ZOOM, NARROW_BELOW, the margins and canvas heights (literals there).
M.MIN_ZOOM = 0.4
M.MAX_ZOOM = 2
-- The zoom buttons' factor.
M.ZOOM_STEP = 1.2
-- Narrower than this the Blueprint shows one level at a time, top to bottom.
M.NARROW_BELOW = 560
-- The canvas padding: 16 (narrow 14) at the sides and top, 44 below (room for the legend or zoom pill).
function M.margin(narrow: boolean): Margin
	return if narrow then { x = 14, top = 14, bottom = 44 } else { x = 16, top = 16, bottom = 44 }
end
-- The canvas height: `height`, else 420 (narrow 380).
function M.canvas_height(height: number?, narrow: boolean): number
	return height or (if narrow then 380 else 420)
end

function M.clamp_zoom(z: number): number
	return math.min(M.MAX_ZOOM, math.max(M.MIN_ZOOM, z))
end

-- The flow shown: `id`'s, else the first.
function M.flow(flows: { BFlow }, id: string?): BFlow?
	for _, f in flows do
		if f.id == id then
			return f
		end
	end
	return flows[1]
end

-- `step` (1-based) clamped to the flow's steps.
function M.step_index(step: number, steps: { BStep }): number
	return if #steps == 0 then 1 else math.min(math.max(1, step), #steps)
end

-- The state of each drawn edge (by its key) at step `index`: past steps, the
-- current one and the next; several steps on one drawn edge show the
-- current, else past over next.
function M.edge_states(layout: Layout, steps: { BStep }, index: number): { [string]: EdgeState }
	local states: { [string]: EdgeState } = {}
	for i, s in steps do
		local key = `{M.visual_of(layout, s.from, "from") or "undefined"}>{M.visual_of(layout, s.to, "to") or "undefined"}`
		local st: EdgeState = if i < index then "past" elseif i == index then "cur" else "next"
		local was = states[key]
		if not was or st == "cur" or (st == "past" and was == "next") then
			states[key] = st
		end
	end
	return states
end

-- The drawn items the current step joins (they get the accent ring).
function M.lit(layout: Layout, step: BStep?): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if step then
		local a, b = M.visual_of(layout, step.from, "from"), M.visual_of(layout, step.to, "to")
		if a then
			out[a] = true
		end
		if b then
			out[b] = true
		end
	end
	return out
end

-- The current step's edge label (the step bar's chip).
function M.chip(edges: { BEdge }, step: BStep?): string?
	if not step then
		return nil
	end
	for _, e in edges do
		if e.from == step.from and e.to == step.to then
			return if e.label and e.label ~= "" then e.label else nil
		end
	end
	return nil
end

-- "1 node", "3 nodes".
function M.count(n: number, one: string, many: string): string
	return `{n} {if n == 1 then one else many}`
end

-- The header's subtitle: "3 groups · 8 nodes · drag to pan · ⌘ scroll to zoom · double-click a group to open it".
function M.summary(groups: number, nodes: number): string
	local parts = {}
	if groups > 0 then
		table.insert(parts, M.count(groups, "group", "groups"))
	end
	table.insert(parts, M.count(nodes, "node", "nodes"))
	table.insert(parts, "drag to pan")
	table.insert(parts, "⌘ scroll to zoom")
	if groups > 0 then
		table.insert(parts, "double-click a group to open it")
	end
	return table.concat(parts, " · ")
end

-- The open level: `level` when it names a group, else "" (the whole diagram).
function M.level(level: string?, groups: { BGroup }): string
	for _, g in groups do
		if g.id == level then
			return level :: string
		end
	end
	return ""
end

local function find_group(groups: { BGroup }, id: string?): BGroup?
	for _, g in groups do
		if g.id == id then
			return g
		end
	end
	return nil
end

-- The breadcrumb's groups, outermost first, ending at the open level.
function M.crumbs(level: string, groups: { BGroup }): { BGroup }
	local out: { BGroup } = {}
	local cur = find_group(groups, level)
	while cur and #out < GUARD do
		table.insert(out, 1, cur)
		cur = if cur.parent then find_group(groups, cur.parent) else nil
	end
	return out
end

-- The level one up from `level` ("" from a top-level group).
function M.parent(level: string, groups: { BGroup }): string
	local g = find_group(groups, level)
	return if g and g.parent then g.parent else ""
end

-- Fit: scaled down to the canvas when the level is bigger (never up), centred across, from the top.
-- hz-literal: halves.
function M.fit(layout: Layout, vw: number, vh: number): View
	local w = if vw > 0 then vw else layout.width
	local z = M.clamp_zoom(math.min(1, w / layout.width, vh / layout.height))
	return { zoom = z, x = round((w - layout.width * z) / 2), y = 0 }
end

-- `view` zoomed by `factor` about the point (`cx`, `cy`) (canvas coordinates).
function M.zoom(view: View, factor: number, cx: number, cy: number): View
	local z = M.clamp_zoom(view.zoom * factor)
	return { zoom = z, x = cx - ((cx - view.x) * z) / view.zoom, y = cy - ((cy - view.y) * z) / view.zoom }
end

-- The zoom percentage label: "99%".
-- hz-literal: a percentage.
function M.percent(zoom: number): string
	return `{round(zoom * 100)}%`
end

-- What arrow keys move between: group labels (a collapsed group's card) and nodes.
-- hz-literal: Blueprint.tsx's label box, 160 wide at most and 28 tall.
function M.focusables(layout: Layout): { { vid: string, box: Box } }
	local list = {}
	for _, g in layout.groups do
		table.insert(list, {
			vid = g.vid,
			box = if g.collapsed then g.box else { x = g.box.x, y = g.box.y, w = math.min(g.box.w, 160), h = 28 },
		})
	end
	for _, n in layout.nodes do
		table.insert(list, { vid = n.vid, box = n.box })
	end
	return list
end

-- The nearest focusable from `vid` in direction (`dx`, `dy`): ahead by more
-- than 4, scored by distance along plus twice the distance across.
-- hz-literal: halves, the 4 and the 2 (Blueprint.tsx onKeyDown).
function M.next_focus(list: { { vid: string, box: Box } }, vid: string, dx: number, dy: number): string?
	local here = nil
	for _, f in list do
		if f.vid == vid then
			here = f
		end
	end
	if not here then
		return nil
	end
	local hx, hy = here.box.x + here.box.w / 2, here.box.y + here.box.h / 2
	local best, score = nil, math.huge
	for _, f in list do
		if f.vid == here.vid then
			continue
		end
		local ex, ey = f.box.x + f.box.w / 2 - hx, f.box.y + f.box.h / 2 - hy
		local along = ex * dx + ey * dy
		if along <= 4 then
			continue
		end
		local s = along + math.abs(ex * dy + ey * dx) * 2
		if not best or s < score then
			best, score = f.vid, s
		end
	end
	return best
end

-- The view moved (not zoomed) so `b` shows 8 in from the canvas's edges, or as it was.
-- hz-literal: Blueprint.tsx reveal's 8.
function M.reveal(view: View, b: Box, vw: number, vh: number): View
	local left, top = view.x + b.x * view.zoom, view.y + b.y * view.zoom
	local right, bottom = left + b.w * view.zoom, top + b.h * view.zoom
	local dx = if left < 8 then 8 - left elseif right > vw - 8 then vw - 8 - right else 0
	local dy = if top < 8 then 8 - top elseif bottom > vh - 8 then vh - 8 - bottom else 0
	if dx == 0 and dy == 0 then
		return view
	end
	return { zoom = view.zoom, x = view.x + dx, y = view.y + dy }
end

return M
