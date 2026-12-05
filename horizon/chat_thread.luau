-- HzChatThread: a scrolling conversation (web: horizon-ui `ChatThread`,
-- components/ai/ChatThread.tsx; desktop `HzChatThread`,
-- Components/AI/HzChatThread.swift). The turns in a centred column (at most
-- `horizon.chat.column` wide, 16 sideways, 24 above and below, 24 apart) on
-- the surface, then `footer` (a pending permission prompt, a review button)
-- inside the scroll view after the log. With `auto_scroll` it follows new
-- content while the reader is at the bottom; scrolled up, a "Jump to
-- latest" button brings them back.
--
--   local messages = ui.state("messages", {})
--   HzChatThread { messages = messages, typing = busy, on_retry = retry }
--   messages:push { id = "m3", role = "assistant", content = "", streaming = true }
--
-- `messages` is a list of HzChatMessage's messages, or a state of one,
-- written in place (`push`, `remove`, `set_key`): the turns are a keyed
-- `ui.each` (`key = id`), each following its message as a state, so a
-- streaming answer grows by its last Markdown block and no other turn is
-- built again. `typing` (a value or a state) shows an assistant placeholder
-- after the last message. With no messages, `empty_state` shows (default: a
-- sparkles tile, "Ask Apollo", a line of help and `suggestions` as small
-- buttons, each reported through `on_suggestion`).

local HzButton = require("@self/button")
local chat_message = require("@self/chat_message")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Props = {
	messages: any,
	suggestions: { string }?,
	typing: any?,
	auto_scroll: boolean?,
	assistant_name: string?,
	on_suggestion: ((prompt: string) -> ())?,
	on_copy: ((text: string) -> ())?,
	on_retry: ((id: string) -> ())?,
	on_feedback: ((id: string, value: chat_message.Feedback) -> ())?,
	empty_state: Node?,
	footer: Node?,
}

local M = {}

-- web NEAR_BOTTOM: within this of the end counts as at the bottom.
-- hz-literal: points of slack, a literal there too.
M.NEAR_BOTTOM = 24

-- Whether a view `viewport` tall, scrolled `offset` into `content`, is at
-- the bottom.
function M.is_near_bottom(content: number, offset: number, viewport: number): boolean
	return content - offset - viewport <= M.NEAR_BOTTOM
end

-- The assistant placeholder shown while `typing` (web `TYPING`): a live
-- one-step trace.
M.TYPING = {
	id = "typing",
	role = "assistant",
	streaming = true,
	thinking = { steps = { { id = "think", label = "Thinking…", status = "active" } } },
}

-- hz-literal: the empty state's tile and glyph (web `size-10`, `size-5`),
-- literals there too.
local TILE = 40
local GLYPH = 20

-- The default empty state (web `DefaultEmpty`).
function M.empty(name: string, suggestions: { string }, on_suggestion: ((string) -> ())?): Node
	local buttons: { Node } = {}
	for _, s in suggestions do
		table.insert(
			buttons,
			HzButton {
				title = s,
				size = "sm",
				action = function()
					if on_suggestion then
						on_suggestion(s)
					end
				end,
			}
		)
	end
	return ui.column {
		w_full = true,
		items = "center",
		gap = "$horizon.space.12",
		px = "$horizon.space.24",
		py = "$horizon.space.48",
		ui.row {
			w = TILE,
			h = TILE,
			items = "center",
			justify = "center",
			rounded = "$horizon.radius.card",
			bg = "$horizon.color.hover_2",
			aria_hidden = true,
			icons.svg("sparkles", { size = GLYPH, tint = "$horizon.color.fg_muted" }),
		},
		control.text {
			`Ask {name}`,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.md.size",
			line_height = "$horizon.text.md.line",
			weight = "$horizon.weight.semibold",
			color = "$horizon.color.fg",
		},
		control.text {
			"Describe a change, ask a question, or hand over a task.",
			wrap = true,
			align = "center",
			max_w = "$horizon.chat.help",
			font = "$horizon.font.sans",
			text_size = "$horizon.text.base.size",
			line_height = "$horizon.text.base.line",
			color = "$horizon.color.fg_muted",
		},
		if #buttons > 0
			then ui.row {
				mt = "$horizon.space.8",
				max_w = "$horizon.chat.suggestions",
				flex_wrap = true,
				justify = "center",
				gap = "$horizon.space.8",
				table.unpack(buttons),
			}
			else nil,
	}
end

local function key(m: any): string
	return m.id
end

local HzChatThread = ui.component(function(props: Props): Node
	local name = props.assistant_name or "Apollo"
	local follow = props.auto_scroll ~= false
	local messages = props.messages
	local typing = props.typing
	local offset = ui.use_state(0)
	local content_h = ui.use_state(0)
	local view_h = ui.use_state(0)
	local away = ui.use_state(false)
	-- web: `away` follows the reader's scrolling, not arriving content.
	ui.effect(function()
		local at = offset:get()
		away:set(not M.is_near_bottom(content_h:peek(), at, view_h:peek()))
	end)

	local function list(): { any }
		return control.value(messages) or {}
	end
	local function empty(): boolean
		return #list() == 0 and control.value(typing) ~= true
	end

	local function turn(m: any): Node
		local id = (if control.is_state(m) then m:peek() else m).id
		return chat_message {
			message = m,
			assistant_name = name,
			on_copy = props.on_copy,
			on_retry = if props.on_retry
				then function()
					props.on_retry(id)
				end
				else nil,
			on_feedback = if props.on_feedback
				then function(v: chat_message.Feedback)
					props.on_feedback(id, v)
				end
				else nil,
		}
	end

	-- (No gap on the log itself: a hidden `show` or an empty `each` would
	-- still take one. The turns are 24 apart, the typing turn 24 below.)
	local log = ui.column {
		w_full = true,
		label = "Messages",
		ui.show(empty, props.empty_state or M.empty(name, props.suggestions or {}, props.on_suggestion)),
		ui.each(messages, function(_item: any, _i: number, row: any): Node
			return turn(row)
		end, { key = key, w_full = true, gap = "$horizon.space.24" }),
		ui.show(function(): boolean
			return control.value(typing) == true
		end, ui.column {
			w_full = true,
			pt = "$horizon.space.24",
			chat_message { message = M.TYPING, assistant_name = name },
		}),
	}

	return ui.overlay {
		w_full = true,
		grow = 1,
		min_h = 0,
		-- Flush in its pane: nothing of its own under window glass.
		bg = hzDepth.pane_clear("$horizon.color.surface"),
		ui.scroll {
			w_full = true,
			h_full = true,
			follow = follow,
			offset = offset,
			label = "Conversation",
			on_resize = function(size: { w: number, h: number })
				view_h:set(size.h)
			end,
			ui.row {
				w_full = true,
				justify = "center",
				ui.column {
					w_full = true,
					max_w = "$horizon.chat.column",
					px = "$horizon.space.16",
					py = "$horizon.space.24",
					gap = "$horizon.space.24",
					on_resize = function(size: { w: number, h: number })
						content_h:set(size.h)
					end,
					log,
					props.footer,
				},
			},
		},
		ui.show(
			away,
			ui.column {
				w_full = true,
				h_full = true,
				justify = "end",
				items = "center",
				pb = "$horizon.space.12",
				pointer_events = "none",
				ui.row {
					pointer_events = "auto",
					HzButton {
						title = "Jump to latest",
						size = "sm",
						icon = "arrowDown",
						action = function()
							away:set(false)
							offset:set(content_h:peek())
						end,
					},
				},
			}
		),
	}
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzChatThread(props)
	end,
})
