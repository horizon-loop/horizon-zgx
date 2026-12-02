-- HzTabs and HzTabPanel: tabbed navigation, a tab list then the panels 12
-- below it (desktop `HzTabs`/`HzTabPanel`, Components/Navigation/HzTabs.swift;
-- web: horizon-ui `Tabs`/`TabPanel`, components/overlays/Tabs.tsx).
--
--   local tab = ui.state("tab", "overview")
--   HzTabs {
--   	items = { { value = "overview", label = "Overview" }, { value = "changes", label = "Changes", count = 12 } },
--   	selection = tab,
--   	HzTabPanel { value = "overview", text = "Overview of the current run." },
--   	HzTabPanel { value = "changes", ChangesList {} },
--   }
--
-- `variant = "pill"` is a well holding a raised keycap (page content);
-- `"underline"` dense chrome, an ink bar on a hairline. One indicator slides
-- to the selected tab as the selection changes (`horizon.duration.3`,
-- `horizon.ease.out`; at once under reduced motion), never as the tabs
-- appear. Inactive labels are muted, full ink on hover. Keyboard: the list
-- is one Tab stop; Left/Right select the previous/next enabled tab (looping),
-- Home/End the first/last, Delete or Backspace close a closable tab
-- (`on_close(value)`, as its close button does). `items` is a list or a
-- state of one, shown with a keyed `ui.each` (key: `value`).

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Item = {
	value: string,
	label: string,
	icon: icons.Name?,
	count: number?,
	is_disabled: boolean?,
	is_closable: boolean?,
}

