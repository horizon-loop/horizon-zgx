-- HzSkeleton: a loading placeholder (web: horizon-ui `Skeleton`,
-- components/feedback/Skeleton.tsx; desktop HzSkeleton).
--
--   HzSkeleton {}                                          -- three text lines, the last 60% wide
--   HzSkeleton { width = 32, height = 32, radius = "full" } -- an avatar
--   HzSkeleton { lines = 2, width = "70%" }
--
-- Rows of placeholder `horizon.skeleton.line` (10) tall, 8 apart, as wide as
-- `width` (points or a percentage; default the whole width), the last of
-- several 60% of it; `height` sets each row's. `lines` defaults to 3, or 1
-- when a width or height is given. Corners `radius` (`chip`, the default,
-- `control`, `card`, `full`). Painted as the web's `hz-animate-skeleton`: a
-- band of `pressed` over `hover_2` sweeping across every
-- `horizon.skeleton.sweep_ms` while shown, on the frame clock with no
-- script per frame; at rest (the band's half-way pose, as the web's
-- reduced motion leaves it) under reduced motion or static rendering
-- (`horizon.static`: the gallery, a mock). Decorative (`aria_hidden`): label
-- the busy region itself.

export type Radius = "chip" | "control" | "card" | "full"
export type Props = {
	width: (number | string)?,
	height: number?,
	radius: Radius?,
	lines: number?,
}

local RADIUS: { [Radius]: string } = {
	chip = "$horizon.radius.chip",
	control = "$horizon.radius.control",
	card = "$horizon.radius.card",
	full = "$radius.full",
}

-- hz-literal: the last line's share of the width (web `"60%"`).
local LAST = "60%"

-- The web's `hz-animate-skeleton`: `linear-gradient(90deg, hover_2,
-- pressed 50%, hover_2)` at `background-size: 200% 100%`, its position
-- running 200% to -200% (ease-in-out) each period (params[2].x, seconds).
-- At time 0 (static, reduced motion) the pose is position 0, the box
-- showing the image's first half: hover_2 into pressed. Premultiplied, as
-- CSS interpolates.
local SWEEP = ui.shader([[
fn fill(input: FillInput) -> vec4<f32> {
	let w = max(input.size.x, 1.0);
	let f = fract(input.time / max(input.params[2].x, 0.001));
	let e = f * f * (3.0 - 2.0 * f);
	let pos = 2.0 - 4.0 * e;
	let u = fract((input.p.x + w * pos) / (2.0 * w));
	let k = 1.0 - abs(u * 2.0 - 1.0);
	let a = input.params[0];
	let b = input.params[1];
	let p = mix(vec4<f32>(a.rgb * a.a, a.a), vec4<f32>(b.rgb * b.a, b.a), k);
	return vec4<f32>(p.rgb / max(p.a, 0.00001), p.a);
}]])

local function bar(radius: string, w: (number | string)?, h: number?, moving: boolean): Node
	return ui.div {
		w = w,
		w_full = if w == nil then true else nil,
		h = h or "$horizon.skeleton.line",
		shrink = 0,
		rounded = radius,
		-- (No `bg` under it: the fill is translucent, and would double.)
		bg_shader = SWEEP,
		shader_params = {
			"$horizon.color.hover_2",
			"$horizon.color.pressed",
			-- hz-literal: milliseconds to the shader's seconds.
			{ (ui.theme.get("horizon.skeleton.sweep_ms") :: number) / 1000, 0, 0, 0 },
		},
		-- (Off, a drive with its clock stopped, which binds both colours:
		-- docs/Gaps.md, Materials.)
		shader_clock = moving,
		aria_hidden = true,
	}
end

return ui.component(function(props: Props): Node
	local radius = RADIUS[props.radius or "chip"]
	assert(radius, `HzSkeleton: radius is "chip", "control", "card" or "full", not "{props.radius}"`)
	local sized = props.width ~= nil or props.height ~= nil
	local n = math.max(1, props.lines or (if sized then 1 else 3)) -- hz-literal: the web's default rows
	local moving = not (ui.use_context("horizon.static", false) or ui.prefers.reduced_motion:peek())
	if n == 1 then
		return bar(radius, props.width, props.height, moving)
	end
	local column: { [any]: any } = {
		w = props.width,
		w_full = if props.width == nil then true else nil,
		gap = "$horizon.space.8",
		aria_hidden = true,
	}
	for i = 1, n do
		table.insert(column, bar(radius, if i == n then LAST else nil, props.height, moving))
	end
	return ui.column(column)
end)
