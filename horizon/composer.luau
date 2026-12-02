-- HzComposer: HorizonUI's prompt field (web: horizon-ui `PromptComposer`,
-- components/ai/PromptComposer.tsx; desktop `HzPromptComposer`, native
-- `HzComposer`). A tray holding attach, the message text and Send.
--
--   HzComposer { placeholder = "Ask Apollo…", text = draft, on_send = send }
--
-- `variant = "pill"` (default): one row in a pill tray, 8 in from the sides
-- and 6 from top and bottom; attach, the text, Send. `"rounded"`: a tray
-- (radius tray, 12 in) with the text in a well over a toolbar (attach, the
-- keys' hint, Send). Return sends (Send is off while there is nothing to
-- send), Shift-Return starts a new line; the text grows to
-- `horizon.composer.rows` lines, then scrolls. Sending calls `on_send` and
-- empties `text`. `busy`: the tray takes the AI ring and glow, Send becomes
-- Stop (`on_stop`) and Return sends nothing.

local HzIconButton = require("@self/icon_button")
local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Props = {
	placeholder: string,
	text: any?,
	on_attach: (() -> ())?,
	on_send: (() -> ())?,
	busy: (boolean | (() -> boolean))?,
	variant: ("pill" | "rounded")?,
	-- Desktop extras: Stop while busy; the assistant named in the busy line.
	on_stop: (() -> ())?,
	assistant_name: string?,
}

local function value(v: any): any
	return if type(v) == "function" then v() else v
end

return ui.component(function(props: Props): Node
	local own = ui.use_state("")
	local text = props.text or own
	local pill = (props.variant or "pill") == "pill"
	local field = ui.ref()
	local line = control.points("$horizon.text.md.line")
	local rows = control.points("$horizon.composer.rows")
	-- The text's height: its wrapped lines, one to `rows` of them.
	local height = ui.use_state(line)
	ui.effect(function()
		text:get()
		local el: any = field:get()
		local w = if el then el.width else nil
		local m = if el and w and w > 0 then el:text_metrics(w) else nil
		local tall = if m then m.wrapped_height else line
		height:set(math.clamp(tall, line, rows * line))
	end)

	local function busy(): boolean
		return value(props.busy) == true
	end
	local function can_send(): boolean
		return not busy() and string.find(text:get(), "%S") ~= nil
	end
	local function send()
		if not can_send() then
			return
		end
		if props.on_send then
			props.on_send()
		end
		text:set("")
	end

	local area = ui.textarea {
		ref = field,
		value = text,
		label = "Message",
		placeholder = props.placeholder,
		placeholder_color = "$horizon.color.fg_subtle",
		caret_color = "$horizon.color.accent",
		wrap = true,
		grow = 1,
		min_w = 0,
		h = height,
		px = "$horizon.space.0",
		py = "$horizon.space.0",
		rounded = "$horizon.radius.field",
		bg = "$horizon.depth.clear",
		border = 0,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.md.size",
		line_height = "$horizon.text.md.line",
		color = "$horizon.color.fg",
		on_key = function(e: KeyEvent): boolean?
			if e.key == "Enter" and not e.shift then
				send()
				return true
			end
			return false
		end,
	}
	local attach = HzIconButton {
		icon = "clip",
		label = "Attach file",
		size = "sm",
		action = props.on_attach,
	}
	local send_key = ui.show(busy, HzIconButton {
		icon = "stop",
		label = "Stop",
		variant = "ai",
		size = "sm",
		action = props.on_stop,
	}, HzIconButton {
		icon = "send",
		label = "Send",
		variant = "ai",
		size = "sm",
		disabled = function()
			return not can_send()
		end,
		action = send,
	})

	-- The tray (web `hz-tray border border-transparent`); busy, the AI ring
	-- (`hz-ai-ring`, a gradient line at 80%: ai_2 here, Gaps.md) and glow.
	local tray = hzDepth("tray", {
		w_full = true,
		border = 1,
		border_color = function()
			return if busy() then "$horizon.depth.ai_ring" else "$horizon.depth.clear"
		end,
		shadow = function()
			return if busy() then "$horizon.shadow.ai_glow" else "$horizon.shadow.tray"
		end,
	})
	if pill then
		tray.rounded = "$radius.full"
		tray.px = "$horizon.space.8"
		tray.py = "$horizon.space.6"
		tray.gap = "$horizon.space.4"
		tray.items = "end"
		table.insert(tray, attach)
		table.insert(tray, ui.row { grow = 1, min_w = 0, self = "center", px = "$horizon.space.4", area })
		table.insert(tray, send_key)
		return ui.row(tray)
	end
	tray.p = "$horizon.space.12"
	tray.gap = "$horizon.space.10"
	table.insert(tray, ui.row(hzDepth("well", {
		rounded = "$horizon.radius.card",
		px = "$horizon.space.12",
		py = "$horizon.space.10",
		area,
	})))
	table.insert(
		tray,
		ui.row {
			gap = "$horizon.space.4",
			items = "center",
			attach,
			ui.row {
				grow = 1,
				min_w = 0,
				justify = "end",
				ui.show(
					busy,
					control.text {
						`{props.assistant_name or "Apollo"} is working…`,
						literal = true,
						truncate = true,
						font = "$horizon.font.sans",
						text_size = "$horizon.text.sm.size",
						line_height = "$horizon.text.sm.line",
						color = "$horizon.color.fg_muted",
					},
					control.text {
						"↵ send · ⇧↵ new line",
						literal = true,
						truncate = true,
						font = "$horizon.font.sans",
						text_size = "$horizon.text.xs.size",
						line_height = "$horizon.text.xs.line",
						color = "$horizon.color.fg_subtle",
					}
				),
			},
			send_key,
		}
	)
	return ui.column(tray)
end)
