-- HzAgentLiveView: a window onto what the agent is doing right now: the
-- screen it drives, a running action log, its progress, and Pause, Take
-- over and Stop (web: horizon-ui `AgentLiveView`,
-- components/ai/AgentLiveView.tsx).
--
--   HzAgentLiveView {
--       agent_name = "Apollo", task = "Updating billing dashboard", state = "acting",
--       frame = HzAgentLiveView.MockBrowser { active = true },
--       log = entries,              -- { { time = "10:42:07", text = "Opened Billing" }, … }, a list or a state
--       progress = 45,              -- 0 to 100: a value, a state or a function
--       on_pause = pause, on_stop = stop, on_take_over = take_over,
--   }
--
-- A window-radius surface with the third shadow; while the agent is live
-- (thinking, acting) a 1-point ring in the AI colour (`hz-ai-ring`, ai_2 at
-- 80%: docs/Gaps.md), else a hairline ring outside. Header (16 in, 12
-- down): HzAgentStatus (the name, the state, the task as its detail) and,
-- live, an ai "LIVE" badge with the pulsing ai dot (HzLiveDot). Under it an
-- xs HzProgressBar (ai while live, ink otherwise). Then the frame (`frame`,
-- any node; HzAgentLiveView.MockBrowser is the web's stand-in page) 12 in
-- on the well, beside a `horizon.live_view.log` column with a hairline on
-- its left: "Action log" (caps xs fg_subtle) over the entries, 8 apart, at
-- most `horizon.live_view.log_max` tall and scrolling (HzScrollArea, kept
-- at its end as entries come): each the time (mono xs fg_subtle, tabular)
-- over the text (sm), the newest in fg and the rest muted. An entry added
-- while shown slides up into place (6, `horizon.duration.3`; not as it
-- mounts or reloads, nor under reduced motion), and is announced (a
-- polite live region). Footer (a hairline above, 16 in, 12 down): sm
-- Pause, Take over and Stop (its square in danger) and the rounded
-- percentage (sm muted, tabular) at the end. Pause and Stop are disabled
-- unless the agent is working (thinking, acting, waiting); Take over once
-- it is done.

local HzAgentStatus = require("@self/agent_status")
local HzBadge = require("@self/badge")
local HzButton = require("@self/button")
local HzLiveDot = require("@self/live_dot")
local HzProgressBar = require("@self/progress_bar")
local HzScrollArea = require("@self/scroll_area")
local HzSkeleton = require("@self/skeleton")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type State = HzAgentStatus.State
export type Entry = { time: string, text: string }
export type Props = {
	agent_name: string?,
	task: string?,
	state: State?,
	frame: Node?,
	log: any?,
	progress: any?,
	on_pause: (() -> ())?,
	on_stop: (() -> ())?,
	on_take_over: (() -> ())?,
}

-- web WORKING (Pause and Stop) and LIVE (the ring, the badge, the ai bar).
local WORKING: { [State]: boolean } =
	{ idle = false, thinking = true, acting = true, waiting = true, error = false, done = false }

-- hz-literal: the stop glyph in an sm button (web Button sm `[&_svg]:size-3.5`),
-- a literal there too.
local SM_ICON = 14
-- hz-literal: percent of the bar (web `Math.round(progress)%`).
local PERCENT = 100

local M = {}

-- Stable keys from an entry's time and text; an exact repeat gets a
-- counter (web `entryKeys`).
function M.entry_keys(log: { Entry }): { string }
	local seen: { [string]: number } = {}
	local out = {}
	for i, e in log do
		local k = `{e.time}|{e.text}`
		local n = seen[k] or 0
		seen[k] = n + 1
		out[i] = if n > 0 then `{k}#{n}` else k
	end
	return out
end

local function caps(text: string): Node
	return control.text {
		string.upper(text),
		literal = true,
		font = "$horizon.font.mono",
		text_size = "$horizon.text.xs.size",
		line_height = "$horizon.text.xs.line",
		letter_spacing = "$horizon.text.xs.caps",
		weight = "$horizon.weight.caps",
		color = "$horizon.color.fg_subtle",
	}
end

-- A hairline along one inside edge (the web's `hz-hairline-*`).
local function hairline(side: "top" | "bottom" | "left"): Node
	local p: { [any]: any } = { absolute = true, bg = "$horizon.color.line", aria_hidden = true }
	if side == "left" then
		p.left, p.top, p.bottom, p.w = 0, 0, 0, 1
	else
		p.left, p.right, p.h = 0, 0, 1
		p[side] = 0
	end
	return ui.div(p)
end

-- The cursor's path (motion.css hz-cursor-path, in percent of the page:
-- 0% and 100%, 25%, 50%, 75%).
-- hz-literal: the web's keyframes, literals there too.
local PATH = { { 18, 28 }, { 64, 24 }, { 72, 62 }, { 30, 70 }, { 18, 28 } }
local CURSOR_MS = 8000 -- hz-literal: hz-animate-cursor's period

-- Where along the path the cursor is at `t` (0 to 4, a leg a unit).
-- hz-literal: indices and counts below (a leg's two ends, an axis 1 or 2), no sizes.
local function along(t: number, axis: number): string
	local leg = math.clamp(math.floor(t), 0, #PATH - 2)
	local f = t - leg
	local a, b = PATH[leg + 1][axis], PATH[leg + 2][axis]
	return `{a + (b - a) * f}%`
end

-- The page's cursor: still at its first point, or (live, outside static
-- rendering and reduced motion) walking the path every 8 s.
local Cursor = ui.component(function(props: { active: boolean }): Node
	local still = ui.use_context("horizon.static", false) or ui.prefers.reduced_motion:peek()
	local walking = props.active and not still
	local t = ui.use_state(0)
	if walking then
		ui.effect(function()
			local legs = {}
			for i = 0, #PATH - 1 do
				legs[i + 1] = i
			end
			local walk = anime.animate(t, {
				value = legs,
				duration = CURSOR_MS,
				ease = ui.theme.get("horizon.ease.in_out") :: string,
				loop = true,
			})
			ui.on_cleanup(function()
				walk:cancel()
			end)
		end)
	end
	local half = -control.points("$horizon.live_view.cursor") / 2 -- hz-literal: centred on the point
	local p: { [any]: any } = {
		absolute = true,
		aria_hidden = true,
		pointer_events = "none",
		-- hz-literal: axes 1 (left) and 2 (top), indices.
		left = if walking then function(): string
			return along(t:get(), 1)
		end else along(0, 1),
		top = if walking then function(): string
			return along(t:get(), 2)
		end else along(0, 2),
		x = half,
		y = half,
		w = "$horizon.live_view.cursor",
		h = "$horizon.live_view.cursor",
		rounded = "$radius.full",
		outline = "$horizon.live_view.cursor_ring",
		outline_color = "$horizon.color.surface",
	}
	if props.active then
		for k, v in hzDepth.ai_fill() do
			p[k] = v
		end
		p.shadow = "$horizon.shadow.ai_glow"
	else
		p.bg = "$horizon.color.fg_subtle"
	end
	return ui.div(p)
end)

export type MockBrowserProps = { url: string?, cursor: boolean?, active: boolean? }

-- The web's stand-in for the page the agent drives (`MockBrowser`; the
-- design previews' `Frame` is it without the cursor): a card with a bar
-- (three lights, the address in a well pill) over placeholder content, and
-- a cursor (`cursor`, default true) in the AI fill while `active`.
function M.MockBrowser(props: MockBrowserProps?): Node
	local p: MockBrowserProps = props or {}
	local content: { [any]: any } = {
		aria_hidden = true,
		relative = true,
		grow = 1,
		w_full = true,
		gap = "$horizon.space.12",
		p = "$horizon.space.16",
		-- hz-literal: the placeholder's sizes (web `<Skeleton width={150}
		-- height={14} />`, `height={58}`), literals there too.
		HzSkeleton { width = 150, height = 14 },
		ui.row {
			w_full = true,
			gap = "$horizon.space.12",
			ui.column { grow = 1, basis = 0, HzSkeleton { height = 58, radius = "card" } },
			ui.column { grow = 1, basis = 0, HzSkeleton { height = 58, radius = "card" } },
			ui.column { grow = 1, basis = 0, HzSkeleton { height = 58, radius = "card" } },
		},
		HzSkeleton { lines = 4 },
	}
	if p.cursor ~= false then
		table.insert(content, Cursor { active = p.active == true })
	end
	local lights: { [any]: any } = { gap = "$horizon.space.6", shrink = 0, aria_hidden = true }
	for _ = 1, 3 do -- hz-literal: three lights
		table.insert(lights, ui.div {
			w = "$horizon.live_view.light",
			h = "$horizon.live_view.light",
			rounded = "$radius.full",
			bg = "$horizon.color.line_strong",
		})
	end
	return ui.column {
		class = "hz-mock-browser",
		w_full = true,
		h_full = true,
		min_h = "$horizon.live_view.frame_min",
		overflow = "hidden",
		rounded = "$horizon.radius.card",
		bg = "$horizon.color.surface",
		shadow = "$horizon.shadow.elevation2",
		inset_shadow = "$horizon.inset.elevation2",
		outline = 1,
		outline_color = "$horizon.color.line",
		ui.row {
			w_full = true,
			h = "$horizon.live_view.bar",
			shrink = 0,
			relative = true,
			items = "center",
			gap = "$horizon.space.8",
			px = "$horizon.space.12",
			bg = "$horizon.color.hover_2",
			hairline("bottom"),
			ui.row(lights),
			ui.row {
				-- hz-literal: the address pill's share of the bar (web `w-3/5`).
				w = "60%",
				h = "$horizon.live_view.address",
				mx = "auto",
				items = "center",
				justify = "center",
				px = "$horizon.space.12",
				rounded = "$radius.full",
				bg = "$horizon.color.well",
				shadow = "$horizon.shadow.well",
				inset_shadow = "$horizon.inset.well",
				control.text {
					p.url or "billing.example.test/plans",
					literal = true,
					truncate = true,
					min_w = 0,
					font = "$horizon.font.mono",
					text_size = "$horizon.text.xs.size",
					line_height = "$horizon.text.xs.line",
					color = "$horizon.color.fg_subtle",
				},
			},
		},
		ui.column(content),
	}
end

-- One log entry; an entry that came while shown slides up into place.
local Entry = ui.component(function(props: { entry: Entry, newest: boolean, enters: boolean }): Node
	local motion = if props.enters then control.motion("horizon.duration.3", "horizon.ease.out") else nil
	local shown = ui.use_state(if motion then 0 else 1)
	if motion then
		ui.effect(function()
			local entering = anime.animate(shown, { value = 1, duration = motion.duration, ease = motion.ease })
			ui.on_cleanup(function()
				entering:cancel()
			end)
		end)
	end
	local rise = control.points("$horizon.space.6")
	return ui.column {
		role = "listitem",
		w_full = true,
		gap = "$horizon.space.2",
		shrink = 0,
		opacity = if motion then shown else nil,
		y = if motion then ui.map(shown, { from = { 0, 1 }, to = { rise, 0 } }) else nil,
		class = if props.newest then "hz-live-entry hz-live-newest" else "hz-live-entry",
		control.text {
			props.entry.time,
			literal = true,
			tabular = true,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			color = "$horizon.color.fg_subtle",
		},
		control.text {
			props.entry.text,
			literal = true,
			wrap = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			color = if props.newest then "$horizon.color.fg" else "$horizon.color.fg_muted",
		},
	}
end)

local HzAgentLiveView = ui.component(function(props: Props): Node
	local state: State = props.state or "acting"
	assert(WORKING[state] ~= nil, `HzAgentLiveView: no state "{state}"`)
	local live = HzAgentStatus.is_live(state)
	local working = WORKING[state]
	local log = if control.is_state(props.log) then props.log else ui.use_state(props.log or {})
	local function progress(): number
		return control.value(props.progress) or 0
	end
	-- The log as keyed rows, the newest marked (web `keys`, `newest`).
	local entries = ui.computed(function(): { any }
		local list = log:get()
		local keys = M.entry_keys(list)
		local out = {}
		for i, e in list do
			out[i] = { key = keys[i], time = e.time, text = e.text, newest = i == #list }
		end
		return out
	end)
	-- What was there as it mounted (or reloaded) never slides in.
	local initial: { [string]: boolean } = {}
	for _, e in entries:peek() do
		initial[e.key] = true
	end
	local task = props.task

	local header: { [any]: any } = {
		w_full = true,
		items = "center",
		gap = "$horizon.space.12",
		px = "$horizon.space.16",
		py = "$horizon.space.12",
		shrink = 0,
		ui.row {
			grow = 1,
			min_w = 0,
			HzAgentStatus { state = state, name = props.agent_name or "", detail = task },
		},
	}
	if live then
		table.insert(header, HzBadge {
			text = "LIVE",
			tone = "ai",
			size = "md",
			leading = HzLiveDot { kind = "ai" },
		})
	end

	local log_column = ui.column {
		w = "$horizon.live_view.log",
		shrink = 0,
		min_h = 0,
		relative = true,
		hairline("left"),
		ui.row {
			px = "$horizon.space.12",
			pt = "$horizon.space.12",
			pb = "$horizon.space.6",
			caps("Action log"),
		},
		HzScrollArea {
			role = "list",
			label = "Action log",
			grow = 1,
			w_full = true,
			max_height = "$horizon.live_view.log_max",
			gap = "$horizon.space.8",
			px = "$horizon.space.12",
			pb = "$horizon.space.12",
			ui.each(entries, function(item: any): Node
				return Entry {
					entry = item,
					newest = item.newest,
					enters = item.newest and not initial[item.key],
				}
			end, {
				key = function(item: any): string
					return item.key
				end,
				w_full = true,
				gap = "$horizon.space.8",
			}),
		},
		-- The newest entry, announced once (web `role="status"`, sr-only).
		control.text {
			function(): string
				local list = log:get()
				local last = list[#list]
				return if last then last.text else ""
			end,
			literal = true,
			live = "polite",
			absolute = true,
			w = 1,
			h = 1,
			overflow = "hidden",
			opacity = 0,
			pointer_events = "none",
		},
	}

	local stop_icon = icons.svg("stop", { size = SM_ICON, tint = "$horizon.color.danger", aria_hidden = true })
	local footer = ui.row {
		w_full = true,
		shrink = 0,
		relative = true,
		items = "center",
		gap = "$horizon.space.8",
		px = "$horizon.space.16",
		py = "$horizon.space.12",
		hairline("top"),
		HzButton { title = "Pause", size = "sm", icon = "pause", disabled = not working, action = props.on_pause },
		HzButton { title = "Take over", size = "sm", icon = "user", disabled = state == "done", action = props.on_take_over },
		HzButton { title = "Stop", size = "sm", icon = stop_icon, disabled = not working, action = props.on_stop },
		ui.div { grow = 1 },
		control.text {
			function(): string
				return `{math.round(progress())}%`
			end,
			literal = true,
			tabular = true,
			shrink = 0,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			color = "$horizon.color.fg_muted",
		},
	}

	local root: { [any]: any } = {
		role = "group",
		label = "Agent live view",
		class = "hz-agent-live-view",
		w_full = true,
		overflow = "hidden",
		rounded = "$horizon.radius.window",
		bg = "$horizon.color.surface",
		shadow = "$horizon.shadow.elevation3",
		inset_shadow = "$horizon.inset.elevation3",
		font = "$horizon.font.sans",
		ui.row(header),
		HzProgressBar {
			size = "xs",
			tone = if live then "ai" else "neutral",
			value = function(): number
				return math.clamp(progress(), 0, PERCENT)
			end,
			label = if task then `{task} progress` else "Progress",
		},
		ui.row {
			w_full = true,
			grow = 1,
			min_h = 0,
			items = "stretch",
			ui.column {
				grow = 1,
				basis = 0,
				min_w = 0,
				bg = "$horizon.color.well",
				p = "$horizon.space.12",
				props.frame,
			},
			log_column,
		},
		footer,
	}
	if live then
		-- (Over what it holds, as the web ring's `::before`.)
		root.border = 1
		root.border_color = "$horizon.depth.ai_ring"
		root.border_over = true
	else
		root.outline = 1
		root.outline_color = "$horizon.color.line"
	end
	return ui.column(root)
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzAgentLiveView(props)
	end,
})
