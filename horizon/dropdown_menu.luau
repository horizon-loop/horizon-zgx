-- HzDropdownMenu: an HzMenu opened from a trigger (web: horizon-ui
-- `DropdownMenu` and `ContextMenu`, components/overlays/DropdownMenu.tsx,
-- ContextMenu.tsx; desktop HzDropdownMenu, `hzDropdownMenu`,
-- `hzContextMenu`, Overlays/HzDropdownMenu.swift).
--
--   HzDropdownMenu { items = { … } }       -- behind a ghost "More actions" icon button
--   HzDropdownMenu { items = { … }, align = "end", trigger = function(toggle)
--       return HzButton { title = "Options", action = toggle }
--   end }
--   hzDropdownMenu(chevron, { items = { … }, is_presented = open, align = "end" })  -- any node you toggle
--   hzContextMenu(row, { … })               -- right-click (Control-click) or Shift-F10 on `row`
--
-- The menu opens `side` of the trigger (default below), lined up with its
-- `align` edge (default start), 6 away, flipping and staying in the window
-- (zgx's `ui.popover`). Opened from the keyboard (Return, Space or Down on
-- the trigger) its first row starts highlighted; from a click none is. It
-- takes focus as it opens; Escape, choosing a row or a click outside close
-- it, and focus goes back to the trigger. `is_presented` (a state) controls
-- it from outside (a mock pins it open). A context menu opens at the
-- pointer, 2 to its right (Radix's offset), its top at the pointer.

local HzIconButton = require("@self/icon_button")
local HzMenu = require("@self/menu")
local HzTooltip = require("@self/tooltip")
local control = require("@self/control")

export type Side = "top" | "bottom" | "left" | "right"
export type Align = "start" | "center" | "end"
export type Options = {
	items: { HzMenu.Item },
	is_presented: any,
	side: Side?,
	align: Align?,
}
export type Props = {
	items: { HzMenu.Item },
	is_presented: any?,
	side: Side?,
	align: Align?,
	trigger: ((toggle: () -> ()) -> Node)?,
}

-- The popover's own panel stays out of sight: the menu is the tray.
local CLEAR = {
	p = 0,
	w = "max-content",
	bg = "$horizon.depth.clear",
	border = 0,
	rounded = 0,
	shadow = false,
}

local function popover(props: { [string]: any }): Node
	for k, v in CLEAR do
		props[k] = v
	end
	return ui.popover(props)
end

-- `node` with the menu hung on it (native `.hzDropdownMenu`).
local Attached = ui.component(function(props: { node: Node, options: Options }): Node
	local opts = props.options
	local open = opts.is_presented
	assert(control.is_state(open), "hzDropdownMenu: is_presented must be a state")
	local by_keyboard = ui.use_state(false)
	return ui.div {
		shrink = 0,
		-- Return, Space or Down on the closed trigger open it from the keyboard.
		on_key = function(e: KeyEvent): boolean
			if open:peek() then
				return false
			end
			if e.key == "Enter" or e.key == " " or e.key == "ArrowDown" then
				by_keyboard:set(true)
				open:set(true)
				return true
			end
			return false
		end,
		on_press = function()
			by_keyboard:set(false)
		end,
		popover {
			open = open,
			anchor = props.node,
			label = "Menu",
			autofocus = false,
			placement = {
				side = opts.side or "bottom",
				align = opts.align or "start",
				offset = control.points("$horizon.space.6"),
			},
			-- Built as it opens: the highlight starts afresh each time.
			build = function(): Node
				return HzMenu {
					items = opts.items,
					highlights_first = by_keyboard:peek(),
					on_dismiss = function()
						open:set(false)
					end,
				}
			end,
		},
	}
end)

local function attach(node: Node, options: Options): Node
	return Attached { node = node, options = options }
end

local HzDropdownMenu = ui.component(function(props: Props): Node
	local open = control.binding(props.is_presented, false)
	local function toggle()
		open:set(not open:peek())
	end
	local trigger = if props.trigger
		then props.trigger(toggle)
		else HzTooltip {
			text = "More actions",
			side = "top",
			HzIconButton { icon = "moreVertical", label = "More actions", tooltip = false, action = toggle },
		}
	return attach(trigger, { items = props.items, is_presented = open, side = props.side, align = props.align })
end)

-- `node` opening the menu at the pointer on a secondary click, or under
-- what has focus on Shift-F10 / the Menu key (native `.hzContextMenu`).
-- `location` (a state of `{ x, y }` in the node's points) and
-- `is_presented` control it (a mock pins it open at a point).
local Context = ui.component(function(props: {
	node: Node,
	items: { HzMenu.Item },
	is_presented: any?,
	location: any?,
}): Node
	local open = control.binding(props.is_presented, false)
	local at = control.binding(props.location, { x = 0, y = 0 })
	local nudge = control.points("$horizon.space.2")
	return ui.div {
		relative = true,
		shrink = 0,
		context_menu = function(e: PointerEvent): any
			at:set({ x = e.local_x + nudge, y = e.local_y })
			open:set(true)
			-- (No zgx menu: this one draws its own.)
			return nil
		end,
		props.node,
		popover {
			open = open,
			label = "Context menu",
			autofocus = false,
			placement = { side = "bottom", align = "start", offset = 0 },
			-- A point to open at: an empty box where the pointer was.
			anchor = ui.div {
				absolute = true,
				w = 0,
				h = 0,
				pointer_events = "none",
				left = function(): number
					return at:get().x
				end,
				top = function(): number
					return at:get().y
				end,
			},
			build = function(): Node
				return HzMenu {
					items = props.items,
					on_dismiss = function()
						open:set(false)
					end,
				}
			end,
		},
	}
end)

local function context(node: Node, items: { HzMenu.Item }, options: { is_presented: any?, location: any? }?): Node
	local opts = options or {}
	return Context { node = node, items = items, is_presented = opts.is_presented, location = opts.location }
end

return setmetatable({ attach = attach, context = context }, {
	__call = function(_, props: Props): Node
		return HzDropdownMenu(props)
	end,
})
