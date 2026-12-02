-- HzBlueprint: an architecture canvas. Groups sink as wells, typed nodes
-- rise as cards, and labelled edges join them (solid data, dashed async,
-- dotted dependency). A flow walks the diagram step by step: the current
-- edge is lit, past steps stay lit and the next ones are faint (desktop:
-- horizon-native HzBlueprint, Components/AI/HzBlueprint.swift, rules
-- HorizonCore/Agent/HzBlueprintModel.swift; web: horizon-ui `Blueprint`,
-- components/ai/Blueprint.tsx; layout: blueprint_layout.luau).
--
--   HzBlueprint {
--       title = "How a reply reaches the screen",
--       nodes = { { id = "model", label = "Model", detail = "tool use", kind = "agent", group = "host" }, … },
--       groups = { { id = "host", label = "Agent host" }, … },
--       edges = { { from = "model", to = "sdk", label = "emit()" }, … },
--       flows = { { id = "render", label = "Render a reply", steps = { { from = "model", to = "sdk", text = "…" } } } },
--       step = step,               -- bindings (states) or plain values: `flow` (id), `step` (from 1), `level` (group id, "" the whole diagram)
--       on_node_click = function(id) … end,
--   }
--
-- Drag pans (a press that moves 4 points; nodes included), Cmd/Ctrl+wheel
-- and a pinch zoom at the pointer (0.4 to 2; the buttons by 1.2), fit scales
-- down only, centred across, from the top. Double-click a group or press
-- its label to open it, Escape goes up; arrow keys move between nodes and
-- group labels, + - 0 zoom and fit. Under 560 wide (measured) it shows one
-- level at a time, top to bottom, the overview's groups closed, with a
-- breadcrumb, and puts the step text over Back and Next. Full screen
-- presents the same diagram over the window. The current edge's dashes march
-- while a step is current and reduced motion is off, and stop otherwise.

local HzButton = require("@self/button")
local HzIconButton = require("@self/icon_button")
local HzMenu = require("@self/menu")
local agent = require("@self/agent_thread")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local hzDropdownMenu = require("@self/dropdown_menu").attach
local icons = require("@self/icons")
local L = require("@self/blueprint_layout")

export type Props = {
	title: string?,
	nodes: { L.BNode }?,
	groups: { L.BGroup }?,
	edges: { L.BEdge }?,
	flows: { L.BFlow }?,
	-- Bindings: the flow shown (its id; the first by default), its current
	-- step (from 1), the open level ("" the whole diagram).
	flow: any?,
	step: any?,
	level: any?,
	-- Canvas height in points: 420 by default, 380 narrow.
	height: number?,
	on_node_click: ((id: string) -> ())?,
	-- Internal: the full-screen copy, and how it closes.
	is_fullscreen: boolean?,
	on_exit: (() -> ())?,
}

-- hz-literal: Blueprint.tsx's free sizes (literals there too): the kind
-- chip `size-7` and its 16 glyph, glyphs 14 (`size-3.5`) and 12 (`size-3`),
-- edge and step chips 18 tall (`h-[18px]`), a group label 9 from the top
-- (`top-[9px]`), step dots 6 and 16 (`h-1.5 w-1.5`, `w-4`), the percent's
-- `min-w-8`, the legend's 18 samples, the minimap's 104 by 60 (padding 3),
-- the narrow zoom pill 26 with its 22 fit button, the breadcrumb's 20 up
-- button and its `-ml-1`, the flow menu's `max-w-56`, edge strokes 1.5 and
-- 2.25 with 8 arrows, the SVG dashes and the reduced-motion-off march (10
-- each 800 ms, motion.css hz-flow), the dot grid's 16 (utilities.css
-- hz-grid-bg, 1 radius dots), the 4-point drag threshold, the wheel's
-- `exp(-deltaY * 0.0025)`, the full-screen card's 24 from the window edge.
local CHIP = 28
local GLYPH = 16
local SMALL = 14
local TINY = 12
local PILL_H = 18
local LABEL_TOP = 9
local DOT = 6
local DOT_ON = 16
local PERCENT_W = 32
local SAMPLE = 18
local MAP_W, MAP_H, MAP_P = 104, 60, 3
local ZOOM_PILL, ZOOM_FIT = 26, 22
local UP, UP_PULL = 20, -4
local FLOW_MAX = 224
local STROKE, STROKE_CUR, ARROW = 1.5, 2.25, 8
local DASH = { async = { 5, 5 }, dependency = { 1.5, 4 } }
local DASH_CUR, DASH_NEXT = { 6, 4 }, { 4, 4 }
local BORDER_DASH = { 4, 4 }
local MARCH, MARCH_MS = 10, 800
local GRID, GRID_DOT = 16, 1
local DRAG = 4
local WHEEL = 0.0025
local CHIP_ROOM = 400
local MAP_ITEM_MIN, MAP_FRAME_MIN, MAP_FRAME = 2, 6, 1.5
local CHIP_NEXT, MAP_ITEM, COUNT_DIM = 0.75, 0.7, 0.7
-- (`stroke-hz-accent/45`, utilities.css hz-grid-bg's `line-strong 80%`.)
local NEXT_ALPHA, GRID_ALPHA = 0.45, 0.8
-- The legend's line samples (horizon-native's: async 3 on 3 off, dependency 2-point dots 2 apart).
local LEGEND_DASH = { async = { 3, 3 }, dependency = { 2, 2 } }
local LEGEND_DOT = 2
local HALF = 0.5
local TWICE = 2
local LABEL_BOX_W, LABEL_BOX_H = 160, 28

