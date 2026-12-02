-- HzAgentStatus: the agent's live state (web: horizon-ui `AgentStatus`,
-- components/ai/AgentStatus.tsx; desktop `HzAgentStatus`,
-- Components/AI/HzAgentStatus.swift): a bot avatar with a state ring, its
-- name, a status label, the model id, what it is doing, the elapsed time.
--
--   HzAgentStatus { name = "Apollo", state = "acting", detail = "Editing InvoiceService.kt", elapsed_milliseconds = 84000, model = "apollo-deep" }
--
-- Full: a 32 avatar 12 before a column; its first row (base text, 8 apart)
-- is the name (medium), the label (the AI colour while live, muted
-- otherwise), the model (mono xs muted) and the time (sm muted, tabular)
-- pushed to the end; the detail (sm muted, one line) under it. `compact`:
-- one 24-tall row, a 20 avatar, the detail filling the room. The live states
-- (thinking, acting) glow (`ai_glow`) and pulse a ring in ai_2 (at rest
-- under reduced motion or static rendering, `horizon.static`); waiting,
-- error and done put a 10 dot (done: 14, with a check) on the avatar's
-- corner, ringed 2 with the surface.

local HzAvatar = require("@self/avatar").HzAvatar
local control = require("@self/control")
local icons = require("@self/icons")

export type State = "idle" | "thinking" | "acting" | "waiting" | "error" | "done"
export type Props = {
	name: string,
	state: State?,
	detail: string?,
	elapsed_milliseconds: number?,
	model: string?,
	compact: boolean?,
}

local M = {}

-- web AGENT_STATE_TEXT (lib/stepStatus.ts).
M.LABEL = {
	idle = "Idle",
	thinking = "Thinking",
	acting = "Working",
	waiting = "Waiting for you",
	error = "Error",
	done = "Done",
} :: { [State]: string }

function M.is_live(state: State): boolean
	return state == "thinking" or state == "acting"
end

