-- HzToast: a notification card, and the stack that shows them (web:
-- horizon-ui `Toaster`/`toast`, components/feedback/Toast.tsx; desktop
-- `HzToastCard`, native `HzToast`).
--
--   HzToast { message = "Pushed 3 commits", description = "main to origin/main", tone = "success" }
--
--   HzToast.Stack {}                                   -- once, in the window's root
--   local id = HzToast.show { message = "Build failed", tone = "danger",
--       action_title = "Open log", action = open_log }
--   HzToast.dismiss(id)
--
-- The card (web `ToastCard`): `horizon.toast.width` wide, the raised fill,
-- elevation 3, radius card, padding 12; a tone icon, the message (text.md
-- medium) over an optional description (text.base, fg_muted), an optional
-- ghost action button, and a ghost close button. The ai tone has a bar of
-- the ai gradient down its leading edge.
--
-- The stack keeps data, never functions, in `ui.shared("horizon.toasts")`
-- (so it survives a reload and any script can show one), written in place
-- (`push`, `remove`, `set_key`) and shown with a keyed `ui.each`, newest at
-- the bottom, at most `max` (default 5). Each card owns its timer through
-- an effect: it starts when the card shows, pauses while the pointer is over
-- the card, restarts when the toast is shown again under the same id, and
-- goes with the card. Nothing runs once the stack is empty. Never zgx's
-- `ui.toast`.

local HzButton = require("@self/button")
local HzIconButton = require("@self/icon_button")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")
local tone = require("@self/tone")

export type Tone = tone.Tone
export type Props = {
	message: string,
	description: string?,
	-- Desktop: picks the icon and its colour (web `tone`).
	tone: Tone?,
	icon: string?,
	-- Native: the icon's colour, default "risk".
	icon_tone: Tone?,
	action_title: string?,
	action: (() -> ())?,
	-- Shows the close button.
	on_dismiss: (() -> ())?,
}
export type Options = {
	message: string,
	description: string?,
	tone: Tone?,
	icon: string?,
	icon_tone: Tone?,
	action_title: string?,
	action: (() -> ())?,
	-- Milliseconds before it goes (default `horizon.toast.duration`);
	-- `math.huge` keeps it until dismissed.
	duration: number?,
	-- Reusing an id replaces that toast in place (its clock starts again).
	id: string?,
}

-- The web's toneIcon and the colour it is drawn in (TONE_FG; ai is TONE_TEXT).
local TONE_ICON: { [string]: string } = {
	success = "checkCircle",
	ok = "checkCircle",
	warning = "alert",
	warn = "alert",
	danger = "alertCircle",
	risk = "alertCircle",
	ai = "sparkles",
}
local TONE_INK: { [string]: string } = {
	neutral = "$horizon.color.fg_muted",
	ai = "$horizon.color.ai_2",
}

local function ink(name: Tone): string
	return TONE_INK[name] or tone.of(name).fg
end

-- The ai tone's edge bar: the web's `bg-hz-ai` gradient (110°, ai_1, ai_2
-- at 55%, ai_3) seen down a 2-point strip is its middle, ai_2 (Gaps.md).
local function ai_bar(): Node
	return ui.div {
		absolute = true,
		left = 0,
		top = 0,
		bottom = 0,
		w = "$horizon.toast.bar",
		bg = "$horizon.color.ai_2",
	}
end

local Card = ui.component(function(props: Props): Node
	local name: Tone? = props.tone
	local glyph = props.icon or (if name then TONE_ICON[name] or "info" else nil)
	local color = if props.icon_tone then ink(props.icon_tone)
		elseif name then ink(name)
		else ink("risk")
	-- (Negative margins in the web: `-ml-2.5` on the action, `-mr-1 -mt-1`
	-- on the close button. A transform here: nothing follows either.)
	local nudge = control.points("$horizon.space.4")
	local pull = control.points("$horizon.space.10")
	return ui.row(hzDepth("popover", {
		role = if name == "danger" or name == "risk" then "alert" else nil,
		w = "$horizon.toast.width",
		bg = "$horizon.color.raised",
		p = "$horizon.space.12",
		gap = "$horizon.space.12",
		items = "start",
		overflow = "hidden",
		if name == "ai" then ai_bar() else nil,
		if glyph
			then ui.row {
				mt = "$horizon.space.2",
				shrink = 0,
				icons.svg(glyph :: any, { tint = color }),
			}
			else nil,
		ui.column {
			grow = 1,
			min_w = 0,
			control.text {
				props.message,
				literal = true,
				wrap = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.md.size",
				line_height = "$horizon.text.md.line",
				weight = "$horizon.weight.medium",
				color = "$horizon.color.fg",
			},
			if props.description
				then control.text {
					props.description,
					literal = true,
					wrap = true,
					mt = "$horizon.space.2",
					font = "$horizon.font.sans",
					text_size = "$horizon.text.base.size",
					line_height = "$horizon.text.base.line",
					color = "$horizon.color.fg_muted",
				}
				else nil,
			if props.action_title
				then ui.row {
					mt = "$horizon.space.6",
					x = -pull,
					HzButton {
						title = props.action_title,
						variant = "ghost",
						size = "sm",
						action = props.action,
					},
				}
				else nil,
		},
		if props.on_dismiss
			then ui.row {
				shrink = 0,
				x = nudge,
				y = -nudge,
				HzIconButton {
					icon = "x",
					label = "Dismiss notification",
					variant = "ghost",
					size = "sm",
					action = props.on_dismiss,
				},
			}
			else nil,
	}))
end)

