-- The roving keyboard model of Horizon's vertical lists (native
-- `HzListNavigation` and `HzListKey`, Components/Data/HzTrackList.swift;
-- web `useRoving`, ruling R59): one Tab stop, arrows move one item and
-- clamp at the ends, Home and End jump to them, Page Up and Page Down move
-- a page; disabled items are skipped and never take the tab stop. Pure
-- functions over a list's ids, shared by HzTrackList and HzSessionList
-- (and tested as they are).
--
--   local key = roving.key(e.key)            -- "up", "down", …, or nil
--   local to = roving.target(key, cursor, ids, { is_disabled = off })

local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Key = "up" | "down" | "home" | "end" | "page_up" | "page_down"

export type Options = {
	-- Items per page for Page Up and Page Down (1 when not given).
	page: number?,
	is_disabled: ((id: any) -> boolean)?,
}

local M = {}

local KEYS: { [string]: Key } = {
	ArrowUp = "up",
	ArrowDown = "down",
	Home = "home",
	End = "end",
	PageUp = "page_up",
	PageDown = "page_down",
}

-- The list key for a zgx key name (`e.key`), if it is one.
function M.key(name: string): Key?
	return KEYS[name]
end

-- Whether a key event carries a modifier the lists leave to the app
-- (Command, Control, Option: native `handleKey`'s guard).
function M.modified(e: any): boolean
	return e.meta == true or e.ctrl == true or e.alt == true or e.cmd == true
end

local function enabled(ids: { any }, is_disabled: ((id: any) -> boolean)?): { any }
	if not is_disabled then
		return ids
	end
	local out = {}
	for _, id in ids do
		if not is_disabled(id) then
			table.insert(out, id)
		end
	end
	return out
end

local function index(list: { any }, id: any): number?
	if id == nil then
		return nil
	end
	return table.find(list, id)
end

-- The tab stop: the focused item, else the selected one, else the first
-- enabled item (nil when every item is disabled).
function M.tab_stop(focused: any, selected: any, ids: { any }, is_disabled: ((id: any) -> boolean)?): any
	local on = enabled(ids, is_disabled)
	if index(on, focused) then
		return focused
	elseif index(on, selected) then
		return selected
	end
	return on[1]
end

-- The item `key` moves to from `current`. A `current` that is missing or
-- disabled acts as the first enabled item. Nil when every item is disabled.
function M.target(key: Key, current: any, ids: { any }, options: Options?): any
	local o = options or {}
	local on = enabled(ids, o.is_disabled)
	if #on == 0 then
		return nil
	end
	local cur = index(on, current) or 1
	local step = math.max(1, o.page or 1)
	local to = cur
	if key == "home" then
		to = 1
	elseif key == "end" then
		to = #on
	elseif key == "up" then
		to = cur - 1
	elseif key == "down" then
		to = cur + 1
	elseif key == "page_up" then
		to = cur - step
	elseif key == "page_down" then
		to = cur + step
	end
	return on[math.clamp(to, 1, #on)]
end

-- A glide id for one list (call it in the list's build): every highlight of
-- the list shares it. Nil under reduced motion: then the highlight lands at
-- once.
local made = 0
function M.glide(): string?
	if ui.prefers.reduced_motion:peek() then
		return nil
	end
	made += 1
	return `horizon.glide.{made}`
end

-- The raised highlight under a list's hovered row (web `useGlide`'s one
-- `bg-hz-key shadow-hz-key` keycap, native `hzRaisedHighlight`): a keycap
-- filling its row, under the row's content (put it first). Every highlight
-- of one list shares `glide` (`M.glide()`), so the one that appears under
-- the next row starts at the last one's box and moves to its own
-- (`layout_id`) as the web's glides; one appearing with none showing
-- appears in place. `radius` is the row's corner token.
function M.highlight(glide: string?, radius: string): Node
	return ui.div(hzDepth("key", {
		absolute = true,
		left = 0,
		top = 0,
		right = 0,
		bottom = 0,
		rounded = radius,
		pointer_events = "none",
		aria_hidden = true,
		class = "hz-glide",
		layout_id = glide,
		layout_ease = if glide then ui.theme.get("horizon.ease.out") else nil,
		layout_duration = if glide then ui.theme.get("horizon.duration.2") else nil,
	}))
end

-- The selection fill under a row's content, over its highlight (the web
-- row's own `bg-hz-selected`, which sits over the glide): shown while `on()`;
-- `color` a token or a function of one.
function M.fill(on: () -> boolean, color: any, radius: string): Node
	return ui.show(
		on,
		ui.div {
			absolute = true,
			left = 0,
			top = 0,
			right = 0,
			bottom = 0,
			rounded = radius,
			bg = color,
			pointer_events = "none",
			aria_hidden = true,
			class = "hz-row-selected",
		}
	)
end

-- The focus ring on the keyboard's row (web `hz-focus-ring` on the focused
-- option): the list holds focus, so its row draws the ring while `on()`.
function M.ring(on: () -> boolean, radius: string): Node
	return ui.show(
		on,
		ui.div {
			absolute = true,
			left = 0,
			top = 0,
			right = 0,
			bottom = 0,
			rounded = radius,
			outline = control.ring.outline,
			outline_offset = control.ring.outline_offset,
			outline_color = control.ring.outline_color,
			pointer_events = "none",
			aria_hidden = true,
			class = "hz-row-ring",
		}
	)
end

return M
