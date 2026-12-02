-- HzTabBar: a pill tray of tabs, each an icon over its title; the selected
-- tab is a raised keycap thumb that slides to the tab chosen (native
-- `HzTabBar`, Components/HzBars.swift; web: none, closest `Tabs` pill,
-- built from `Tray padding="sm" radius="full"` and `hz-key`). Desktop
-- scale: tabs `size.key` tall, tray padding `space.6`, gap `space.4`.

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Item = { title: string, icon: icons.Name, badge: string? }

export type Props = {
	items: { Item },
	-- The selected tab, 1-based: a state the bar reads and writes, or a
	-- plain number (the bar keeps its own).
	selection: any,
}

local PAD = "$horizon.space.6"
local GAP = "$horizon.space.4"

-- The badge hanging from a tab (native: its leading edge 2 right of the
-- tab's centre, its bottom on the centre line): a pill in the danger fill.
local function badge(text: string): Node
	return ui.div {
		absolute = true,
		left = "50%",
		top = "50%",
		w = 0,
		h = 0,
		ui.row {
			absolute = true,
			-- hz-literal: the native's 2-point offset; the web's badge box is a literal
			-- `h-4 min-w-4` too.
			left = 2,
			bottom = 0,
			h = 16,
			min_w = 16,
			px = "$horizon.space.4",
			justify = "center",
			items = "center",
			rounded = "$radius.full",
			bg = "$horizon.color.danger",
			label = `{text} new`,
			control.text {
				text,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.xs.size",
				line_height = "$horizon.text.xs.line",
				weight = "$horizon.weight.semibold",
				color = "$horizon.color.on_fill",
			},
		},
	}
end

return ui.component(function(props: Props): Node
	local selection = if type(props.selection) == "number" or props.selection == nil
		then ui.use_state(props.selection or 1)
		else props.selection
	local first = ui.ref()
	local gap = control.points(GAP)
	local pad = control.points(PAD)

	local tray: { [any]: any } = {
		role = "tablist",
		relative = true,
		w_full = true,
		gap = GAP,
		items = "center",
	}
	-- The thumb, under the tabs: as wide as a tab (they share the width),
	-- sliding to the selected one. `at` is where it stands in tabs from the
	-- first (a fraction while it slides): only a change of selection moves
	-- it, and the tabs' measured width scales it at once, so it never slides
	-- as the tabs are first measured (on mount, or again after a reload).
	-- With reduced motion it moves at once.
	local at = ui.use_state(selection:peek() - 1)
	ui.effect(function()
		local target = selection:get() - 1
		if at:peek() == target then
			return
		end
		local motion = control.motion("horizon.duration.2", "horizon.ease.out")
		if not motion then
			at:set(target)
			return
		end
		local moving = anime.animate(at, { value = target, duration = motion.duration, ease = motion.ease })
		ui.on_cleanup(function()
			moving:cancel()
		end)
	end)
	table.insert(
		tray,
		ui.show(
			function(): boolean
				return (first.width or 0) > 0
			end,
			ui.div(hzDepth("key", {
				absolute = true,
				left = pad,
				top = pad,
				w = function(): number
					return first.width or 0
				end,
				h = "$horizon.size.key",
				rounded = "$radius.full",
				aria_hidden = true,
				class = "hz-tab-thumb",
				x = function(): number
					return at:get() * ((first.width or 0) + gap)
				end,
			}))
		)
	)
	for i, item in props.items do
		local function on(): boolean
			return selection:get() == i
		end
		local function choose()
			-- Choosing the current tab does nothing.
			if selection:peek() ~= i then
				selection:set(i)
			end
		end
		local tab: { [any]: any } = {
			ref = if i == 1 then first else nil,
			role = "tab",
			label = item.title,
			selected = on,
			focusable = true,
			cursor = "pointer",
			relative = true,
			grow = 1,
			basis = 0,
			min_w = 0,
			h = "$horizon.size.key",
			gap = "$horizon.space.2",
			items = "center",
			justify = "center",
			rounded = "$radius.full",
			focus = control.ring,
			color = function(): string
				return if on() then "$horizon.color.fg" else "$horizon.color.fg_muted"
			end,
			on_click = choose,
			on_key = function(e)
				if e.key == " " or e.key == "Enter" then
					choose()
					return true
				end
				return false
			end,
			-- Tinted `currentColor`: the tab's colour. hz-literal: the web's icon box is a
			-- literal 16 too.
			icons.svg(item.icon, { size = 16 }),
			control.text {
				item.title,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.xs.size",
				line_height = "$horizon.text.xs.line",
				weight = "$horizon.weight.medium",
				truncate = true,
			},
		}
		if item.badge then
			table.insert(tab, badge(item.badge))
		end
		table.insert(tray, ui.column(tab))
	end
	return ui.row(control.contain(hzDepth("tray", tray), { radius = "$radius.full", inset = PAD }))
end)