-- The look of a node kind (web KIND): its chip's fill and ink, glyph and name.
local KIND: { [string]: { chip: string?, ink: string, icon: icons.Name, text: string } } = {
	agent = { chip = "$horizon.depth.bp_agent", ink = "$horizon.color.ai_2", icon = "sparkles", text = "Agent" },
	service = { chip = "$horizon.color.info_tint", ink = "$horizon.color.info_fg", icon = "box", text = "Service" },
	stream = {
		chip = "$horizon.color.warning_tint",
		ink = "$horizon.color.warning_fg",
		icon = "broadcast",
		text = "Stream",
	},
	["function"] = { chip = "$horizon.color.hover_2", ink = "$horizon.color.fg_muted", icon = "cpu", text = "Function" },
	store = { chip = "$horizon.color.success_tint", ink = "$horizon.color.success_fg", icon = "database", text = "Store" },
	library = { chip = "$horizon.color.accent_tint", ink = "$horizon.color.accent_fg", icon = "layers", text = "Library" },
	external = { ink = "$horizon.color.fg_subtle", icon = "globe", text = "External" },
}
-- Edges off the flow, the grid and the legend's samples (web EDGE_CLASS `off`; flow edges are accent).
local LINE = "$horizon.color.line_strong"
-- An edge chip's fill, ink and ring (web CHIP_CLASS).
local CHIP_LOOK: { [L.EdgeState]: { bg: string, fg: string, ring: string } } = {
	off = { bg = "$horizon.color.surface", fg = "$horizon.color.fg_muted", ring = "$horizon.color.line" },
	past = { bg = "$horizon.color.surface", fg = "$horizon.color.accent_fg", ring = "$horizon.depth.bp_chip_ring" },
	cur = { bg = "$horizon.color.accent_tint", fg = "$horizon.color.accent_fg", ring = "$horizon.depth.bp_chip_ring" },
	next = { bg = "$horizon.color.surface", fg = "$horizon.color.accent_fg", ring = "$horizon.depth.bp_chip_ring" },
}
local PILL = control.nest("$radius.full")

local function text(props: { [any]: any }): Node
	props.font = props.font or "$horizon.font.sans"
	props.literal = true
	return control.text(props)
end

-- A round icon key (web `Button size="sm"` with `w-hz-control-sm px-0`):
-- HzIconButton with its control radius made a pill.
local function round_key(icon: icons.Name | () -> icons.Name, label: any, variant: "ghost" | "secondary", action: () -> (), disabled: any?): Node
	return ui.row {
		shrink = 0,
		theme = { horizon = { radius = { control = PILL } } },
		HzIconButton {
			icon = if type(icon) == "function"
				then ui.presence(icon, function(name: icons.Name): Node
					return icons.svg(name, { size = SMALL })
				end)
				else icons.svg(icon :: icons.Name, { size = SMALL }),
			label = label,
			variant = variant,
			size = "sm",
			tooltip = false,
			disabled = disabled,
			action = action,
		},
	}
end

local num = L.num

-- An SVG drawing `w` by `h` (the content's points) of `body`. Edges, the dot
-- grid and the legend are SVG painted in `currentColor` and tinted: an SVG's
-- `tint` follows a `theme =` scope, a canvas's colours don't (docs/Gaps.md).
local function svg(w: number, h: number, body: string): string
	return `<svg xmlns="http://www.w3.org/2000/svg" width="{num(w)}" height="{num(h)}" viewBox="0 0 {num(w)} {num(h)}">{body}</svg>`
end

-- The arrowhead at an edge's end (web marker `M0 0L8 4L0 8Z`, its tip on the
-- end, turned along the last segment), as path data.
-- hz-literal: squares, and the last two points.
local function arrow_of(points: { { number } }): string
	local n = #points
	local ex, ey = points[n][1], points[n][2]
	local px, py = points[n - 1][1], points[n - 1][2]
	local len = math.sqrt((ex - px) ^ 2 + (ey - py) ^ 2)
	local ux, uy = (ex - px) / len, (ey - py) / len
	local bx, by = ex - ux * ARROW, ey - uy * ARROW
	local half = ARROW * HALF
	return `M{num(ex)} {num(ey)}L{num(bx - uy * half)} {num(by + ux * half)}L{num(bx + uy * half)} {num(by - ux * half)}Z`
end

-- One edge in its state (web: its path's stroke width and dashes, the
-- arrow marker full strength), in `currentColor`.
local function edge_markup(e: L.LaidEdge, arrow: string, st: L.EdgeState, offset: number): string
	local dash = if st == "cur" then DASH_CUR elseif st == "next" then DASH_NEXT else DASH[e.kind]
	local look = `stroke-width="{num(if st == "cur" then STROKE_CUR else STROKE)}"`
	if dash then
		look ..= ` stroke-dasharray="{num(dash[1])} {num(dash[2])}" stroke-dashoffset="{num(offset)}"` -- hz-literal: on and off
	end
	if st == "next" then
		look ..= ` stroke-opacity="{num(NEXT_ALPHA)}"`
	end
	return `<path d="{e.d}" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" {look}/><path d="{arrow}" fill="currentColor"/>`
end