-- web `mmss`: "01:24".
function M.elapsed(ms: number): string
	-- hz-literal: milliseconds a second, seconds a minute.
	local s = math.max(0, math.floor(ms / 1000))
	return string.format("%02d:%02d", s // 60, s % 60)
end

-- hz-literal: the avatar (web `size={compact ? 20 : 32}`), the corner dots
-- (`size-2.5`, done `size-3.5` with a `size-2.5` check), their 2 overhang
-- (`-bottom-0.5 -right-0.5`); the ring pulse (motion.css hz-ring-pulse: a
-- 0 to 6 spread fading out over 1.6 s), literals there too.
local AVATAR = { full = 32, compact = 20 }
local DOT = 10
local DONE = 14
local CHECK = 10
local OVERHANG = -2
local PULSE_SPREAD = 6
local PULSE_MS = 1600
local BEYOND = OVERHANG - 2 -- (the dot's surface ring, 2 more)

-- The corner dot, ringed 2 with the surface.
local function corner(fill: string, side: number, check: boolean): Node
	local ring = "$horizon.space.2"
	return ui.row {
		absolute = true,
		right = BEYOND,
		bottom = BEYOND,
		p = ring,
		rounded = "$radius.full",
		bg = "$horizon.color.surface",
		ui.row {
			w = side,
			h = side,
			items = "center",
			justify = "center",
			rounded = "$radius.full",
			bg = fill,
			if check then icons.svg("check", { size = CHECK, tint = "$horizon.color.on_fill" }) else nil,
		},
	}
end

local function avatar(props: Props, state: State, size: number, still: boolean): Node
	local live = M.is_live(state)
	local layers: { Node } = {}
	if live and not still then
		-- The pulse: ai_2 at 45% spreading 6 out and fading, again and again
		-- (two loops in step, eased in Rust: no script runs for it).
		-- hz-literal: the spread grows both sides, a count.
		local grow = (size + 2 * PULSE_SPREAD) / size
		local ease = ui.theme.get("horizon.ease.out") :: string
		table.insert(
			layers,
			ui.div {
				absolute = true,
				left = 0,
				top = 0,
				w = size,
				h = size,
				rounded = "$radius.full",
				bg = "$horizon.depth.pulse_ai",
				scale = ui.loop { from = 1, to = grow, duration = PULSE_MS, ease = ease, yoyo = false },
				opacity = ui.loop { from = 1, to = 0, duration = PULSE_MS, ease = ease, yoyo = false },
			}
		)
	end
	table.insert(layers, HzAvatar { name = props.name, bot = true, size = size })
	if state == "waiting" then
		table.insert(layers, corner("$horizon.color.warning", DOT, false))
	elseif state == "error" then
		table.insert(layers, corner("$horizon.color.danger", DOT, false))
	elseif state == "done" then
		table.insert(layers, corner("$horizon.color.success", DONE, true))
	end
	return ui.row {
		relative = true,
		shrink = 0,
		rounded = "$radius.full",
		shadow = if live then "$horizon.shadow.ai_glow" else nil,
		aria_hidden = true,
		table.unpack(layers),
	}
end

local function base(text: string, color: string, weight: string?): Node
	return control.text {
		text,
		literal = true,
		shrink = 0,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.base.size",
		line_height = "$horizon.text.base.line",
		weight = weight,
		color = color,
	}
end

local function elapsed(ms: number?): Node?
	if not ms then
		return nil
	end
	return control.text {
		M.elapsed(ms),
		literal = true,
		shrink = 0,
		tabular = true,
		label = `Elapsed {M.elapsed(ms)}`,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.sm.size",
		line_height = "$horizon.text.sm.line",
		color = "$horizon.color.fg_muted",
	}
end

local HzAgentStatus = ui.component(function(props: Props): Node
	local state: State = props.state or "idle"
	assert(M.LABEL[state], `HzAgentStatus: no state "{state}"`)
	local still = ui.use_context("horizon.static", false) or ui.prefers.reduced_motion:peek()
	local live = M.is_live(state)
	-- (Live: the web's `hz-ai-shimmer`, at rest; Gaps.md.)
	local label = base(M.LABEL[state], if live then "$horizon.depth.shimmer" else "$horizon.color.fg_muted")
	local name = base(props.name, "$horizon.color.fg", "$horizon.weight.medium")
	if props.compact then
		return ui.row {
			h = "$horizon.chat.header",
			gap = "$horizon.space.8",
			items = "center",
			role = "status",
			avatar(props, state, AVATAR.compact, still),
			name,
			label,
			if props.detail
				then control.text {
					props.detail,
					literal = true,
					truncate = true,
					grow = 1,
					min_w = 0,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.base.size",
					line_height = "$horizon.text.base.line",
					color = "$horizon.color.fg_muted",
				}
				else ui.div { grow = 1 },
			elapsed(props.elapsed_milliseconds),
		}
	end
	return ui.row {
		w_full = true,
		gap = "$horizon.space.12",
		items = "center",
		role = "status",
		avatar(props, state, AVATAR.full, still),
		ui.column {
			grow = 1,
			min_w = 0,
			ui.row {
				w_full = true,
				gap = "$horizon.space.8",
				items = "center",
				name,
				label,
				if props.model
					then control.text {
						props.model,
						literal = true,
						truncate = true,
						min_w = 0,
						font = "$horizon.font.mono",
						text_size = "$horizon.text.xs.size",
						line_height = "$horizon.text.xs.line",
						color = "$horizon.color.fg_muted",
					}
					else nil,
				ui.div { grow = 1 },
				elapsed(props.elapsed_milliseconds),
			},
			if props.detail
				then control.text {
					props.detail,
					literal = true,
					truncate = true,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.sm.size",
					line_height = "$horizon.text.sm.line",
					color = "$horizon.color.fg_muted",
				}
				else nil,
		},
	}
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzAgentStatus(props)
	end,
})
