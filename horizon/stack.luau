-- HzStack and HzInline: a column and a row on Horizon's gap scale (web:
-- horizon-ui `Stack` and `Inline`, components/foundations/Stack.tsx).
--
--   HzStack { gap = 3, HzText…, HzInline { justify = "between", … } }
--   HzInline { gap = 2, wrap = true, chips… }
--
-- `gap` is the web's step (0, 1, 2, 3, 4, 6 or 8: Tailwind's `gap-*`, 4
-- points a step, so 0 to 32 on `horizon.space.*`), default 2; a
-- `"$horizon.space.*"` token is taken as it is. `align` places children
-- across the axis (`start center end stretch`; HzStack's default stretch,
-- HzInline's center), HzInline's `justify` along it (`start center end
-- between`, default start) and `wrap` lets its children run onto more lines
-- (the gap between lines the same). Every other prop is zgx's
-- (`w_full`, `p`, `bg`, `role`, children…): the web's `className` and HTML
-- attributes are a column's or a row's own props here.

export type Gap = number | string
export type Align = "start" | "center" | "end" | "stretch"
export type Justify = "start" | "center" | "end" | "between"

export type StackProps = { gap: Gap?, align: Align?, [any]: any }
export type InlineProps = { gap: Gap?, align: Align?, justify: Justify?, wrap: boolean?, [any]: any }

-- hz-literal: the web's gap steps (Stack.tsx `Gap`), indices of the
-- spacing scale and not sizes; each one's size is a space token.
local GAP: { [number]: string } = {
	[0] = "$horizon.space.0",
	[1] = "$horizon.space.4",
	[2] = "$horizon.space.8",
	[3] = "$horizon.space.12",
	[4] = "$horizon.space.16",
	[6] = "$horizon.space.24",
	[8] = "$horizon.space.32",
}
local DEFAULT_GAP = 2 -- hz-literal: Stack.tsx `gap = 2`, a step

local ALIGN = { start = true, center = true, ["end"] = true, stretch = true }
local JUSTIFY = { start = true, center = true, ["end"] = true, between = true }

local M = {}

-- A gap step (or a space token) as the space token it stands for.
function M.gap(step: Gap?): string
	local g = if step == nil then DEFAULT_GAP else step
	if type(g) == "string" then
		return g
	end
	local token = GAP[g]
	assert(token, `HzStack: gap is 0, 1, 2, 3, 4, 6 or 8, not {g}`)
	return token
end

-- `props` without the component's own keys: a column's or a row's.
local function rest(props: { [any]: any }, own: { string }): { [any]: any }
	local p = table.clone(props)
	for _, k in own do
		p[k] = nil
	end
	return p
end

function M.HzStack(props: StackProps): Node
	local align = props.align or "stretch"
	assert(ALIGN[align], `HzStack: align is start, center, end or stretch, not "{align}"`)
	local p = rest(props, { "gap", "align" })
	p.gap = M.gap(props.gap)
	p.items = align
	return ui.column(p)
end

function M.HzInline(props: InlineProps): Node
	local align = props.align or "center"
	local justify = props.justify or "start"
	assert(ALIGN[align], `HzInline: align is start, center, end or stretch, not "{align}"`)
	assert(JUSTIFY[justify], `HzInline: justify is start, center, end or between, not "{justify}"`)
	local p = rest(props, { "gap", "align", "justify", "wrap" })
	p.gap = M.gap(props.gap)
	p.items = align
	p.justify = justify
	if props.wrap then
		p.flex_wrap = true
	end
	return ui.row(p)
end

return M