local Blueprint
Blueprint = ui.component(function(props: Props): Node
	local nodes, groups, edges, flows = props.nodes or {}, props.groups or {}, props.edges or {}, props.flows or {}
	local full = props.is_fullscreen == true
	local flow_s = control.binding(props.flow, if flows[1] then flows[1].id else "")
	local step_s = control.binding(props.step, 1)
	local level_s = control.binding(props.level, "")
	-- The view once the reader pans or zooms (false: fitted).
	local touched = ui.use_state(false :: any)
	-- The node or group label last focused (the arrow keys' start).
	local stop = ui.use_state("")
	local fullscreen = ui.use_state(false)
	-- The current edge's dash offset, marching while it may.
	local march = ui.use_state(0)
	local root = ui.ref()
	local viewport = ui.ref()

	local narrow = ui.computed(function(): boolean
		local w = root.width or 0
		return w > 0 and w < L.NARROW_BELOW
	end)
	local level = ui.computed(function(): string
		return L.level(level_s:get(), groups)
	end)
	local layout = ui.computed(function(): L.Layout
		local n = narrow:get()
		return L.layout {
			nodes = nodes,
			groups = groups,
			edges = edges,
			level = level:get(),
			narrow = n,
			margin = L.margin(n),
		}
	end)
	local function canvas_h(): number
		return L.canvas_height(props.height, narrow:get())
	end
	local function vh(): number
		return if full then (viewport.height or canvas_h()) else canvas_h()
	end

	-- The flow.
	local function steps(): { L.BStep }
		local f = L.flow(flows, flow_s:get())
		return if f then f.steps else {}
	end
	local function index(): number
		return L.step_index(step_s:get(), steps())
	end
	local function current(): L.BStep?
		return steps()[index()]
	end
	local states = ui.computed(function(): { [string]: L.EdgeState }
		return L.edge_states(layout:get(), steps(), index())
	end)
	local lit = ui.computed(function(): { [string]: boolean }
		return L.lit(layout:get(), current())
	end)
	local function chip(): string?
		return L.chip(edges, current())
	end
	local function go(i: number)
		local n = #steps()
		step_s:set(math.min(math.max(1, i), math.max(n, 1)))
	end

	-- The view: fitted until the reader pans or zooms; a new level or layout fits again.
	local view = ui.computed(function(): L.View
		local t = touched:get()
		if t then
			return t :: L.View
		end
		return L.fit(layout:get(), root.width or 0, vh())
	end)
	ui.effect(function()
		layout:get()
		touched:set(false)
	end)
	local function vw_now(): number
		local w = root.width or 0
		return if w > 0 then w else layout:peek().width
	end
	local function vh_now(): number
		return if full then (viewport.height or L.canvas_height(props.height, narrow:peek()))
			else L.canvas_height(props.height, narrow:peek())
	end
	local function zoom_at(factor: number, cx: number?, cy: number?)
		touched:set(L.zoom(view:peek(), factor, cx or vw_now() * HALF, cy or vh_now() * HALF))
	end
	local function fit()
		touched:set(false)
	end
	local function set_level(id: string)
		level_s:set(id)
		touched:set(false)
		stop:set("")
	end
	local function up()
		local here = level:peek()
		if here ~= "" then
			set_level(L.parent(here, groups))
		end
	end
	local function reveal(b: L.Box)
		local v = view:peek()
		local moved = L.reveal(v, b, vw_now(), vh_now())
		if moved ~= v then
			touched:set(moved)
		end
	end

	-- The current edge's dashes march (web hz-animate-flow) while a step is
	-- current and reduced motion is off; the effect owns the timer.
	ui.effect(function()
		if ui.prefers.reduced_motion:get() or current() == nil then
			return
		end
		local marching = anime.animate(march, { value = -MARCH, duration = MARCH_MS, ease = "linear", loop = true })
		ui.on_cleanup(function()
			marching:cancel()
			march:set(0)
		end)
	end)

	-- Focus: each node's and group label's element, by vid, for the arrow keys.
	local refs: { [string]: any } = {}
	local function focus_props(vid: string, b: L.Box, p: { [any]: any }): { [any]: any }
		local r = ui.ref()
		refs[vid] = r
		p.ref = r
		p.focusable = true
		p.focus = control.ring
		p.on_focus = function()
			stop:set(vid)
			reveal(b)
		end
		return p
	end

	-- Drag pans; the click that ends a drag reaches no node.
	local press: { x: number, y: number, view: L.View }? = nil
	local dragged = false
	local function clicked(): boolean
		if dragged then
			dragged = false
			return false
		end
		return true
	end
	local function is_lit(vid: string): () -> boolean
		return function(): boolean
			return lit:get()[vid] == true
		end
	end

	-- The current step's ring and halo (web NODE_CURRENT: 2 accent, 6 accent
	-- 18%) under a node or closed group at `b`, laid before it: the node's
	-- fill covers the box the shadow fills here, its own `line` ring stays on
	-- top, as the web's `ring-1` does over the shadow.
	local function halo(vid: string, b: L.Box): Node
		return ui.show(
			is_lit(vid),
			ui.div {
				absolute = true,
				left = b.x,
				top = b.y,
				w = b.w,
				h = b.h,
				rounded = "$horizon.radius.card",
				bg = "$horizon.color.surface",
				shadow = "$horizon.depth.bp_ring",
				pointer_events = "none",
			}
		)
	end

	-- What the canvas holds at one level: groups, edges, nodes, ports and
	-- chips in the content's points, scaled and moved by the view; the
	-- legend, minimap or zoom pill over it.
	local function level_content(lay: L.Layout, is_narrow: boolean): Node
		table.clear(refs)
		local parts: { Node } = {}
		local arrows: { [string]: string } = {}
		for _, e in lay.edges do
			arrows[e.key] = arrow_of(e.points)
		end
		-- The edges in one colour whose state `pick` takes, as one tinted SVG.
		local function edge_layer(tint: string, pick: (st: L.EdgeState) -> boolean, extra: { [string]: any }?): Node
			local p: { [string]: any } = {
				absolute = true,
				left = 0,
				top = 0,
				w = lay.width,
				h = lay.height,
				tint = tint,
				pointer_events = "none",
				src = ui.computed(function(): string
					local st = states:get()
					local body = {}
					for _, e in lay.edges do
						local s_ = st[e.key] or "off"
						if pick(s_) then
							table.insert(body, edge_markup(e, arrows[e.key], s_, if s_ == "cur" then march:get() else 0))
						end
					end
					return "code:" .. svg(lay.width, lay.height, table.concat(body))
				end),
			}
			for k, v in extra or {} do
				p[k] = v
			end
			return ui.svg(p)
		end
		for _, g in lay.groups do
			if g.collapsed then
				continue
			end
			local b = g.box
			local open = function()
				set_level(g.group.id)
			end
			local well: { [any]: any } = {
				absolute = true,
				left = b.x,
				top = b.y,
				w = b.w,
				h = b.h,
				on_double_click = open,
			}
			if g.depth <= 1 then
				hzDepth("well", well)
				well.rounded = "$horizon.radius.tray"
			else
				well.rounded = "$horizon.radius.card"
				well.bg = "$horizon.depth.bp_group"
				well.border = 1
				well.border_color = "$horizon.color.line_strong"
				well.border_dash = BORDER_DASH
			end
			table.insert(
				well,
				ui.row(focus_props(g.vid, { x = b.x, y = b.y, w = math.min(b.w, LABEL_BOX_W), h = LABEL_BOX_H }, {
					absolute = true,
					top = LABEL_TOP,
					left = if is_narrow then nil else control.points("$horizon.space.12"),
					right = if is_narrow then control.points("$horizon.space.12") else nil,
					role = "button",
					label = `Open {g.group.label}, {L.count(g.nodes, "node", "nodes")}`,
					rounded = "$horizon.radius.chip",
					gap = "$horizon.space.6",
					items = "center",
					on_click = function()
						if clicked() then
							open()
						end
					end,
					text {
						string.upper(g.group.label),
						font = "$horizon.font.mono",
						text_size = "$horizon.blueprint.label.size",
						line_height = "$horizon.blueprint.label.line",
						letter_spacing = "$horizon.blueprint.label.tracking",
						weight = "$horizon.weight.medium",
						color = "$horizon.color.fg_subtle",
					},
					text {
						tostring(g.count),
						font = "$horizon.font.mono",
						text_size = "$horizon.blueprint.label.size",
						line_height = "$horizon.blueprint.label.line",
						letter_spacing = "$horizon.blueprint.label.tracking",
						weight = "$horizon.weight.regular",
						color = "$horizon.color.fg_subtle",
						opacity = COUNT_DIM,
					},
				}))
			)
			table.insert(parts, ui.div(well))
		end
		-- Edges, past and next over the rest, then the current one with its
		-- glow (a drop shadow of its own layer, as the web's filter on its path).
		table.insert(parts, edge_layer(LINE, function(st: L.EdgeState): boolean
			return st == "off"
		end))
		table.insert(parts, edge_layer("$horizon.color.accent", function(st: L.EdgeState): boolean
			return st == "past" or st == "next"
		end))
		table.insert(parts, edge_layer("$horizon.color.accent", function(st: L.EdgeState): boolean
			return st == "cur"
		end, { drop_shadow = "$horizon.depth.bp_glow" }))
		for _, g in lay.groups do
			if not g.collapsed then
				continue
			end
			local b = g.box
			table.insert(parts, halo(g.vid, b))
			table.insert(
				parts,
				ui.row(focus_props(g.vid, b, hzDepth("well", {
					absolute = true,
					left = b.x,
					top = b.y,
					w = b.w,
					h = b.h,
					role = "button",
					label = `Open {g.group.label}, {L.count(g.nodes, "node", "nodes")}`,
					rounded = "$horizon.radius.card",
					px = "$horizon.space.10",
					gap = "$horizon.blueprint.node_gap",
					items = "center",
					hover = { bg = "$horizon.color.hover" },
					on_click = function()
						if clicked() then
							set_level(g.group.id)
						end
					end,
					ui.column {
						grow = 1,
						min_w = 0,
						text {
							g.group.label,
							truncate = true,
							text_size = "$horizon.text.base.size",
							line_height = "$horizon.text.base.line",
							weight = "$horizon.weight.medium",
							color = "$horizon.color.fg",
						},
						text {
							L.count(g.nodes, "node", "nodes"),
							truncate = true,
							font = "$horizon.font.mono",
							text_size = "$horizon.text.xs.size",
							line_height = "$horizon.text.xs.line",
							color = "$horizon.color.fg_muted",
						},
					},
					icons.svg("chevronRight", { size = SMALL, tint = "$horizon.color.fg_subtle" }),
				})))
			)
		end
		for _, laid in lay.nodes do
			local node, b, vid = laid.node, laid.box, laid.vid
			local kind = node.kind or "service"
			local k = KIND[kind] or KIND.service
			local external = kind == "external"
			local lit_now = is_lit(vid)
			local p: { [any]: any } = {
				absolute = true,
				left = b.x,
				top = b.y,
				w = b.w,
				h = b.h,
				role = "button",
				label = `{k.text}: {node.label}`,
				rounded = "$horizon.radius.card",
				px = "$horizon.space.10",
				gap = "$horizon.blueprint.node_gap",
				items = "center",
				on_click = function()
					if clicked() and props.on_node_click then
						props.on_node_click(node.id)
					end
				end,
			}
			if external then
				p.border = 1
				p.border_color = "$horizon.color.line_strong"
				p.border_dash = BORDER_DASH
				p.shadow = function(): string?
					return if lit_now() then "$horizon.shadow.elevation2" else nil
				end
			else
				agent.card(p)
				p.outline_color = "$horizon.color.line"
				p.shadow = function(): string
					return if lit_now() then "$horizon.shadow.elevation2" else "$horizon.shadow.elevation1"
				end
				p.hover = { shadow = "$horizon.shadow.elevation2" }
			end
			focus_props(vid, b, p)
			table.insert(parts, halo(vid, b))
			table.insert(
				p,
				ui.row {
					w = CHIP,
					h = CHIP,
					shrink = 0,
					items = "center",
					justify = "center",
					rounded = "$horizon.radius.key",
					bg = k.chip,
					icons.svg(k.icon, { size = GLYPH, tint = k.ink }),
				}
			)
			table.insert(
				p,
				ui.column {
					grow = 1,
					min_w = 0,
					text {
						node.label,
						truncate = true,
						text_size = "$horizon.text.base.size",
						line_height = "$horizon.text.base.line",
						weight = "$horizon.weight.medium",
						color = "$horizon.color.fg",
					},
					if node.detail and node.detail ~= ""
						then text {
							node.detail,
							truncate = true,
							font = "$horizon.font.mono",
							text_size = "$horizon.text.xs.size",
							line_height = "$horizon.text.xs.line",
							color = "$horizon.color.fg_muted",
						}
						else nil,
				}
			)
			table.insert(parts, ui.row(p))
		end
		for _, port in lay.ports do
			local b = port.box
			table.insert(
				parts,
				ui.row {
					absolute = true,
					left = b.x,
					top = b.y,
					w = b.w,
					h = b.h,
					rounded = "$radius.full",
					border = 1,
					border_color = "$horizon.color.line_strong",
					border_dash = BORDER_DASH,
					bg = "$horizon.color.surface",
					px = "$horizon.space.10",
					gap = "$horizon.space.4",
					items = "center",
					justify = "center",
					color = "$horizon.color.fg_muted",
					if port.dir == "in" then icons.svg("cornerDownRight", { size = TINY }) else nil,
					text {
						port.label,
						text_size = "$horizon.text.xs.size",
						line_height = "$horizon.text.xs.line",
					},
				}
			)
		end
		for _, e in lay.edges do
			local label = e.label
			if not label then
				continue
			end
			local function look(): { bg: string, fg: string, ring: string }
				return CHIP_LOOK[states:get()[e.key] or "off"]
			end
			-- Centred on its point (web `-translate-x-1/2 -translate-y-1/2`) in a wide box.
			table.insert(
				parts,
				ui.row {
					absolute = true,
					left = label.x - CHIP_ROOM * HALF,
					top = label.y - PILL_H * HALF,
					w = CHIP_ROOM,
					h = PILL_H,
					justify = "center",
					pointer_events = "none",
					aria_hidden = true,
					ui.row {
						h = PILL_H,
						px = "$horizon.space.6",
						items = "center",
						rounded = "$horizon.radius.chip",
						bg = function(): string
							return look().bg
						end,
						outline = 1,
						outline_color = function(): string
							return look().ring
						end,
						opacity = function(): number
							return if states:get()[e.key] == "next" then CHIP_NEXT else 1
						end,
						text {
							label.text,
							text_size = "$horizon.text.xs.size",
							line_height = PILL_H,
							color = function(): string
								return look().fg
							end,
						},
					},
				}
			)
		end

		local layer: { Node } = {
			ui.div {
				absolute = true,
				left = 0,
				top = 0,
				w = lay.width,
				h = lay.height,
				origin = { 0, 0 },
				x = function(): number
					return view:get().x
				end,
				y = function(): number
					return view:get().y
				end,
				scale = function(): number
					return view:get().zoom
				end,
				table.unpack(parts),
			},
		}
		if not is_narrow then
			-- The legend: the edge kinds drawn, and the flow.
			local kinds: { [string]: boolean } = {}
			for _, e in lay.edges do
				kinds[e.kind] = true
			end
			if #lay.edges > 0 then
				local function sample(paint: string, width: number, dash: { number }?): Node
					local look = if dash then ` stroke-dasharray="{num(dash[1])} {num(dash[2])}"` else "" -- hz-literal: on and off
					return ui.svg {
						w = SAMPLE,
						h = width,
						tint = paint,
						code = svg(
							SAMPLE,
							width,
							`<line x1="0" y1="{num(width * HALF)}" x2="{num(SAMPLE)}" y2="{num(width * HALF)}" stroke="currentColor" stroke-width="{num(width)}"{look}/>`
						),
					}
				end
				local function item(name: string, s: Node): Node
					return ui.row {
						gap = "$horizon.blueprint.crumb_gap",
						items = "center",
						s,
						text { name, text_size = "$horizon.text.xs.size", line_height = "$horizon.text.xs.line" },
					}
				end
				local entries: { Node } = {}
				if kinds.data then
					table.insert(entries, item("data", sample(LINE, STROKE)))
				end
				if kinds.async then
					table.insert(entries, item("async", sample(LINE, STROKE, LEGEND_DASH.async)))
				end
				if kinds.dependency then
					table.insert(entries, item("dependency", sample(LINE, LEGEND_DOT, LEGEND_DASH.dependency)))
				end
				table.insert(
					entries,
					ui.show(function(): boolean
						return #steps() > 0
					end, function(): Node
						return item("flow", sample("$horizon.color.accent", LEGEND_DOT))
					end)
				)
				table.insert(
					layer,
					ui.row {
						absolute = true,
						bottom = control.points("$horizon.space.10"),
						left = control.points("$horizon.blueprint.px"),
						gap = "$horizon.space.12",
						color = "$horizon.color.fg_muted",
						pointer_events = "none",
						aria_hidden = true,
						table.unpack(entries),
					}
				)
			end
			-- The minimap: the level's top items, and the view as an accent frame. A press moves there.
			if #lay.outline > 0 then
				local s = math.min((MAP_W - MAP_P * TWICE) / lay.width, (MAP_H - MAP_P * TWICE) / lay.height)
				local ox, oy = (MAP_W - lay.width * s) * HALF, (MAP_H - lay.height * s) * HALF
				local blocks: { Node } = {}
				for _, b in lay.outline do
					table.insert(blocks, ui.div {
						absolute = true,
						left = ox + b.x * s,
						top = oy + b.y * s,
						w = math.max(MAP_ITEM_MIN, b.w * s),
						h = math.max(MAP_ITEM_MIN, b.h * s),
						bg = "$horizon.color.line_strong",
						opacity = MAP_ITEM,
					})
				end
				local function frame(): (number, number, number, number)
					local v = view:get()
					local vx, vy = math.max(0, -v.x / v.zoom), math.max(0, -v.y / v.zoom)
					local w = math.min(lay.width - vx, (if (root.width or 0) > 0 then root.width else lay.width) / v.zoom)
					local h = math.min(lay.height - vy, vh() / v.zoom)
					return ox + vx * s - 1, oy + vy * s - 1, math.max(MAP_FRAME_MIN, w * s) + TWICE, math.max(MAP_FRAME_MIN, h * s) + TWICE
				end
				-- hz-literal: frame()'s second to fourth values.
				table.insert(blocks, ui.div {
					absolute = true,
					left = function(): number
						return (frame())
					end,
					top = function(): number
						return (select(2, frame()))
					end,
					w = function(): number
						return (select(3, frame()))
					end,
					h = function(): number
						return (select(4, frame()))
					end,
					rounded = "$horizon.radius.chip",
					border = MAP_FRAME,
					border_color = "$horizon.color.accent",
				})
				table.insert(
					layer,
					ui.div {
						absolute = true,
						right = control.points("$horizon.space.12"),
						bottom = control.points("$horizon.space.10"),
						w = MAP_W,
						h = MAP_H,
						rounded = "$horizon.radius.control",
						bg = "$horizon.depth.bp_minimap",
						shadow = "$horizon.shadow.elevation1",
						inset_shadow = "$horizon.inset.elevation1",
						outline = 1,
						outline_color = "$horizon.color.line",
						overflow = "hidden",
						aria_hidden = true,
						on_press = function(e: any)
							local v = view:peek()
							local x, y = (e.local_x - ox) / s, (e.local_y - oy) / s
							touched:set({ zoom = v.zoom, x = vw_now() * HALF - x * v.zoom, y = vh_now() * HALF - y * v.zoom })
							press = nil
						end,
						table.unpack(blocks),
					}
				)
			end
		else
			-- The narrow zoom pill: the percent and fit.
			table.insert(
				layer,
				ui.row(agent.card {
					absolute = true,
					right = control.points("$horizon.space.10"),
					bottom = control.points("$horizon.space.10"),
					h = ZOOM_PILL,
					pl = "$horizon.space.8",
					pr = "$horizon.space.2",
					gap = "$horizon.space.6",
					items = "center",
					rounded = "$radius.full",
					outline_color = "$horizon.color.line",
					control.text {
						function(): string
							return L.percent(view:get().zoom)
						end,
						min_w = PERCENT_W,
						font = "$horizon.font.mono",
						text_size = "$horizon.text.xs.size",
						line_height = "$horizon.text.xs.line",
						color = "$horizon.color.fg_muted",
						tabular = true,
						align = "center",
					},
					ui.row {
						role = "button",
						label = "Fit to view",
						focusable = true,
						focus = control.ring,
						w = ZOOM_FIT,
						h = ZOOM_FIT,
						rounded = "$radius.full",
						items = "center",
						justify = "center",
						color = "$horizon.color.fg_muted",
						hover = { bg = "$horizon.color.hover", color = "$horizon.color.fg" },
						on_click = fit,
						icons.svg("scan", { size = SMALL }),
					},
				})
			)
		end
		return ui.div {
			absolute = true,
			left = 0,
			top = 0,
			right = 0,
			bottom = 0,
			table.unpack(layer),
		}
	end

	-- The canvas: the panel with its dot grid, the level's content over it.
	local canvas = ui.div {
		ref = viewport,
		relative = true,
		h = if full then nil else canvas_h,
		grow = if full then 1 else nil,
		min_h = if full then 0 else nil,
		bg = "$horizon.color.panel",
		overflow = "hidden",
		cursor = "grab",
		role = "group",
		label = function(): string
			local here = level:get()
			for _, g in groups do
				if g.id == here then
					return `{g.label}, opened`
				end
			end
			return "Diagram"
		end,
		on_press = function(e: any)
			dragged = false
			press = { x = e.x, y = e.y, view = view:peek() }
		end,
		on_pointer_move = function(e: any)
			local p = press
			if not p then
				return
			end
			if not dragged then
				if math.sqrt((e.x - p.x) ^ 2 + (e.y - p.y) ^ 2) < DRAG then -- hz-literal: squares
					return
				end
				dragged = true
			end
			touched:set({ zoom = p.view.zoom, x = p.view.x + e.x - p.x, y = p.view.y + e.y - p.y })
		end,
		on_release = function()
			press = nil
		end,
		-- Cmd/Ctrl + wheel zooms at the pointer; a plain wheel scrolls the page.
		on_wheel = function(e: any): boolean
			if not (e.cmd or e.ctrl or e.meta) then
				return false
			end
			zoom_at(math.exp(-e.dy * WHEEL), e.local_x, e.local_y)
			return true
		end,
		on_pinch = function(e: any): boolean
			zoom_at(1 + e.scale, e.local_x, e.local_y)
			return true
		end,
		on_key = function(e: any): boolean
			if e.alt or e.ctrl or e.meta then
				return false
			end
			if e.key == "+" or e.key == "=" then
				zoom_at(L.ZOOM_STEP)
				return true
			elseif e.key == "-" then
				zoom_at(1 / L.ZOOM_STEP)
				return true
			elseif e.key == "0" then
				fit()
				return true
			elseif e.key == "Escape" and level:peek() ~= "" then
				up()
				return true
			end
			local dx = if e.key == "ArrowRight" then 1 elseif e.key == "ArrowLeft" then -1 else 0
			local dy = if e.key == "ArrowDown" then 1 elseif e.key == "ArrowUp" then -1 else 0
			if dx == 0 and dy == 0 then
				return false
			end
			local here = stop:peek()
			if here == "" then
				return false
			end
			local next = L.next_focus(L.focusables(layout:peek()), here, dx, dy)
			local r = if next then refs[next] else nil
			local el = if r then r:peek() else nil
			if el then
				el:focus()
			end
			return true
		end,
		-- The dot grid (web hz-grid-bg: a 1-radius dot mid-tile every 16).
		ui.svg {
			absolute = true,
			left = 0,
			top = 0,
			w = function(): number
				return viewport.width or 0
			end,
			h = function(): number
				return viewport.height or 0
			end,
			tint = LINE,
			pointer_events = "none",
			src = ui.computed(function(): string
				local w, h = viewport.width or 0, viewport.height or 0
				local g, mid = num(GRID), num(GRID * HALF)
				return "code:" .. svg(
					math.max(w, 1),
					math.max(h, 1),
					`<defs><pattern id="d" width="{g}" height="{g}" patternUnits="userSpaceOnUse"><circle cx="{mid}" cy="{mid}" r="{num(GRID_DOT)}" fill="currentColor" fill-opacity="{num(GRID_ALPHA)}"/></pattern></defs><rect width="{num(w)}" height="{num(h)}" fill="url(#d)"/>`
				)
			end),
		},
		ui.presence(function(): string
			return `{level:get()}|{narrow:get()}`
		end, function(): Node
			return level_content(layout:peek(), narrow:peek())
		end),
	}

	-- The header's parts.
	local title = text {
		props.title or "",
		truncate = true,
		text_size = "$horizon.text.md.size",
		line_height = "$horizon.text.md.line",
		weight = "$horizon.weight.semibold",
		color = "$horizon.color.fg",
		role = "heading",
	}
	local function crumb_button(label: string, action: () -> (), current_: boolean?): Node
		if current_ then
			return text {
				label,
				truncate = true,
				weight = "$horizon.weight.medium",
				color = "$horizon.color.fg",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
			}
		end
		return ui.row {
			role = "button",
			label = label,
			focusable = true,
			focus = control.ring,
			rounded = "$horizon.radius.chip",
			min_w = 0,
			color = "$horizon.color.fg_muted",
			hover = { color = "$horizon.color.fg" },
			on_click = action,
			text { label, truncate = true, text_size = "$horizon.text.sm.size", line_height = "$horizon.text.sm.line" },
		}
	end
	local breadcrumb = ui.presence(level, function(here: string): Node
		local row: { [any]: any } = {
			role = "group",
			label = "Diagram level",
			min_w = 0,
			x = UP_PULL,
			gap = "$horizon.blueprint.crumb_gap",
			items = "center",
			color = "$horizon.color.fg_muted",
			ui.row {
				role = "button",
				label = "Up one level",
				focusable = true,
				focus = control.ring,
				w = UP,
				h = UP,
				shrink = 0,
				rounded = "$radius.full",
				items = "center",
				justify = "center",
				hover = { bg = "$horizon.color.hover", color = "$horizon.color.fg" },
				on_click = up,
				icons.svg("chevronLeft", { size = SMALL }),
			},
			ui.row {
				shrink = 0,
				crumb_button("Overview", function()
					set_level("")
				end),
			},
		}
		local crumbs = L.crumbs(here, groups)
		for i, g in crumbs do
			table.insert(
				row,
				ui.row {
					min_w = 0,
					gap = "$horizon.blueprint.crumb_gap",
					items = "center",
					text {
						"/",
						text_size = "$horizon.text.sm.size",
						line_height = "$horizon.text.sm.line",
						color = "$horizon.color.fg_subtle",
					},
					crumb_button(g.label, function()
						set_level(g.id)
					end, i == #crumbs),
				}
			)
		end
		return ui.row(row)
	end)
	-- The flow menu (web DropdownMenu of the flows, a keycap trigger): a
	-- radio group of the flows; picking one starts it at its first step.
	local menu_open = ui.use_state(false)
	local picked = ui.use_state(flow_s:peek())
	ui.effect(function()
		local id = picked:get()
		if id ~= flow_s:peek() then
			flow_s:set(id)
			step_s:set(1)
		end
	end)
	ui.effect(function()
		picked:set(flow_s:get())
	end)
	local options: { { value: string, label: string } } = {}
	for _, f in flows do
		table.insert(options, { value = f.id, label = f.label })
	end
	local flow_menu = if #flows == 0
		then nil
		else hzDropdownMenu(
			ui.presence(function(): string
				local f = L.flow(flows, flow_s:get())
				return if f then f.id else ""
			end, function(id: string): Node
				local f = L.flow(flows, id) :: L.BFlow
				return ui.row {
					shrink = 0,
					max_w = FLOW_MAX,
					HzButton {
						title = f.label,
						label = `Flow: {f.label}`,
						size = "sm",
						icon = "play",
						trailing = "chevronDown",
						action = function()
							menu_open:set(not menu_open:peek())
						end,
					},
				}
			end),
			{ items = { HzMenu.radio("flows", picked, options) }, is_presented = menu_open, align = "end" }
		)
	local percent = control.text {
		function(): string
			return L.percent(view:get().zoom)
		end,
		min_w = PERCENT_W,
		font = "$horizon.font.mono",
		text_size = "$horizon.text.xs.size",
		line_height = "$horizon.text.xs.line",
		color = "$horizon.color.fg_muted",
		tabular = true,
		align = "center",
	}
	local fullscreen_key = round_key(if full then "minimize" else "maximize", if full then "Exit full screen" else "Full screen", "secondary", function()
		if full then
			if props.on_exit then
				props.on_exit()
			end
		else
			fullscreen:set(true)
		end
	end)
	local summary = L.summary(#groups, #nodes)

	local function wide_header(): Node
		return ui.row {
			items = "center",
			gap = "$horizon.space.10",
			px = "$horizon.blueprint.px",
			py = "$horizon.space.12",
			ui.column {
				grow = 1,
				min_w = 0,
				title,
				ui.show(function(): boolean
					return level:get() ~= ""
				end, function(): Node
					return breadcrumb
				end, function(): Node
					return text {
						summary,
						truncate = true,
						text_size = "$horizon.text.xs.size",
						line_height = "$horizon.text.xs.line",
						color = "$horizon.color.fg_muted",
					}
				end),
			},
			flow_menu,
			ui.row(hzDepth("well", {
				h = "$horizon.size.control_sm",
				shrink = 0,
				px = "$horizon.space.2",
				gap = "$horizon.space.2",
				items = "center",
				rounded = "$radius.full",
				round_key("minus", "Zoom out", "ghost", function()
					zoom_at(1 / L.ZOOM_STEP)
				end, function(): boolean
					return view:get().zoom <= L.MIN_ZOOM
				end),
				percent,
				round_key("plus", "Zoom in", "ghost", function()
					zoom_at(L.ZOOM_STEP)
				end, function(): boolean
					return view:get().zoom >= L.MAX_ZOOM
				end),
				round_key("scan", "Fit to view", "ghost", fit),
			})),
			fullscreen_key,
		}
	end
	local function narrow_header(): Node
		return ui.column {
			gap = "$horizon.space.8",
			px = "$horizon.blueprint.px",
			py = "$horizon.space.12",
			ui.row {
				gap = "$horizon.space.8",
				items = "center",
				ui.row { grow = 1, min_w = 0, title },
				fullscreen_key,
			},
			ui.show(function(): boolean
				return level:get() ~= "" or flow_menu ~= nil
			end, function(): Node
				return ui.row {
					gap = "$horizon.space.8",
					items = "center",
					ui.show(function(): boolean
						return level:get() ~= ""
					end, function(): Node
						return breadcrumb
					end),
					ui.div { grow = 1 },
					flow_menu,
				}
			end),
		}
	end

	-- The step bar's parts.
	local dots = ui.presence(function(): number
		return #steps()
	end, function(n: number): Node
		local row: { [any]: any } = { shrink = 0, gap = "$horizon.space.4", items = "center", aria_hidden = true }
		for i = 1, n do
			table.insert(row, ui.div {
				h = DOT,
				rounded = "$radius.full",
				w = function(): number
					return if i == index() then DOT_ON else DOT
				end,
				bg = function(): string
					local at = index()
					return if i < at
						then "$horizon.depth.bp_past"
						elseif i == at then "$horizon.color.accent"
						else "$horizon.color.line_strong"
				end,
			})
		end
		return ui.row(row)
	end)
	local count = control.text {
		function(): string
			return `Step {index()} of {#steps()}`
		end,
		shrink = 0,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.xs.size",
		line_height = "$horizon.text.xs.line",
		weight = "$horizon.weight.semibold",
		color = "$horizon.color.accent_fg",
	}
	local step_chip = ui.show(function(): boolean
		return chip() ~= nil
	end, function(): Node
		return ui.row {
			h = PILL_H,
			shrink = 0,
			px = "$horizon.blueprint.chip_px",
			items = "center",
			rounded = "$radius.full",
			bg = "$horizon.color.accent_tint",
			control.text {
				function(): string
					return chip() or ""
				end,
				font = "$horizon.font.mono",
				text_size = "$horizon.text.xs.size",
				line_height = "$horizon.text.xs.line",
				weight = "$horizon.weight.medium",
				color = "$horizon.color.accent_fg",
			},
		}
	end)
	local function step_text(props_: { [any]: any }): Node
		props_[1] = function(): string
			local s = current()
			return if s then s.text else ""
		end
		props_.font = "$horizon.font.sans"
		props_.text_size = "$horizon.text.sm.size"
		props_.line_height = "$horizon.text.sm.line"
		props_.color = "$horizon.color.fg"
		props_.live = "polite"
		return control.text(props_)
	end
	local function back_disabled(): boolean
		return index() <= 1
	end
	local function next_disabled(): boolean
		return index() >= #steps()
	end
	local function wide_steps(): Node
		return ui.row {
			relative = true,
			items = "center",
			gap = "$horizon.space.10",
			px = "$horizon.blueprint.px",
			py = "$horizon.space.10",
			agent.hairline(),
			round_key("chevronLeft", "Previous step", "secondary", function()
				go(index() - 1)
			end, back_disabled),
			round_key("chevronRight", "Next step", "secondary", function()
				go(index() + 1)
			end, next_disabled),
			dots,
			count,
			step_text { grow = 1, min_w = 0, wrap = true },
			step_chip,
		}
	end
	local function narrow_steps(): Node
		local tall = control.points("$horizon.size.control_lg")
		return ui.column {
			gap = "$horizon.space.8",
			px = "$horizon.blueprint.px",
			pt = "$horizon.space.12",
			pb = "$horizon.blueprint.px",
			ui.row { gap = "$horizon.space.8", items = "center", dots, count, ui.div { grow = 1 }, step_chip },
			step_text { wrap = true },
			ui.row {
				gap = "$horizon.space.8",
				-- Back and Next 36 tall at the md type (web `h-hz-control-lg text-hz-base`).
				theme = { horizon = { size = { control_md = tall } } },
				ui.row {
					grow = 1,
					w = 0,
					HzButton {
						title = "Back",
						icon = "chevronLeft",
						full_width = true,
						disabled = back_disabled,
						action = function()
							go(index() - 1)
						end,
					},
				},
				ui.row {
					grow = 1,
					w = 0,
					HzButton {
						title = "Next",
						variant = "primary",
						trailing = "chevronRight",
						full_width = true,
						disabled = next_disabled,
						action = function()
							go(index() + 1)
						end,
					},
				},
			},
		}
	end

	return ui.column(agent.card {
		ref = root,
		role = "group",
		label = props.title or "Blueprint",
		min_w = 0,
		grow = if full then 1 else nil,
		overflow = "hidden",
		rounded = if full then 0 else nil,
		color = "$horizon.color.fg",
		ui.show(narrow, narrow_header, wide_header),
		canvas,
		ui.show(function(): boolean
			return current() ~= nil
		end, function(): Node
			return ui.show(narrow, narrow_steps, wide_steps)
		end),
		if full
			then nil
			else ui.modal {
				open = fullscreen,
				label = props.title or "Blueprint",
				placement = { x = "center", y = "center", inset = control.points("$horizon.space.24") },
				p = 0,
				gap = 0,
				rounded = "$horizon.radius.card",
				bg = "$horizon.depth.clear",
				-- zgx-lint: allow(window-size-layout)
				w = function(): number
					return (ui.window :: any).size:get().width - control.points("$horizon.space.24") * TWICE
				end,
				-- zgx-lint: allow(window-size-layout)
				h = function(): number
					return (ui.window :: any).size:get().height - control.points("$horizon.space.24") * TWICE
				end,
				build = function(): Node
					return Blueprint {
						title = props.title,
						nodes = nodes,
						groups = groups,
						edges = edges,
						flows = flows,
						flow = flow_s,
						step = step_s,
						level = level_s,
						on_node_click = props.on_node_click,
						is_fullscreen = true,
						on_exit = function()
							fullscreen:set(false)
						end,
					}
				end,
			},
	})
end)

return Blueprint
