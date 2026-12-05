-- HzAppFrame: the whole-window IDE shell (web: horizon-ui `AppFrame`,
-- components/shell/AppFrame.tsx; desktop `HzAppFrame`, `HzToolWindows`,
-- `HzFrameRegion`, Shell/HzAppFrame.swift): the title bar, a dock bar at
-- each side, the floating tool-window panels on the canvas 6 apart, the
-- editor, and the status bar.
--
--   HzAppFrame {
--   	title_bar = HzTitleBar { project = "kotlin-service" },
--   	left = HzDockPanel { title = "Project", tree },
--   	bottom = function(tool) return HzDockPanel { title = if tool == "issues" then "Issues" else "Console", … } end,
--   	editor = ui.column { HzEditorTabs { … }, HzPathBar { … }, HzCodeEditor { … } },
--   	status_bar = HzStatusBar {},
--   }
--
-- The left (280, 200 to 480), right (380, 280 to 640) and bottom (220, 120
-- to 480) panels (`$horizon.shell.frame.*`) resize with bare HzSplitPane
-- dividers (`left_width`, `right_width`, `bottom_height`: states, or the
-- frame's own) and slide open and shut. Panels are panel-coloured cards
-- (elevation 1, card radius), the editor a surface card; a closed panel's
-- content unmounts (its state starts again as it reopens, as the web's).
-- `bottom` is a node, or a function of the bottom tool ("console" or
-- "issues") building the panel for it.
--
-- `tool_windows` (a state of `{ left_open, right_open, bottom_open,
-- bottom_tool }`, or the frame's own: every given panel open, the console)
-- says which panels are open. The default dock bars (`left_stripe`,
-- `right_stripe`: `{ top, bottom }` HzDockBar items; the web's stripes
-- without their counts) follow it: left "files" is the left panel, left
-- "console" and "issues" the bottom panel (pressing the other one while it
-- is open switches the tool and keeps the panel), right "apollo" the right
-- panel; an item shows pressed while its panel is open and a click toggles
-- it. `on_tool_window_press(side, id, pressed)` hears every click (wire the
-- items the frame does not map). A panel's Hide button (HzDockPanel)
-- collapses its slot, focus going to its stripe. F6 and Shift-F6 move
-- keyboard focus between the regions: title bar, left stripe, left panel,
-- editor, bottom panel, right panel, right stripe, status bar.
--
-- `style = "window"` fills a real window on the canvas; `"embedded"` is the
-- web's floating mock window (window radius, elevation 4) for previews.

local HzSplitPane = require("@self/split_pane")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local dock = require("@self/dock")

local HzDockBar = dock.HzDockBar

export type Tool = "console" | "issues"
export type ToolWindows = { left_open: boolean, right_open: boolean, bottom_open: boolean, bottom_tool: Tool }
export type Stripe = { top: { dock.Item }, bottom: { dock.Item } }

export type Props = {
	tool_windows: any?,
	left_width: any?,
	right_width: any?,
	bottom_height: any?,
	left_stripe: Stripe?,
	right_stripe: Stripe?,
	on_tool_window_press: ((side: dock.Side, id: string, pressed: boolean) -> ())?,
	style: ("window" | "embedded")?,
	title_bar: Node?,
	left: Node?,
	right: Node?,
	bottom: (Node | ((tool: Tool) -> Node))?,
	editor: Node?,
	status_bar: Node?,
}

-- A stripe without its demo counts (web `stripeItems`).
local function plain(items: { dock.Item }): { dock.Item }
	local out = {}
	for _, item in items do
		table.insert(out, { id = item.id, label = item.label, icon = item.icon, is_disabled = item.is_disabled })
	end
	return out
end

local DEFAULT_LEFT: Stripe = { top = plain(dock.DEMO.left.top), bottom = plain(dock.DEMO.left.bottom) }
local DEFAULT_RIGHT: Stripe = { top = plain(dock.DEMO.right.top), bottom = plain(dock.DEMO.right.bottom) }

-- The regions in F6 order (native `HzFrameRegion`).
local REGIONS = { "title_bar", "left_stripe", "left", "editor", "bottom", "right", "right_stripe", "status" }

return ui.component(function(props: Props): Node
	local tw = if control.is_state(props.tool_windows)
		then props.tool_windows
		else ui.use_state({
			left_open = true,
			right_open = props.right ~= nil,
			bottom_open = props.bottom ~= nil,
			bottom_tool = "console",
		} :: ToolWindows)
	local function get(key: string): any
		return (tw:get() :: any)[key]
	end
	local function set(key: string, value: any)
		tw:set_key(key, value)
	end
	local function has_left(): boolean
		return props.left ~= nil and get("left_open") == true
	end
	local function has_right(): boolean
		return props.right ~= nil and get("right_open") == true
	end
	local function has_bottom(): boolean
		return props.bottom ~= nil and get("bottom_open") == true
	end

	-- Each region's element, for F6 and for focus leaving a closing panel.
	local refs: { [string]: any } = {}
	for _, name in REGIONS do
		refs[name] = ui.ref()
	end
	-- Focus to the region `step` from `from` (nil: outside every region)
	-- that has something to focus, wrapping.
	local function cycle(from: string?, forward: boolean)
		local at = if from then table.find(REGIONS, from) else nil
		local n = #REGIONS
		for i = 1, n do
			local index = if at
				then (at - 1 + (if forward then i else -i)) % n + 1
				elseif forward then i
				else n - i + 1
			local el = refs[REGIONS[index]]:peek()
			if el and el:focus() then
				return
			end
		end
	end
	local function f6(e): boolean
		return e.key == "F6" and not (e.alt or e.ctrl or e.meta or e.cmd)
	end
	-- A region: its own focus scope for F6.
	local function region(name: string, node: Node, extra: { [any]: any }?): Node
		local p: { [any]: any } = {
			ref = refs[name],
			min_w = 0,
			min_h = 0,
			items = "stretch",
			on_key = function(e): boolean
				if f6(e) then
					cycle(name, not e.shift)
					return true
				end
				return false
			end,
			node,
		}
		for k, v in extra or {} do
			p[k] = v
		end
		return ui.column(p)
	end

	-- A panel slot: the floating-panel chrome around its content, which it
	-- tells to render flush; a closed slot renders nothing (its content
	-- unmounts).
	local function slot(name: string, fill: string, open: () -> boolean, content: Node?, hide: (() -> ())?): Node
		local card: { [any]: any } = {
			grow = 1,
			min_w = 0,
			min_h = 0,
			overflow = "hidden",
			rounded = "$horizon.radius.card",
			-- Glass under window glass: the editor's own group, a panel's the pane's.
			bg = hzDepth.glass_fill(
				fill,
				if fill == "$horizon.color.surface" then "$horizon.glass.editor" else "$horizon.glass.pane"
			),
			shadow = "$horizon.shadow.elevation1",
			inset_shadow = "$horizon.inset.elevation1",
			items = "stretch",
			content,
		}
		if hide then
			card.provide = {
				[dock.FRAME] = {
					hide = function()
						-- Focus moves to its stripe first, or it would fall out of the window.
						local el = refs[if name == "right" then "right_stripe" else "left_stripe"]:peek()
						if el then
							el:focus()
						end
						hide()
					end,
				},
			}
		end
		return ui.show(open, region(name, ui.column(card), { grow = 1 }))
	end

	local function press_left(id: string, next: boolean)
		if id == "files" then
			set("left_open", next)
		elseif id == "console" or id == "issues" then
			if next and id ~= get("bottom_tool") then
				set("bottom_tool", id)
			end
			set("bottom_open", next)
		end
		if props.on_tool_window_press then
			props.on_tool_window_press("left", id, next)
		end
	end
	local function press_right(id: string, next: boolean)
		if id == "apollo" then
			set("right_open", next)
		end
		if props.on_tool_window_press then
			props.on_tool_window_press("right", id, next)
		end
	end
	local left_stripe = props.left_stripe or DEFAULT_LEFT
	local right_stripe = props.right_stripe or DEFAULT_RIGHT

	local bottom_content: Node? = nil
	local bottom = props.bottom
	if type(bottom) == "function" then
		bottom_content = ui.presence(function(): string
			return get("bottom_tool")
		end, bottom :: (Tool) -> Node, { grow = 1, min_h = 0 })
	else
		bottom_content = bottom :: Node?
	end

	local frame = props
	local function size(group: string): { default: number, min: number, max: number }
		return {
			default = control.points(`$horizon.shell.frame.{group}.default`),
			min = control.points(`$horizon.shell.frame.{group}.min`),
			max = control.points(`$horizon.shell.frame.{group}.max`),
		}
	end
	local L, R, B = size("left"), size("right"), size("bottom")

	local columns = HzSplitPane {
		size = frame.left_width,
		default_size = L.default,
		min = L.min,
		max = L.max,
		fixed = "first",
		bare = true,
		animated = true,
		collapsed = function(): boolean
			return not has_left()
		end,
		label = "Resize left panel",
		first = slot("left", "$horizon.color.panel", has_left, props.left, function()
			set("left_open", false)
		end),
		second = HzSplitPane {
			size = frame.right_width,
			default_size = R.default,
			min = R.min,
			max = R.max,
			fixed = "second",
			bare = true,
			animated = true,
			collapsed = function(): boolean
				return not has_right()
			end,
			label = "Resize right panel",
			first = HzSplitPane {
				axis = "vertical",
				size = frame.bottom_height,
				default_size = B.default,
				min = B.min,
				max = B.max,
				fixed = "second",
				bare = true,
				animated = true,
				collapsed = function(): boolean
					return not has_bottom()
				end,
				label = "Resize bottom panel",
				first = slot("editor", "$horizon.color.surface", function(): boolean
					return true
				end, props.editor, nil),
				second = slot("bottom", "$horizon.color.panel", has_bottom, bottom_content, function()
					set("bottom_open", false)
				end),
			},
			second = slot("right", "$horizon.color.panel", has_right, props.right, function()
				set("right_open", false)
			end),
		},
	}

	local root: { [any]: any } = {
		w_full = true,
		h_full = true,
		min_w = 0,
		min_h = "$horizon.shell.frame.min_h",
		bg = hzDepth.glass_fill("$horizon.color.canvas", "$horizon.glass.canvas"),
		overflow = "hidden",
		on_key = function(e): boolean
			-- F6 from outside every region: the first (Shift: the last).
			if f6(e) then
				cycle(nil, not e.shift)
				return true
			end
			return false
		end,
		region("title_bar", props.title_bar or ui.div {}),
		ui.row {
			grow = 1,
			min_h = 0,
			gap = "$horizon.space.6",
			px = "$horizon.space.6",
			items = "stretch",
			region(
				"left_stripe",
				HzDockBar {
					side = "left",
					top = left_stripe.top,
					bottom = left_stripe.bottom,
					pressed = function(): { string }
						local out = {}
						if has_left() then
							table.insert(out, "files")
						end
						if has_bottom() then
							table.insert(out, get("bottom_tool"))
						end
						return out
					end,
					on_press = press_left,
				}
			),
			ui.row { grow = 1, min_w = 0, min_h = 0, items = "stretch", columns },
			region(
				"right_stripe",
				HzDockBar {
					side = "right",
					top = right_stripe.top,
					bottom = right_stripe.bottom,
					pressed = function(): { string }
						return if has_right() then { "apollo" } else {}
					end,
					on_press = press_right,
				}
			),
		},
		region("status", props.status_bar or ui.div {}),
	}
	if props.style == "embedded" then
		root.rounded = "$horizon.radius.window"
		root.shadow = "$horizon.shadow.elevation4"
		root.inset_shadow = "$horizon.inset.elevation4"
	end
	return ui.column(root)
end)