export type Props = {
	items: any,
	-- The selected tab's value: a state the tabs read and write, or a plain
	-- string (the tabs keep their own; default the first item's).
	selection: any?,
	variant: ("pill" | "underline")?,
	size: ("sm" | "md")?,
	-- Accessible name of the tab list (default "Tabs").
	label: string?,
	on_close: ((value: string) -> ())?,
	-- Sideways padding inside the underline list (a number or a space
	-- token); its hairline still runs edge to edge.
	list_inset: any?,
	[number]: Node,
	children: { Node }?,
}

-- The context HzTabPanel reads: the enclosing tabs' selection.
local CONTEXT = "horizon.tabs"

-- Label type per size (web TRIGGER `text-hz-sm`, `text-hz-base`).
local TYPE = {
	sm = { size = "$horizon.text.sm.size", line = "$horizon.text.sm.line", px = "$horizon.space.10" },
	md = { size = "$horizon.text.base.size", line = "$horizon.text.base.line", px = "$horizon.space.12" },
}

-- hz-literal: the web's icon boxes (`[&_svg]:size-3.5`, the close glyph `size-3`), literals there too.
local ICON = 14
local CLOSE_ICON = 12

-- A tab's ink: the selected one full, the others muted until hovered.
local INK = ui.variants {
	base = {},
	variants = {
		chosen = {
			[true] = { color = "$horizon.color.fg" },
			[false] = { color = "$horizon.color.fg_muted", hover = { color = "$horizon.color.fg" } },
		},
	},
	defaults = { chosen = false },
}

-- The count bubble (web `Counter`, neutral): 16 tall, at least as wide,
-- tabular 10-point semibold, muted on the hover-2 tint.
local function counter(count: number): Node
	return ui.row {
		h = "$horizon.tabs.counter.h",
		min_w = "$horizon.tabs.counter.h",
		px = "$horizon.space.4",
		shrink = 0,
		items = "center",
		justify = "center",
		rounded = "$radius.full",
		bg = "$horizon.color.hover_2",
		control.text {
			-- hz-literal: the web's `max = 99`.
			if count > 99 then "99+" else tostring(count),
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.tabs.counter.text",
			line_height = "$horizon.tabs.counter.text",
			weight = "$horizon.weight.semibold",
			tabular = true,
			color = "$horizon.color.fg_muted",
		},
	}
end

local HzTabs = ui.component(function(props: Props): Node
	local variant = props.variant or "pill"
	local size = props.size or "md"
	local type_ = TYPE[size]
	assert(variant == "pill" or variant == "underline", `HzTabs: variant is "pill" or "underline", not "{variant}"`)
	assert(type_, `HzTabs: size is "sm" or "md", not "{size}"`)
	local pill = variant == "pill"
	local items = props.items
	local function list(): { Item }
		return if control.is_state(items) then items:get() else items
	end
	local first: Item? = (if control.is_state(items) then items:peek() else items)[1]
	local selection = control.binding(props.selection, if first then first.value else "")
	local tab_h = `$horizon.tabs.h.{variant}.{size}`
	local gap = if pill then "$horizon.space.2" else "$horizon.space.4"
	local inset = if pill then "$horizon.tabs.inset" else (props.list_inset or 0)

	-- Each tab's trigger and slot (trigger and close button), by value,
	-- made as first asked for: the rows and the indicator ask.
	local triggers: { [string]: any } = {}
	local slots: { [string]: any } = {}
	local function ref(refs: { [string]: any }, value: string): any
		local r = refs[value]
		if not r then
			r = ui.ref()
			refs[value] = r
		end
		return r
	end

	local function enabled(): { Item }
		local out = {}
		for _, item in list() do
			if not item.is_disabled then
				table.insert(out, item)
			end
		end
		return out
	end
	local function select(value: string)
		if selection:peek() ~= value then
			selection:set(value)
		end
		local el = ref(triggers, value):peek()
		if el then
			el:focus()
		end
	end
	local function on_key(e): boolean
		if e.editing then
			return false
		end
		local open = enabled()
		if #open == 0 then
			return false
		end
		local current = selection:peek()
		local at: number? = nil
		for i, item in open do
			if item.value == current then
				at = i
			end
		end
		if e.key == "ArrowRight" then
			-- Radix tabs loop.
			select(open[if at then at % #open + 1 else 1].value)
		elseif e.key == "ArrowLeft" then
			-- hz-literal: an index step back, past Luau's 1-based wrap (no size).
			select(open[if at then (at - 2) % #open + 1 else 1].value)
		elseif e.key == "Home" then
			select(open[1].value)
		elseif e.key == "End" then
			select(open[#open].value)
		elseif e.key == "Delete" or e.key == "Backspace" then
			local item = if at then open[at] else nil
			if not (item and item.is_closable) then
				return false
			end
			if props.on_close then
				props.on_close(item.value)
			end
		else
			return false
		end
		return true
	end

	local function tab(item: Item): Node
		local value = item.value
		local disabled = item.is_disabled == true
		local function chosen(): boolean
			return selection:get() == value
		end
		local trigger: { [any]: any } = {
			ref = ref(triggers, value),
			role = "tab",
			label = if item.count then `{item.label}, {item.count}` else item.label,
			selected = chosen,
			focusable = not disabled,
			cursor = if disabled then nil else "pointer",
			h = tab_h,
			pl = type_.px,
			pr = if item.is_closable then "$horizon.space.6" else type_.px,
			gap = "$horizon.space.6",
			shrink = 0,
			items = "center",
			justify = "center",
			rounded = if pill then "$radius.full" else "$horizon.radius.chip",
			focus = control.ring,
			opacity = if disabled then control.DISABLED_OPACITY else nil,
			on_click = if disabled then nil else function()
				select(value)
			end,
			on_key = on_key,
		}
		if disabled then
			trigger.color = "$horizon.color.fg_muted"
		else
			trigger.variants = INK { chosen = chosen }
		end
		if item.icon then
			table.insert(trigger, icons.svg(item.icon, { size = ICON }))
		end
		table.insert(
			trigger,
			control.text {
				item.label,
				literal = true,
				font = "$horizon.font.sans",
				text_size = type_.size,
				line_height = type_.line,
				weight = "$horizon.weight.medium",
			}
		)
		if item.count then
			table.insert(trigger, counter(item.count))
		end
		local slot: { [any]: any } = { ref = ref(slots, value), items = "center", shrink = 0, ui.row(trigger) }
		if item.is_closable then
			-- Not a Tab stop (Delete closes the focused tab): tucked into
			-- the tab's trailing padding.
			table.insert(
				slot,
				ui.row {
					aria_hidden = true,
					label = `Close {item.label}`,
					w = "$horizon.tabs.close.size",
					h = "$horizon.tabs.close.size",
					ml = "$horizon.tabs.close.pull",
					mr = "$horizon.space.4",
					shrink = 0,
					items = "center",
					justify = "center",
					rounded = "$radius.full",
					cursor = "pointer",
					color = "$horizon.color.fg_subtle",
					hover = { bg = "$horizon.color.hover_2", color = "$horizon.color.fg" },
					on_click = function()
						if props.on_close then
							props.on_close(value)
						end
					end,
					icons.svg("close", { size = CLOSE_ICON }),
				}
			)
		end
		return ui.row(slot)
	end

	-- The indicator follows the selected tab: its trigger's width, and the
	-- slots and gaps before it. It waits for the width, so it never grows
	-- in from nothing as the tabs appear.
	local gap_points = control.points(gap)
	local thumb_w = ui.computed(function(): number
		return ref(triggers, selection:get()).width or 0
	end)
	local thumb_x = ui.computed(function(): number
		local current = selection:get()
		local x = 0
		for _, item in list() do
			if item.value == current then
				return x
			end
			x += (ref(slots, item.value).width or 0) + gap_points
		end
		return 0
	end)
	local function measured(): boolean
		return thumb_w:get() > 0
	end
	local motion = control.motion("horizon.duration.3", "horizon.ease.out")
	local function moving(target: any): any
		return if motion then ui.tween(target, motion) else function(): number
			return target:get()
		end
	end
	local origin = control.points(inset)
	local indicator = ui.show(
		measured,
		if pill
			then ui.div(hzDepth("key", {
				-- The selected tab's keycap (web `bg-hz-key shadow-hz-key`).
				absolute = true,
				left = origin,
				top = origin,
				h = tab_h,
				rounded = "$radius.full",
				pointer_events = "none",
				aria_hidden = true,
				w = moving(thumb_w),
				x = moving(thumb_x),
			}))
			else ui.div {
				-- The ink bar (web `bottom-0 h-0.5 rounded-full bg-hz-fg`).
				absolute = true,
				left = origin,
				bottom = 0,
				h = "$horizon.tabs.bar",
				rounded = "$radius.full",
				bg = "$horizon.color.fg",
				pointer_events = "none",
				aria_hidden = true,
				w = moving(thumb_w),
				x = moving(thumb_x),
			}
	)
	local rows = ui.each(items, tab, {
		gap = gap,
		items = if pill then "center" else "end",
		key = function(item: Item): string
			return item.value
		end,
	})

	local tablist: { [any]: any }
	if pill then
		tablist = hzDepth("well", {
			role = "tablist",
			label = props.label or "Tabs",
			relative = true,
			p = inset,
			rounded = "$radius.full",
			items = "center",
			self = "start",
			shrink = 0,
			indicator,
			rows,
		})
	else
		tablist = {
			role = "tablist",
			label = props.label or "Tabs",
			relative = true,
			w_full = true,
			px = inset,
			items = "end",
			-- The hairline under the tabs (web `hz-hairline-b`).
			ui.div {
				absolute = true,
				left = 0,
				right = 0,
				bottom = 0,
				h = 1,
				bg = "$horizon.color.line",
				aria_hidden = true,
			},
			indicator,
			rows,
		}
	end

	-- The panels 12 below the list, each one keeping its gap while hidden
	-- (an inactive web panel stays in the column, empty).
	local root: { [any]: any } = { provide = { [CONTEXT] = selection }, gap = "$horizon.space.12", ui.row(tablist) }
	for _, panel in props.children or {} do
		table.insert(root, panel)
	end
	return ui.column(root)
end)

export type PanelProps = {
	value: string,
	-- A panel of text md (native `HzTabPanel(_:text:)`).
	text: string?,
	[number]: Node,
	children: { Node }?,
}

-- The content of one tab, shown while its tab is selected (outside HzTabs,
-- always): text md, muted, full width. A hidden panel is an empty box.
local HzTabPanel = ui.component(function(props: PanelProps): Node
	local selection = ui.use_context(CONTEXT, nil)
	local content: { [any]: any } = {
		role = "tabpanel",
		w_full = true,
		color = "$horizon.color.fg_muted",
	}
	if props.text then
		table.insert(content, control.text {
			props.text,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.md.size",
			line_height = "$horizon.text.md.line",
			color = "$horizon.color.fg_muted",
		})
	end
	for _, child in props.children or {} do
		table.insert(content, child)
	end
	if selection == nil then
		return ui.column(content)
	end
	return ui.column {
		w_full = true,
		ui.show(function(): boolean
			return selection:get() == props.value
		end, ui.column(content)),
	}
end)

return { HzTabs = HzTabs, HzTabPanel = HzTabPanel }
