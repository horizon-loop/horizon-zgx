-- HzBreadcrumbs: the path to the current location (desktop `HzBreadcrumbs`,
-- Components/Navigation/HzBreadcrumbs.swift; web: horizon-ui `Breadcrumbs`,
-- components/overlays/Breadcrumbs.tsx).
--
--   HzBreadcrumbs { items = {
--   	{ label = "kotlin-service", icon = "folder", action = open_root },
--   	{ label = "InvoiceService.kt", icon = "fileCode" },
--   } }
--
-- Crumbs 24 tall, 6 sideways, 6 between icon and label, at most 192 wide
-- (longer labels truncate), after 14-point subtle chevrons, 2 apart. A crumb
-- with an `action` is a button (muted, tinting on hover); `md` shows the last
-- crumb (the current page) medium in the foreground, `sm` keeps every crumb
-- in one muted style. Paths longer than `max_items` fold their middle into a
-- "More path segments" menu (HzDropdownMenu), keeping the first crumb and
-- the last `max_items - 2`.

local HzDropdownMenu = require("@self/dropdown_menu")
local HzIconButton = require("@self/icon_button")
local control = require("@self/control")
local icons = require("@self/icons")

export type Item = { label: string, id: string?, icon: icons.Name?, action: (() -> ())? }

export type Props = {
	items: { Item },
	max_items: number?,
	size: ("sm" | "md")?,
}

-- Label type per size (web CRUMB `text-hz-base`, `text-hz-sm`).
local TYPE = {
	sm = { size = "$horizon.text.sm.size", line = "$horizon.text.sm.line" },
	md = { size = "$horizon.text.base.size", line = "$horizon.text.base.line" },
}

-- hz-literal: the web's icon box (`[&_svg]:size-3.5`, the chevron's `size-3.5`), a literal there too.
local ICON = 14

-- A place in the row: a crumb (its index in `items`) or the fold (the
-- indices it hides). Data only: `ui.each` keeps its list as state, which
-- holds no functions (the actions stay in `items`).
type Slot = { key: string, index: number?, last: boolean, hidden: { number }? }

-- The crumbs shown: all of them, or the first, the fold and the last
-- `max_items - 2` (at least one).
local function slots(items: { Item }, max_items: number): { Slot }
	local out: { Slot } = {}
	-- hz-literal: a count of crumbs, the first and the fold (web `maxItems - 2`).
	local tail = math.max(1, max_items - 2)
	local function crumb(i: number)
		table.insert(out, { key = items[i].id or items[i].label, index = i, last = i == #items })
	end
	if #items > max_items and #items > tail + 1 then
		crumb(1)
		local hidden = {}
		for i = 2, #items - tail do
			table.insert(hidden, i)
		end
		table.insert(out, { key = "horizon.more", last = false, hidden = hidden })
		for i = #items - tail + 1, #items do
			crumb(i)
		end
	else
		for i in items do
			crumb(i)
		end
	end
	return out
end

return ui.component(function(props: Props): Node
	local size = props.size or "md"
	local type_ = TYPE[size]
	assert(type_, `HzBreadcrumbs: size is "sm" or "md", not "{size}"`)
	-- hz-literal: the web's default `maxItems = 4`, a count.
	local shown = slots(props.items, props.max_items or 4)

	local function crumb(item: Item, last: boolean): Node
		local current = last and size == "md"
		local box: { [any]: any } = {
			h = "$horizon.breadcrumbs.h",
			max_w = "$horizon.breadcrumbs.max_w",
			min_w = 0,
			px = "$horizon.space.6",
			gap = "$horizon.space.6",
			items = "center",
			rounded = "$horizon.radius.chip",
			color = if current then "$horizon.color.fg" else "$horizon.color.fg_muted",
		}
		if item.icon then
			table.insert(box, icons.svg(item.icon, { size = ICON }))
		end
		table.insert(
			box,
			control.text {
				item.label,
				literal = true,
				truncate = true,
				min_w = 0,
				font = "$horizon.font.sans",
				text_size = type_.size,
				line_height = type_.line,
				weight = if current then "$horizon.weight.medium" else "$horizon.weight.regular",
			}
		)
		if last then
			box.label = `{item.label}, current page`
		elseif item.action then
			local action = item.action
			box.role = "button"
			box.label = item.label
			box.focusable = true
			box.cursor = "pointer"
			box.hover = { bg = "$horizon.color.hover_2", color = "$horizon.color.fg" }
			box.focus = control.ring
			box.on_click = action
			box.on_key = function(e): boolean
				if e.key == " " or e.key == "Enter" then
					action()
					return true
				end
				return false
			end
		end
		return ui.row(box)
	end

	local function more(hidden: { number }): Node
		local items = {}
		for _, i in hidden do
			local item = props.items[i]
			table.insert(items, { id = item.id or `h{i}`, label = item.label, icon = item.icon, action = item.action })
		end
		return HzDropdownMenu {
			items = items,
			trigger = function(toggle: () -> ()): Node
				return HzIconButton { icon = "more", label = "More path segments", size = "sm", action = toggle }
			end,
		}
	end

	return ui.row {
		-- (zgx has no `navigation` landmark role: a named group.)
		role = "group",
		label = "Breadcrumb",
		items = "center",
		-- A path too long for its width wraps (web `flex-wrap`).
		flex_wrap = true,
		ui.each(shown, function(slot: Slot, i: number): Node
			local cell: { [any]: any } = { gap = "$horizon.space.2", items = "center", min_w = 0 }
			if i > 1 then
				table.insert(cell, icons.svg("chevronRight", { size = ICON, tint = "$horizon.color.fg_subtle" }))
			end
			table.insert(cell, if slot.hidden then more(slot.hidden) else crumb(props.items[slot.index :: number], slot.last))
			return ui.row(cell)
		end, {
			gap = "$horizon.space.2",
			items = "center",
			key = function(slot: Slot): string
				return slot.key
			end,
		}),
	}
end)