-- The stack's store: data only. `seq` counts every show (kept across
-- reloads, so neither ids nor rows ever repeat): each show is a row of its
-- own (`n`), so a replaced toast's clock starts again.
local toasts = ui.shared("horizon.toasts", {})
local seq = ui.shared("horizon.toasts.seq", 0)
-- The functions toasts run, by id: not data, so kept beside the store (a
-- reload forgets them, and the button then only dismisses).
local actions: { [string]: () -> () } = {}

-- hz-literal: a count. Without a stack nothing trims the store: the newest this many are kept.
local STORE_CAP = 20
local STICKY = -1

local M = {}

local function index_of(id: string): number?
	for i, t in toasts:peek() do
		if t.id == id then
			return i
		end
	end
	return nil
end

-- Shows a toast; returns its id.
function M.show(opts: Options): string
	seq:set(seq:peek() + 1)
	local n = seq:peek()
	local id = opts.id or `hz-toast-{n}`
	local entry = {
		id = id,
		message = opts.message,
		description = opts.description,
		tone = opts.tone,
		icon = opts.icon,
		icon_tone = opts.icon_tone,
		action_title = opts.action_title,
		duration = if opts.duration == math.huge then STICKY else opts.duration,
		n = n,
	}
	actions[id] = opts.action
	local i = index_of(id)
	if i then
		toasts:set_key(i, entry)
	else
		toasts:push(entry)
		local over = #toasts:peek() - STORE_CAP
		for _ = 1, over do
			actions[toasts:peek()[1].id] = nil
			toasts:remove(1)
		end
	end
	return id
end

-- Dismisses toast `id`, or every toast.
function M.dismiss(id: string?)
	ui.batch(function()
		if id == nil then
			table.clear(actions)
			toasts:set({})
			return
		end
		local i = index_of(id)
		if i then
			actions[id] = nil
			toasts:remove(i)
		end
	end)
end

-- One toast of the stack: its card and its timer. A replaced entry (`show`
-- with its id) is a row of its own, so its clock starts again.
local Live = ui.component(function(props: { toast: any }): Node
	local t = props.toast
	local id: string = t.id
	local hovered = ui.use_state(false)
	-- What is left of its time, kept while the pointer pauses it.
	local left: number = t.duration or (ui.theme.get("horizon.toast.duration") :: number)
	ui.effect(function()
		if left == STICKY or hovered:get() then
			return
		end
		local started = ui.now()
		local stop = ui.after(left, function()
			M.dismiss(id)
		end)
		ui.on_cleanup(function()
			stop()
			left = math.max(0, left - (ui.now() - started))
		end)
	end)
	return ui.row {
		on_hover = function(inside: boolean)
			hovered:set(inside)
		end,
		Card {
			message = t.message,
			description = t.description,
			tone = t.tone,
			icon = t.icon,
			icon_tone = t.icon_tone,
			action_title = t.action_title,
			action = function()
				local run = actions[id]
				M.dismiss(id)
				if run then
					run()
				end
			end,
			on_dismiss = function()
				M.dismiss(id)
			end,
		},
	}
end)

-- The stack, over the window's bottom right corner (web `Toaster`
-- `bottom-right`, 16 in): a layer, so it takes no focus and the pointer
-- passes through but for the cards. `max`: the newest shown (older ones
-- are dropped from the store, their timers with them).
M.Stack = ui.component(function(props: { max: number? }): Node
	local max = props.max or 5 -- hz-literal: a count (web Toaster `max = 5`)
	ui.effect(function()
		local over = #toasts:get() - max
		if over > 0 then
			ui.batch(function()
				for _ = 1, over do
					actions[toasts:peek()[1].id] = nil
					toasts:remove(1)
				end
			end)
		end
	end)
	local reduced = (ui.prefers :: any).reduced_motion:peek()
	local ease = ui.theme.get("horizon.ease.out")
	return ui.layer {
		placement = {
			x = "end",
			y = "end",
			inset = control.points("$horizon.space.16"),
		},
		ui.each(toasts, function(item: any): Node
			return Live { toast = item }
		end, {
			key = function(t: any): number
				return t.n
			end,
			gap = "$horizon.space.8",
			items = "end",
			-- (web `hz-animate-slide-up` in, `hz-animate-fade-out` out; the
			-- rows there as it mounts or reloads don't play it.)
			enter = if reduced
				then nil
				else {
					opacity = { 0, 1 },
					y = { control.points("$horizon.space.6"), 0 },
					duration = ui.theme.get("horizon.duration.3"),
					ease = ease,
				},
			exit = if reduced
				then nil
				else { opacity = { 1, 0 }, duration = ui.theme.get("horizon.duration.1"), ease = ease },
		}),
	}
end)

-- The live store (read it; write through `show` and `dismiss`).
M.toasts = toasts

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return Card(props)
	end,
})
