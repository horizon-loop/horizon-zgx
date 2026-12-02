-- HzInsightCarousel: metric cards a page at a time (web: horizon-ui
-- `InsightCarousel`, components/ai/InsightCarousel.tsx; desktop
-- `HzInsightCarousel`, Components/AI/HzInsightCarousel.swift): `page_size`
-- equal columns 12 apart, each an HzCard holding an HzStat (label, value,
-- change, trend) and the insight's body; with more than one page a pager
-- under them, centred: previous and next, a dot per page (the current one
-- a wider ink pill) and "Page N of M".
--
--   local page = ui.state("page", 1)
--   HzInsightCarousel { insights = INSIGHTS, page = page }
--
-- `insights`: `{ id, title, value?, delta?, body?, series?, tone? }`.
-- `page` (1-based) is a state the carousel reads and writes, else its own
-- starting at `default_page`; it is clamped to the pages there are.
-- Previous is off on the first page and Next on the last; pressing one
-- into its end moves focus to the current dot. A new page rises in
-- (`horizon.duration.3`, `horizon.ease.out`; at once under reduced motion);
-- the first page shows as it is.

local HzCard = require("@self/card")
local HzStat = require("@self/stat")
local HzIconButton = require("@self/icon_button")
local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Insight = {
	id: string,
	title: string,
	value: string?,
	delta: number?,
	body: string?,
	series: { number }?,
	tone: string?,
}
export type Props = {
	insights: { Insight },
	page_size: number?,
	page: any?,
	default_page: number?,
}

local M = {}

-- The paging (native `HzInsightPaging`): at least one card a page, at least
-- one page, a page clamped into range.
function M.pages(count: number, size: number): number
	return math.max(1, math.ceil(math.max(0, count) / math.max(1, size)))
end

function M.clamp(page: number, pages: number): number
	return math.min(math.max(1, page), pages)
end

local function card(insight: Insight): Node
	return HzCard {
		HzStat {
			label = insight.title,
			value = insight.value or "n/a",
			delta = insight.delta,
			tone = insight.tone :: any,
			spark = insight.series or {},
		},
		if insight.body
			then control.text {
				insight.body,
				literal = true,
				wrap = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_muted",
			}
			else nil,
	}
end

local Carousel = ui.component(function(props: Props): Node
	local insights = props.insights or {}
	local size = math.max(1, math.floor(props.page_size or 3)) -- hz-literal: the web's default of 3 a page
	local pages = M.pages(#insights, size)
	local page = control.binding(props.page, props.default_page or 1)
	local function at(): number
		return M.clamp(page:get(), pages)
	end
	local dots: { any } = {}

	local function go(n: number, edge: boolean?)
		local to = M.clamp(n, pages)
		if to == M.clamp(page:peek(), pages) then
			return
		end
		page:set(to)
		-- Previous or Next pressed into its end turns off: focus goes to
		-- the current dot rather than to nothing.
		if edge and (to == 1 or to == pages) then
			local el = dots[to]:get()
			if el then
				el:focus()
			end
		end
	end

	-- One page: `size` equal columns (web `grid` of `repeat(size, minmax(0,
	-- 1fr))`), the cards as tall as the tallest.
	local function body(n: number): Node
		local grid: { [any]: any } = { cols = size, gap = "$horizon.space.12", w_full = true }
		for i = (n - 1) * size + 1, math.min(#insights, n * size) do
			local insight = insights[i]
			table.insert(grid, card(insight))
		end
		return ui.grid(grid)
	end

	-- A page that comes rises 6 into place and fades in (web
	-- `hz-animate-slide-up`), only as the page changes.
	local motion = control.motion("horizon.duration.3", "horizon.ease.out")
	local rise = control.points("$horizon.insight.slide")
	local out: { [any]: any } = {
		role = "group",
		label = "Insights",
		gap = "$horizon.space.12",
		font = "$horizon.font.sans",
		ui.presence(at, body, {
			w_full = true,
			enter = if motion
				then { opacity = { 0, 1 }, y = { rise, 0 }, duration = motion.duration, ease = motion.ease }
				else nil,
		}),
	}

	if pages > 1 then
		local dot_h = "$horizon.insight.dot"
		local items: { [any]: any } = { role = "group", label = "Pages", items = "center" }
		-- The current page's pill: the ink fill (a gradient token's shader).
		local function pill(): { [any]: any }
			local p = hzDepth.fill("horizon.gradient.ink")
			p.w = "$horizon.insight.dot_on"
			p.h = dot_h
			p.rounded = "$radius.full"
			p.aria_hidden = true
			return p
		end
		for n = 1, pages do
			local ref = ui.ref()
			dots[n] = ref
			local function current(): boolean
				return at() == n
			end
			table.insert(
				items,
				ui.row {
					ref = ref,
					role = "button",
					label = `Go to page {n}`,
					selected = current,
					focusable = true,
					focus = control.ring,
					w = "$horizon.size.control_sm",
					h = "$horizon.size.control_sm",
					rounded = "$radius.full",
					justify = "center",
					items = "center",
					on_click = function()
						go(n)
					end,
					-- The current page's ink pill (web `w-4 bg-hz-ink-fill`),
					-- the others a line-strong dot (`w-1.5`).
					ui.show(
						current,
						ui.div(pill()),
						ui.div {
							w = dot_h,
							h = dot_h,
							rounded = "$radius.full",
							bg = "$horizon.color.line_strong",
							aria_hidden = true,
						}
					),
				}
			)
		end
		table.insert(
			out,
			ui.row {
				justify = "center",
				items = "center",
				gap = "$horizon.space.4",
				HzIconButton {
					icon = "chevronLeft",
					label = "Previous page",
					size = "sm",
					disabled = function(): boolean
						return at() == 1
					end,
					action = function()
						go(at() - 1, true)
					end,
				},
				ui.row(items),
				HzIconButton {
					icon = "chevronRight",
					label = "Next page",
					size = "sm",
					disabled = function(): boolean
						return at() == pages
					end,
					action = function()
						go(at() + 1, true)
					end,
				},
				control.text {
					function(): string
						return `Page {at()} of {pages}`
					end,
					role = "status",
					ml = "$horizon.space.8",
					tabular = true,
					text_size = "$horizon.text.sm.size",
					line_height = "$horizon.text.sm.line",
					color = "$horizon.color.fg_muted",
				},
			}
		)
	end
	return ui.column(out)
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return Carousel(props)
	end,
})
