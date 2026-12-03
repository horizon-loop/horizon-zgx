-- HzPagination: page navigation with previous and next keys (web:
-- horizon-ui `Pagination`, components/overlays/Pagination.tsx; no desktop
-- or native counterpart).
--
--   local page = ui.state("page", 3)
--   HzPagination { page = page, page_count = 12 }
--
-- `page` is the current page (1-based, a state it writes or a value it
-- keeps). The first and last pages always show, `siblings` (1) on each
-- side of the current one, and "…" where pages are skipped (a gap that
-- would hide one page shows it instead). Pages are `size.control_md`
-- squares at least, radius control, `text.base` tabular: the current one
-- raised like a keycap (web HIGHLIGHT), the rest fg_muted, the hover_2 tint
-- and fg under the pointer; ghost HzIconButtons step back and forward, off
-- at the ends. A step that turns its own key off moves focus to the new
-- current page. A `navigation` landmark labelled "Pagination".

local HzIconButton = require("@self/icon_button")
local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Props = { page: any?, page_count: number?, siblings: number?, label: string? }

-- A page number, or one of the two gaps.
export type Entry = number | "gap-start" | "gap-end"

local function range(a: number, b: number, out: { Entry })
	for i = a, b do
		table.insert(out, i)
	end
end

-- The entries shown for `page` of `count` (web `entries`).
local function entries(page: number, count: number, siblings: number): { Entry }
	local out: { Entry } = {}
	-- hz-literal: the web's counts (first, last, current and two gaps).
	if count <= siblings * 2 + 5 then
		range(1, count, out)
		return out
	end
	local left = math.max(page - siblings, 1)
	local right = math.min(page + siblings, count)
	-- hz-literal: a gap hides at least two pages (web `left > 3`, `right < count - 2`).
	local dots_left = left > 3
	local dots_right = right < count - 2
	local edge = 3 + siblings * 2 -- hz-literal: a count of pages
	if not dots_left then
		range(1, edge, out)
		table.insert(out, "gap-end")
		table.insert(out, count)
	elseif not dots_right then
		table.insert(out, 1)
		table.insert(out, "gap-start")
		range(count - edge + 1, count, out)
	else
		table.insert(out, 1)
		table.insert(out, "gap-start")
		range(left, right, out)
		table.insert(out, "gap-end")
		table.insert(out, count)
	end
	return out
end

local HzPagination = ui.component(function(props: Props): Node
	local count = math.max(1, props.page_count or 1)
	local siblings = math.max(0, props.siblings or 1)
	local page = control.binding(props.page, 1)
	local refs: { [number]: any } = {}
	local function ref(n: number): any
		refs[n] = refs[n] or ui.ref()
		return refs[n]
	end
	local function current(): number
		return math.min(math.max(1, page:get()), count)
	end
	local shown = ui.computed(function(): { Entry }
		return entries(current(), count, siblings)
	end)
	local function go(to: number)
		if to >= 1 and to <= count and to ~= math.min(math.max(1, page:peek()), count) then
			page:set(to)
		end
	end
	-- Previous and Next: arriving at an end turns the key off, so focus
	-- goes on to the current page (web `step`).
	local function step(to: number)
		go(to)
		if to == 1 or to == count then
			ui.after(0, function()
				local el = refs[to] and refs[to]:peek()
				if el and current() == to then
					el:focus()
				end
			end)
		end
	end

	local function number(n: number): Node
		local function on(): boolean
			return current() == n
		end
		local hovered = ui.use_state(false)
		return ui.row {
			ref = ref(n),
			role = "button",
			label = `Page {n}`,
			selected = on,
			focusable = true,
			focus = control.ring,
			relative = true,
			h = "$horizon.size.control_md",
			min_w = "$horizon.size.control_md",
			px = "$horizon.space.8",
			shrink = 0,
			items = "center",
			justify = "center",
			rounded = "$horizon.radius.control",
			cursor = "default",
			bg = function(): string
				return if hovered:get() and not on() then "$horizon.color.hover_2" else "$horizon.depth.clear"
			end,
			on_hover = function(inside: boolean)
				hovered:set(inside)
			end,
			on_click = function()
				go(n)
			end,
			-- The current page (web HIGHLIGHT `bg-hz-key shadow-hz-key`): a
			-- keycap under the number (a fill shader can't follow state:
			-- docs/Gaps.md, Materials).
			ui.show(
				on,
				ui.div(hzDepth("key", {
					absolute = true,
					left = 0,
					top = 0,
					right = 0,
					bottom = 0,
					rounded = "$horizon.radius.control",
					aria_hidden = true,
					pointer_events = "none",
				}))
			),
			control.text {
				tostring(n),
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.base.size",
				line_height = "$horizon.text.base.line",
				tabular = true,
				color = function(): string
					return if on() or hovered:get() then "$horizon.color.fg" else "$horizon.color.fg_muted"
				end,
			},
		}
	end

	local function gap(): Node
		return ui.row {
			aria_hidden = true,
			h = "$horizon.size.control_md",
			min_w = "$horizon.pagination.gap",
			shrink = 0,
			items = "center",
			justify = "center",
			control.text {
				"…",
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.base.size",
				line_height = "$horizon.text.base.line",
				color = "$horizon.color.fg_subtle",
			},
		}
	end

	return ui.row {
		-- (zgx has no navigation landmark: a labelled group, docs/Gaps.md.)
		role = "group",
		label = props.label or "Pagination",
		items = "center",
		gap = "$horizon.space.4",
		HzIconButton {
			icon = "chevronLeft",
			label = "Previous page",
			disabled = function(): boolean
				return current() <= 1
			end,
			action = function()
				step(current() - 1)
			end,
		},
		ui.each(shown, function(e: Entry): Node
			return if type(e) == "number" then number(e) else gap()
		end, {
			key = function(e: Entry): string
				return tostring(e)
			end,
		}),
		HzIconButton {
			icon = "chevronRight",
			label = "Next page",
			disabled = function(): boolean
				return current() >= count
			end,
			action = function()
				step(current() + 1)
			end,
		},
	}
end)

-- `HzPagination.entries(page, count, siblings)`: the pages and gaps shown.
return setmetatable({ entries = entries }, {
	__call = function(_, props: Props): Node
		return HzPagination(props)
	end,
})
