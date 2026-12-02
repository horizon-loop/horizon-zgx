-- HzChatMessage: one chat turn (web: horizon-ui `ChatMessage`,
-- components/ai/ChatMessage.tsx; desktop `HzChatMessage`,
-- Components/AI/HzChatMessage.swift): the user's bubble (attachments above,
-- the time below, right-aligned, at most 85% wide), the assistant's block (a
-- 24 bot avatar 12 before a column 8 apart: name / model / time, the thought
-- trace, the tool runs, the streamed Markdown answer, the error alert, and
-- Copy / Retry / rating, shown while the pointer is over the message), a
-- centred system pill, or a tool turn indented under the avatar.
--
--   HzChatMessage { message = { id = "m1", role = "user", content = "Refactor InvoiceService" } }
--   HzChatMessage { message = row, on_copy = copy }   -- a state of the message (ui.each's row)
--
-- A message is `{ id, role, content?, streaming?, thinking?, tool_calls?,
-- attachments?, created_at?, model?, error? }` (native `HzChatMessageData`):
-- `role` is `user assistant system tool`; `thinking` is HzThoughtTrace's
-- props, `tool_calls` HzToolRun's calls, `attachments` HzAttachmentChip's.
-- Given as a state, each part follows it in place: as an answer streams in,
-- only its Markdown's last block is built again.

local HzAttachmentChip = require("@self/attachment_chip")
local HzAvatar = require("@self/avatar").HzAvatar
local HzButton = require("@self/button")
local HzIconButton = require("@self/icon_button")
local HzInlineAlert = require("@self/inline_alert")
local control = require("@self/control")
local streamed_answer = require("@self/streamed_answer")
local thought_trace = require("@self/thought_trace")
local tool_run = require("@self/tool_run")

export type Role = "user" | "assistant" | "system" | "tool"
export type Feedback = "up" | "down"
export type Message = {
	id: string,
	role: Role,
	content: string?,
	streaming: boolean?,
	thinking: thought_trace.Props?,
	tool_calls: { tool_run.Call }?,
	attachments: { any }?,
	created_at: string?,
	model: string?,
	error: string?,
}
export type Props = {
	-- The message: a table, or a state of one.
	message: any,
	assistant_name: string?,
	on_copy: ((text: string) -> ())?,
	on_retry: (() -> ())?,
	on_feedback: ((value: Feedback) -> ())?,
}

local M = {}

-- The answer shows while there is content or text is still arriving.
function M.shows_answer(m: Message): boolean
	return (m.content or "") ~= "" or m.streaming == true
end

-- Copy / Retry / rating show once a finished answer has content, no error.
function M.shows_actions(m: Message): boolean
	return m.streaming ~= true and (m.content or "") ~= "" and m.error == nil
end

local function small(text: string, color: string, font: string?): Node
	return control.text {
		text,
		literal = true,
		shrink = 0,
		font = font or "$horizon.font.sans",
		text_size = "$horizon.text.xs.size",
		line_height = "$horizon.text.xs.line",
		color = color,
	}
end

-- web: `rounded-full bg-hz-hover-2 px-3 py-1 text-hz-sm text-hz-fg-muted`, centred.
local function system(m: Message): Node
	return ui.row {
		w_full = true,
		justify = "center",
		ui.row {
			px = "$horizon.space.12",
			py = "$horizon.space.4",
			rounded = "$radius.full",
			bg = "$horizon.color.hover_2",
			control.text {
				m.content or "",
				literal = true,
				wrap = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_muted",
			},
		},
	}
end

-- hz-literal: the bubble's and the attachments' share of the width (web
-- `max-w-[85%]`), a literal there too.
local SHARE = "85%"

-- web: attachments, the bubble (`rounded-hz-card rounded-br-hz-chip
-- bg-hz-hover-2 px-3.5 py-2.5 text-hz-md`), the time; right-aligned, 6 apart.
local function user(m: Message): Node
	local parts: { Node } = {}
	local files = m.attachments or {}
	if #files > 0 then
		local chips: { Node } = {}
		for _, a in files do
			table.insert(chips, HzAttachmentChip { attachment = a })
		end
		table.insert(
			parts,
			ui.row {
				max_w = SHARE,
				flex_wrap = true,
				justify = "end",
				gap = "$horizon.space.6",
				label = "Attachments",
				table.unpack(chips),
			}
		)
	end
	if (m.content or "") ~= "" then
		local card = "$horizon.radius.card"
		table.insert(
			parts,
			ui.column {
				max_w = SHARE,
				px = "$horizon.chat.bubble_x",
				py = "$horizon.space.10",
				corners = { tl = card, tr = card, br = "$horizon.radius.chip", bl = card },
				bg = "$horizon.color.hover_2",
				label = `You: {m.content}`,
				control.text {
					m.content,
					literal = true,
					wrap = true,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.md.size",
					line_height = "$horizon.text.md.line",
					color = "$horizon.color.fg",
				},
			}
		)
	end
	if m.created_at then
		table.insert(parts, small(m.created_at, "$horizon.color.fg_subtle"))
	end
	return ui.column { w_full = true, items = "end", gap = "$horizon.space.6", table.unpack(parts) }
end

-- hz-literal: the tool turn's content box (web `max-h-40`), 160.
local TOOL_MAX = 160

-- web: under the assistant's text column (`pl-9`): the tool runs, then the
-- output in mono on the inset fill, at most 160 tall.
local function tool(m: Message): Node
	local parts: { Node } = {}
	if m.tool_calls and #m.tool_calls > 0 then
		table.insert(parts, tool_run.HzToolRunGroup { calls = m.tool_calls })
	end
	if (m.content or "") ~= "" then
		table.insert(
			parts,
			ui.scroll {
				w_full = true,
				max_h = TOOL_MAX,
				bg = "$horizon.color.inset",
				rounded = "$horizon.radius.key",
				ui.column {
					px = "$horizon.space.12",
					py = "$horizon.space.8",
					control.text {
						m.content,
						literal = true,
						wrap = true,
						font = "$horizon.font.mono",
						text_size = "$horizon.text.sm.size",
						line_height = "$horizon.text.sm.line",
						color = "$horizon.color.fg_muted",
					},
				},
			}
		)
	end
	return ui.column { w_full = true, pl = "$horizon.chat.indent", gap = "$horizon.space.6", table.unpack(parts) }
end

-- hz-literal: the assistant's avatar (web `size={24}`), a literal there too.
local AVATAR = 24

local function assistant(props: Props, msg: () -> Message): Node
	local name = props.assistant_name or "Apollo"
	local hovered = ui.use_state(false)
	local feedback = ui.use_state(nil :: Feedback?)
	-- The trace's open state is the message's, so it holds as the trace
	-- changes while the answer streams.
	local collapsed = ui.use_state((msg().thinking or {}).default_collapsed == true)
	local function choose(v: Feedback)
		feedback:set(v)
		if props.on_feedback then
			props.on_feedback(v)
		end
	end

	local header = ui.presence(function()
		local m = msg()
		return { model = m.model, created_at = m.created_at }
	end, function(h: { model: string?, created_at: string? }): Node
		return ui.row {
			h = "$horizon.chat.header",
			gap = "$horizon.space.8",
			items = "center",
			control.text {
				name,
				literal = true,
				truncate = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.base.size",
				line_height = "$horizon.text.base.line",
				weight = "$horizon.weight.medium",
				color = "$horizon.color.fg",
			},
			if h.model then small(h.model, "$horizon.color.fg_muted", "$horizon.font.mono") else nil,
			if h.created_at then small(h.created_at, "$horizon.color.fg_subtle") else nil,
		}
	end)

	-- A part after the header: 8 below what precedes it (web `gap-2`).
	local function below(node: Node): Node
		return ui.column { w_full = true, pt = "$horizon.space.8", node }
	end

	local thinking = ui.presence(function()
		return msg().thinking or false
	end, function(t: any): Node
		if not t then
			return ui.div {}
		end
		local p = table.clone(t)
		p.collapsed = collapsed
		return below(thought_trace(p))
	end)

	local tools = ui.presence(function()
		return msg().tool_calls or false
	end, function(calls: any): Node
		if not calls or #calls == 0 then
			return ui.div {}
		end
		return below(tool_run.HzToolRunGroup { calls = calls })
	end)

	local answer = ui.show(
		function(): boolean
			return M.shows_answer(msg())
		end,
		below(streamed_answer {
			content = function(): string
				return msg().content or ""
			end,
			streaming = function(): boolean
				return msg().streaming == true
			end,
		})
	)

	local failure = ui.presence(function()
		return msg().error or false
	end, function(e: any): Node
		if not e then
			return ui.div {}
		end
		return below(HzInlineAlert {
			tone = "danger",
			title = `{name} could not finish`,
			icon = "error",
			ui.row {
				flex_wrap = true,
				items = "center",
				gap = "$horizon.space.8",
				control.text {
					e,
					literal = true,
					wrap = true,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.base.size",
					line_height = "$horizon.text.base.line",
				},
				if props.on_retry
					then HzButton { title = "Retry", size = "sm", icon = "refresh", action = props.on_retry }
					else nil,
			},
		})
	end)

	-- web: `-ml-1 gap-0.5`, clear until the pointer is over the message; it
	-- keeps its room either way.
	local actions = ui.show(
		function(): boolean
			return M.shows_actions(msg())
		end,
		below(ui.row {
			gap = "$horizon.space.2",
			x = -control.points("$horizon.space.4"),
			label = "Message actions",
			opacity = function(): number
				return if hovered:get() then 1 else 0
			end,
			HzIconButton {
				icon = "copy",
				label = "Copy",
				size = "sm",
				action = function()
					local text = msg().content or ""
					ui.clipboard.write(text)
					if props.on_copy then
						props.on_copy(text)
					end
				end,
			},
			if props.on_retry
				then HzIconButton { icon = "refresh", label = "Retry", size = "sm", action = props.on_retry }
				else nil,
			HzIconButton {
				icon = "thumbsUp",
				label = "Good response",
				size = "sm",
				is_on = function(): boolean
					return feedback:get() == "up"
				end,
				action = function()
					choose("up")
				end,
			},
			HzIconButton {
				icon = "thumbsDown",
				label = "Bad response",
				size = "sm",
				is_on = function(): boolean
					return feedback:get() == "down"
				end,
				action = function()
					choose("down")
				end,
			},
		})
	)

	return ui.row {
		w_full = true,
		items = "start",
		gap = "$horizon.space.12",
		label = name,
		on_hover = function(inside: boolean)
			hovered:set(inside)
		end,
		ui.row { mt = "$horizon.space.2", shrink = 0, aria_hidden = true, HzAvatar { name = name, bot = true, size = AVATAR } },
		-- (No gap on the column: a part that is absent, an empty
		-- placeholder or a hidden show, would still take one; each present
		-- part brings its 8 above it, `below`.)
		ui.column {
			grow = 1,
			min_w = 0,
			color = "$horizon.color.fg",
			header,
			thinking,
			tools,
			answer,
			failure,
			actions,
		},
	}
end

local HzChatMessage = ui.component(function(props: Props): Node
	local source = props.message
	local function msg(): Message
		return control.value(source)
	end
	local role: Role = (if control.is_state(source) then source:peek() else msg()).role
	if role == "assistant" then
		return assistant(props, msg)
	end
	local build = if role == "user" then user elseif role == "tool" then tool else system
	if not control.is_state(source) and type(source) ~= "function" then
		return build(source)
	end
	return ui.presence(msg, function(m: Message): Node
		return build(m)
	end)
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzChatMessage(props)
	end,
})
