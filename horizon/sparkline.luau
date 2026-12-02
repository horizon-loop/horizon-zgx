-- HzSparkline: a minimal trend line: a 1.5 round-capped stroke in the
-- tone's glyph colour (ai: the AI hues left to right), an area under it
-- fading from 28% to nothing, and a 5 wide dot on the last point; points
-- inset 3 from every edge, the series' minimum at the bottom and maximum at
-- the top (desktop: HorizonDesktop `HzSparkline`,
-- Components/Data/HzSparkline.swift; web: horizon-ui `Sparkline`,
-- components/data/Sparkline.tsx). Drawn as SVG layers, each tinted with
-- its theme colour (docs/Gaps.md: a canvas's colour tokens ignore a `theme
-- =` scope).
--
--   HzSparkline { data = { 4, 6, 5, 8, 7, 9 }, tone = "success" }
--   HzSparkline { data = series, width = "fill", label = false }
--
-- `data` is a list, or a state or function of one. `width` is points or
-- "fill" (the parent's width: laid out 160 wide and stretched, the stroke
-- kept 1.5). `label` names it (default "Trend"); `false` makes it
-- decorative. `animate`: a fixed-width line draws itself in over 600 ms
-- when its data changes (never as it mounts or reloads; not under reduced
-- motion).

local control = require("@self/control")
local tone = require("@self/tone")

export type Props = {
	data: any,
	width: (number | "fill")?,
	height: number?,
	tone: tone.DesktopTone?,
	area: boolean?,
	animate: boolean?,
	label: (string | false)?,
}

-- hz-literal: the web Sparkline's geometry and defaults, literals there
-- too: PAD 3, FLUID_W 160, width 120 by 32, the 1.5 stroke, the dot's 2.5
-- radius, the draw-in's 600 ms.
local PAD = 3
local FLUID = 160
local WIDTH = 120
local HEIGHT = 32
local STROKE = 1.5
local DOT = 2.5
local DRAW_MS = 600

local M = {}

-- The points of `data` in a `w` × `h` box (web `pts`): evenly along x, a
-- flat series on the bottom line.
-- hz-literal: a point's x and y are its 1st and 2nd; the inset is on two sides.
function M.points(data: { number }, w: number, h: number): { { number } }
	local out = {}
	local n = #data
	if n == 0 then
		return out
	end
	local lo, hi = math.huge, -math.huge
	for _, v in data do
		lo, hi = math.min(lo, v), math.max(hi, v)
	end
	local span = if hi - lo == 0 then 1 else hi - lo
	local step = if n > 1 then (w - PAD * 2) / (n - 1) else 0
	for i, v in data do
		table.insert(out, { PAD + (i - 1) * step, PAD + (1 - (v - lo) / span) * (h - PAD * 2) })
	end
	return out
end

local function num(n: number): string
	return string.format("%.2f", n)
end

-- hz-literal: a point's x and y are its 1st and 2nd; lines run from the 2nd point.
-- The line through `pts`, as far as `upto` (0 to 1) of its length.
local function line_path(pts: { { number } }, upto: number): string
	local total = 0
	for i = 2, #pts do
		total += math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2)
	end
	local left = total * upto
	local d = { `M{num(pts[1][1])} {num(pts[1][2])}` }
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		if upto < 1 and len >= left then
			local k = if len > 0 then left / len else 0
			table.insert(d, `L{num(a[1] + (b[1] - a[1]) * k)} {num(a[2] + (b[2] - a[2]) * k)}`)
			break
		end
		left -= len
		table.insert(d, `L{num(b[1])} {num(b[2])}`)
	end
	return table.concat(d, " ")
end

-- hz-literal: the area's fade (web stopOpacity 0.28 → 0) and where the AI
-- line's middle colour sits (`ai_2` at 55%), literals there too.
local AREA = "0.28"
local AI_MID = "0.55"

local function svg(w: number, h: number, body: string): string
	return `<svg xmlns="http://www.w3.org/2000/svg" width="{num(w)}" height="{num(h)}" viewBox="0 0 {num(w)} {num(h)}">{body}</svg>`
end

-- A stroke of the line in one colour, its opacity along x by `stops`
-- (offset, opacity pairs; nil: solid). Tinted by its layer.
local function stroke(w: number, d: string, stops: { { string } }?): string
	local paint = "currentColor"
	local defs = ""
	if stops then
		local s = {}
		for _, stop in stops do
			-- hz-literal: a stop's offset and opacity are its 1st and 2nd.
			table.insert(s, `<stop offset="{stop[1]}" stop-color="currentColor" stop-opacity="{stop[2]}"/>`)
		end
		defs = `<defs><linearGradient id="g" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="{num(w)}" y2="0">{table.concat(s)}</linearGradient></defs>`
		paint = "url(#g)"
	end
	return `{defs}<path d="{d}" fill="none" stroke="{paint}" stroke-width="{STROKE}" stroke-linecap="round" stroke-linejoin="round"/>`
end

-- The AI line (web: a gradient of ai_1, ai_2 at 55%, ai_3 along x): ai_1,
-- then ai_2 and ai_3 laid over it fading in along x, which composes to the
-- same colours between the stops.
local AI_LAYERS: { { tint: string, stops: { { string } }? } } = {
	{ tint = "$horizon.color.ai_1", stops = nil },
	{ tint = "$horizon.color.ai_2", stops = { { "0", "0" }, { AI_MID, "1" }, { "1", "1" } } },
	{ tint = "$horizon.color.ai_3", stops = { { "0", "0" }, { AI_MID, "0" }, { "1", "1" } } },
}

-- hz-literal: a point's x and y are its 1st and 2nd; lines run from the 2nd point.
local function render(props: Props): Node
	local fluid = props.width == "fill"
	local height = props.height or HEIGHT
	local name: tone.DesktopTone = props.tone or "accent"
	local color = tone.desktop(name).glyph
	local area = props.area ~= false
	local function series(): { number }
		return control.value(props.data) or {}
	end
	-- How much of the line shows: 1 at rest; eased from 0 when the data
	-- changes (a fixed-width line, `animate`, motion allowed).
	local drawn = ui.use_state(1)
	if props.animate ~= false and not fluid then
		local first = true
		ui.effect(function()
			series()
			if first then
				first = false
				return
			end
			local motion = control.motion("horizon.duration.3", "horizon.ease.out")
			if not motion then
				return
			end
			drawn:set(0)
			local drawing = anime.animate(drawn, { value = 1, duration = DRAW_MS, ease = motion.ease })
			ui.on_cleanup(function()
				drawing:cancel()
			end)
		end)
	end
	-- The drawing's width: fixed, or the box's as laid out ("fill").
	local measured = ui.use_state(0)
	local function width(): number
		return if fluid then measured:get() else (props.width or WIDTH) :: number
	end
	local function points(): { { number } }
		local w = width()
		local pts = M.points(series(), if fluid then FLUID else w, height)
		if fluid then
			-- Laid out 160 wide and stretched (web preserveAspectRatio="none"),
			-- the stroke kept 1.5 (non-scaling-stroke).
			for _, pt in pts do
				pt[1] *= w / FLUID
			end
		end
		return pts
	end
	-- One tinted layer: the theme colour is the layer's tint (an SVG's
	-- `tint` follows a `theme =` scope), its shape black with its opacities.
	local function layer(tint: string, body: (pts: { { number } }, w: number) -> string): Node
		return ui.svg {
			absolute = true,
			left = 0,
			top = 0,
			w = width,
			h = height,
			tint = tint,
			-- (`code` takes a string; `src` follows a function: the markup as a
			-- `code:` source, rebuilt as the data or the width changes.)
			src = function(): string
				local pts = points()
				local w = width()
				if #pts == 0 or w <= 0 then
					return "code:" .. svg(math.max(w, 1), height, "")
				end
				return "code:" .. svg(w, height, body(pts, w))
			end,
		}
	end
	local label = if props.label == nil then "Trend" else props.label
	local box: { [any]: any } = {
		relative = true,
		w = if fluid then "100%" else width(),
		min_w = if fluid then 0 else nil,
		h = height,
		shrink = if fluid then nil else 0,
		role = if label then "img" else nil,
		label = if label then label else nil,
		aria_hidden = if label then nil else true,
		on_resize = if fluid
			then function(size)
				measured:set(size.w)
			end
			else nil,
	}
	if area then
		table.insert(
			box,
			layer(if name == "ai" then "$horizon.color.ai_2" else color, function(pts, _w): string
				if #pts < 2 then
					return ""
				end
				-- (The gradient spans the area's own box, SVG's objectBoundingBox:
				-- the highest point down.)
				local last = pts[#pts]
				local d = `{line_path(pts, 1)} L{num(last[1])} {num(height)} L{num(pts[1][1])} {num(height)} Z`
				return `<defs><linearGradient id="a" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="currentColor" stop-opacity="{AREA}"/><stop offset="1" stop-color="currentColor" stop-opacity="0"/></linearGradient></defs><path d="{d}" fill="url(#a)"/>`
			end)
		)
	end
	local layers = if name == "ai" then AI_LAYERS else { { tint = color, stops = nil } }
	for _, l in layers do
		table.insert(
			box,
			layer(l.tint, function(pts, w): string
				return stroke(w, line_path(pts, drawn:get()), l.stops)
			end)
		)
	end
	table.insert(
		box,
		layer(if name == "ai" then "$horizon.color.ai_3" else color, function(pts, _w): string
			local last = pts[#pts]
			return `<circle cx="{num(last[1])}" cy="{num(last[2])}" r="{DOT}" fill="currentColor"/>`
		end)
	)
	return ui.div(box)
end

M.render = render

local HzSparkline = ui.component(render)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzSparkline(props)
	end,
})
