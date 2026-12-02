-- HzStreamedAnswer: an assistant answer as it arrives (web: horizon-ui
-- `StreamedAnswer`, components/ai/StreamedAnswer.tsx, with a host-driven
-- stream; desktop `HzStreamedAnswer`, Components/AI/HzStreamedAnswer.swift).
-- The content as Markdown (or plain text) with the AI caret after it while
-- `streaming` (blinking until the first token), the tail of the text fading;
-- once done, numbered source chips and follow-up buttons, 12 apart.
--
--   local reply = ui.state("reply", "")
--   HzStreamedAnswer { content = reply, streaming = live }   -- reply:set(reply:get() .. chunk)
--
-- `content` and `streaming` take a value, a state or a function. Each chunk
-- costs what it adds: the Markdown's blocks are a keyed `ui.each`, so only
-- the block the chunk lands in (the last) is built again, and every block
-- before it keeps its nodes. The web's `simulate` (the answer revealing
-- itself) is a demo device and isn't offered.

local HzButton = require("@self/button")
local control = require("@self/control")
local markdown = require("@self/markdown")
local thought_trace = require("@self/thought_trace")

export type Source = { id: string, title: string, url: string? }
export type Props = {
	content: any,
	streaming: any?,
	-- Render the text as Markdown (default true).
	markdown: boolean?,
	sources: { Source }?,
	follow_ups: { string }?,
	on_follow_up: ((question: string) -> ())?,
	on_copy_code: ((code: string) -> ())?,
}

local M = {}

-- The caret: nil when done, true (blinking) while waiting for the first
-- token, false (solid) while text arrives.
function M.caret(content: string, streaming: boolean): boolean?
	if not streaming then
		return nil
	end
	return content == ""
end

-- A source's number (web: a 16 circle on the inset fill, xs medium muted,
-- tabular).
local function number(id: string): Node
	return ui.row {
		w = "$horizon.chat.index",
		h = "$horizon.chat.index",
		shrink = 0,
		items = "center",
		justify = "center",
		rounded = "$radius.full",
		bg = "$horizon.color.inset",
		aria_hidden = true,
		control.text {
			id,
			literal = true,
			tabular = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			weight = "$horizon.weight.medium",
			color = "$horizon.color.fg_muted",
		},
	}
end

local HzStreamedAnswer = ui.component(function(props: Props): Node
	local content, streaming = props.content, props.streaming
	local function text(): string
		return control.value(content) or ""
	end
	local function live(): boolean
		return control.value(streaming) == true
	end
	local function caret(): boolean?
		return M.caret(text(), live())
	end

	local body: Node
	if props.markdown ~= false then
		body = markdown {
			source = text,
			streaming = live,
			caret = caret,
			on_copy_code = props.on_copy_code,
		}
	else
		-- web: `whitespace-pre-wrap text-hz-md`, the tail fading while live.
		body = ui.presence(function()
			return { text = text(), live = live() }
		end, function(now: { text: string, live: boolean }): Node
			return markdown.prose(now.text, markdown.BODY, {
				tail = now.live,
				caret = M.caret(now.text, now.live),
			})
		end)
	end

	local after: { Node } = {}
	local sources = props.sources or {}
	if #sources > 0 then
		local chips: { Node } = {}
		for _, s in sources do
			table.insert(chips, thought_trace.source_chip(s.title, s.url, number(s.id), "$horizon.space.8"))
		end
		table.insert(
			after,
			ui.row { flex_wrap = true, gap = "$horizon.space.6", label = "Sources", table.unpack(chips) }
		)
	end
	local follow_ups = props.follow_ups or {}
	if #follow_ups > 0 then
		local buttons: { Node } = {}
		for _, q in follow_ups do
			table.insert(
				buttons,
				HzButton {
					title = q,
					size = "sm",
					action = function()
						if props.on_follow_up then
							props.on_follow_up(q)
						end
					end,
				}
			)
		end
		table.insert(after, ui.row { flex_wrap = true, gap = "$horizon.space.6", table.unpack(buttons) })
	end

	local done: Node? = if #after > 0
		then ui.show(function(): boolean
			return not live()
		end, ui.column { w_full = true, gap = "$horizon.space.12", table.unpack(after) })
		else nil
	return ui.column {
		w_full = true,
		min_w = 0,
		gap = "$horizon.space.12",
		body,
		done,
	}
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzStreamedAnswer(props)
	end,
})
