-- HzPermissionPrompt: the approval tray for one risky action (web:
-- horizon-ui `PermissionPrompt`, components/ai/PermissionPrompt.tsx;
-- desktop `HzPermissionPrompt`, Components/AI/HzPermissionPrompt.swift).
--
--   HzPermissionPrompt {
--       action = { tool = "bash", summary = "Run the InvoiceService tests",
--           command = "./build test --only InvoiceServiceTest", files = { "billing/InvoiceServiceTest.kt" }, risk = "medium" },
--       on_decision = function(decision, note) … end,
--   }
--
-- A tray (card radius, 18 inside, 12 between parts) with the AI ring while
-- pending: an AI shield, the title (md medium) and the risk badge; the
-- description (base, muted); the tool in caps before the summary; the
-- command in a well (`$` subtle, mono sm, scrolling sideways); the files as
-- mono chips; and Deny (Esc), Allow once (⏎) and Always allow (⌘⏎, accent
-- unless the risk is high) with their keys.
--
-- While pending, with focus inside: Escape opens a note field ("Tell Apollo
-- what to do instead") and a second Escape (or Return in the note, or Send)
-- denies with the note; Return allows once (a focused button takes Return
-- itself); Cmd-Return (Ctrl elsewhere) always allows, and in the note sends
-- the denial. A decision collapses the prompt to a one-line receipt (icon,
-- outcome, command, note). `decided` controls the outcome (nil: pending,
-- deciding for itself; a value or a state); `on_decision(decision, note?)`
-- hears every decision once. Decisions are `"allow-once"`, `"allow-always"`,
-- `"deny"`.

local HzBadge = require("@self/badge")
local HzButton = require("@self/button")
local HzField = require("@self/field")
local HzKbd = require("@self/kbd")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Decision = "allow-once" | "allow-always" | "deny"
export type Risk = "low" | "medium" | "high"
export type Action = { tool: string, summary: string, command: string?, files: { string }?, risk: Risk? }
export type Props = {
	assistant_name: string?,
	title: string?,
	description: string?,
	action: Action,
	on_decision: ((decision: Decision, note: string?) -> ())?,
	decided: any?,
	decided_note: string?,
	default_note_open: boolean?,
}

local M = {}

-- web RISK: the badge's tone and label.
M.RISK = {
	low = { tone = "success", label = "Low risk" },
	medium = { tone = "warning", label = "Medium risk" },
	high = { tone = "danger", label = "High risk" },
} :: { [Risk]: { tone: string, label: string } }

-- web RECEIPT.
M.RECEIPT = {
	["allow-once"] = "Allowed once",
	["allow-always"] = "Always allowed",
	deny = "Denied",
} :: { [Decision]: string }

-- What a key does while pending (web `onKeyDown`, desktop
-- HzPermissionPromptLogic.action): "start_deny", "submit_deny", a decision,
-- or nil (not ours). `target` is where focus is: "note" (the denial
-- note), "button" (one of the prompt's buttons) or "other" (the prompt).
function M.key_action(key: string, mods: { cmd: boolean?, alt: boolean?, shift: boolean? }, target: string, note_open: boolean): string?
	if key == "Escape" then
		return if note_open then "submit_deny" else "start_deny"
	elseif key == "Enter" and mods.cmd then
		return if target == "note" then "submit_deny" else "allow-always"
	elseif key == "Enter" and not mods.alt and not mods.shift then
		if target == "note" then
			return "submit_deny"
		elseif target == "other" then
			return "allow-once"
		end
	end
	return nil
end

-- hz-literal: the shield (web `size-4.5`) and the receipt's icons
-- (`size-4`): literals there too.
local SHIELD = 18
local RECEIPT_ICON = 16

local function receipt(decision: Decision, command: string?, note: string?): Node
	local glyph = if decision == "allow-once"
		then icons.svg("check", { size = RECEIPT_ICON, tint = "$horizon.color.success_fg" })
		elseif decision == "allow-always" then icons.svg(
			"shieldCheck",
			{ size = RECEIPT_ICON, tint = "$horizon.color.success_fg" }
		)
		else icons.svg("ban", { size = RECEIPT_ICON, tint = "$horizon.color.fg_muted" })
	local function sm(text: string, mono: boolean, grow: boolean): Node
		return control.text {
			text,
			literal = true,
			truncate = true,
			min_w = 0,
			grow = if grow then 1 else nil,
			font = if mono then "$horizon.font.mono" else "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			color = "$horizon.color.fg_muted",
		}
	end
	return ui.row {
		w_full = true,
		min_h = "$horizon.chat.header",
		items = "center",
		gap = "$horizon.space.8",
		aria_hidden = true,
		glyph,
		control.text {
			M.RECEIPT[decision],
			literal = true,
			shrink = 0,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.base.size",
			line_height = "$horizon.text.base.line",
			weight = "$horizon.weight.medium",
			color = "$horizon.color.fg",
		},
		if command then sm(command, true, true) else nil,
		if note then sm(note, false, false) else nil,
	}
end

local function base(text: string, color: string): Node
	return control.text {
		text,
		literal = true,
		wrap = true,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.base.size",
		line_height = "$horizon.text.base.line",
		color = color,
	}
end

local HzPermissionPrompt = ui.component(function(props: Props): Node
	local name = props.assistant_name or "Apollo"
	local title = props.title or `{name} wants to run a command`
	local action = props.action
	local risk = M.RISK[action.risk or "low"]
	local own = ui.use_state(nil :: { decision: Decision, note: string? }?)
	local note_open = ui.use_state(props.default_note_open == true)
	local note = ui.use_state("")
	local focused = ui.use_state(false)
	local decided = props.decided

	local function decision(): Decision?
		local given = control.value(decided)
		if given ~= nil then
			return given
		end
		local mine = own:get()
		return if mine then mine.decision else nil
	end
	local function receipt_note(): string?
		if control.value(decided) ~= nil then
			return props.decided_note
		end
		local mine = own:get()
		return if mine then mine.note else nil
	end
	local function decide(d: Decision, n: string?)
		own:set({ decision = d, note = n })
		note_open:set(false)
		if props.on_decision then
			props.on_decision(d, n)
		end
	end
	local function submit_deny()
		local trimmed = string.match(note:peek(), "^%s*(.-)%s*$") :: string
		decide("deny", if trimmed == "" then nil else trimmed)
	end
	local function start_deny()
		note_open:set(true)
	end

	local function hint(key: string): Node
		return HzKbd { keys = { key } }
	end

	local pending = ui.column {
		w_full = true,
		gap = "$horizon.space.12",
		-- The title row (web `flex items-start gap-2`).
		ui.row {
			w_full = true,
			items = "start",
			gap = "$horizon.space.8",
			ui.row {
				mt = "$horizon.space.2",
				shrink = 0,
				aria_hidden = true,
				icons.svg("shieldPlain", { size = SHIELD, tint = "$horizon.color.ai_2" }),
			},
			control.text {
				title,
				literal = true,
				role = "heading",
				wrap = "balance",
				grow = 1,
				min_w = 0,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.md.size",
				line_height = "$horizon.text.md.line",
				weight = "$horizon.weight.medium",
				color = "$horizon.color.fg",
			},
			HzBadge { text = risk.label, tone = risk.tone :: any, size = "sm" },
		},
		-- Without a description its row stays, empty and 0 tall, so the gaps
		-- around it remain (web: an empty `div`).
		if props.description and props.description ~= ""
			then base(props.description, "$horizon.color.fg_muted")
			else ui.div { w_full = true },
		ui.column {
			w_full = true,
			gap = "$horizon.space.6",
			control.rich {
				wrap = true,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.base.size",
				line_height = "$horizon.text.base.line",
				color = "$horizon.color.fg",
				-- web `hz-caps mr-2 text-hz-xs text-hz-fg-subtle` before the summary.
				ui.span {
					string.upper(action.tool),
					literal = true,
					-- (A span's font, size and weight are values: resolved.)
					font = ui.theme.get("horizon.font.mono"),
					text_size = control.metric("horizon.text.xs.size"),
					weight = ui.theme.get("horizon.weight.caps"),
					color = "$horizon.color.fg_subtle",
				},
				ui.span { " ", literal = true },
				ui.span { action.summary, literal = true },
			},
			if action.command
				then ui.scroll_x(hzDepth("well", {
					w_full = true,
					px = "$horizon.space.12",
					py = "$horizon.space.8",
					gap = "$horizon.space.8",
					items = "baseline",
					control.text {
						"$",
						literal = true,
						aria_hidden = true,
						shrink = 0,
						font = "$horizon.font.mono",
						text_size = "$horizon.text.sm.size",
						line_height = "$horizon.text.sm.line",
						color = "$horizon.color.fg_subtle",
					},
					control.text {
						action.command,
						literal = true,
						shrink = 0,
						font = "$horizon.font.mono",
						text_size = "$horizon.text.sm.size",
						line_height = "$horizon.text.sm.line",
						color = "$horizon.color.fg",
					},
				}))
				else nil,
			if action.files and #action.files > 0
				then (function(): Node
					local chips: { Node } = {}
					for _, f in action.files :: { string } do
						table.insert(
							chips,
							ui.row {
								h = "$horizon.permission.file",
								px = "$horizon.space.8",
								items = "center",
								rounded = "$horizon.radius.chip",
								bg = "$horizon.color.hover_2",
								control.text {
									f,
									literal = true,
									truncate = true,
									font = "$horizon.font.mono",
									text_size = "$horizon.text.xs.size",
									line_height = "$horizon.text.xs.line",
									color = "$horizon.color.fg_muted",
								},
							}
						)
					end
					return ui.row { w_full = true, flex_wrap = true, gap = "$horizon.space.6", label = "Files", table.unpack(chips) }
				end)()
				else nil,
		},
		ui.show(
			note_open,
			ui.row {
				w_full = true,
				items = "center",
				gap = "$horizon.space.8",
				ui.column {
					grow = 1,
					min_w = 0,
					HzField {
						placeholder = `Tell {name} what to do instead`,
						text = note,
						size = "sm",
						on_submit = function()
							submit_deny()
						end,
					},
				},
				HzButton { title = "Send", size = "sm", variant = "secondary", action = submit_deny },
			}
		),
		ui.row {
			w_full = true,
			flex_wrap = true,
			justify = "end",
			items = "center",
			gap = "$horizon.space.8",
			HzButton { title = "Deny", variant = "secondary", trailing = hint("Esc"), action = start_deny },
			HzButton {
				title = "Allow once",
				variant = "secondary",
				trailing = hint("⏎"),
				action = function()
					decide("allow-once")
				end,
			},
			HzButton {
				title = "Always allow",
				variant = if action.risk == "high" then "secondary" else "accent",
				trailing = hint("⌘⏎"),
				action = function()
					decide("allow-always")
				end,
			},
		},
	}

	local function is_pending(): boolean
		return decision() == nil
	end

	return ui.column(hzDepth("tray", {
		w_full = true,
		-- (Never squeezed under its content in a short column, as the web's
		-- flex items aren't.)
		shrink = 0,
		role = "group",
		label = title,
		p = "$horizon.permission.pad",
		rounded = "$horizon.radius.card",
		focusable = true,
		focus = control.ring,
		-- The AI ring while pending (web `hz-ai-ring`: Gaps.md).
		border = 1,
		border_over = true,
		border_color = function(): string
			return if is_pending() then "$horizon.depth.ai_ring" else "$horizon.depth.clear"
		end,
		on_focus = function()
			focused:set(true)
		end,
		on_blur = function()
			focused:set(false)
		end,
		on_key = function(e: KeyEvent): boolean?
			if not is_pending() then
				return nil
			end
			local target = if e.editing then "note" elseif focused:peek() then "other" else "button"
			local act = M.key_action(e.key, { cmd = e.cmd, alt = e.alt, shift = e.shift }, target, note_open:peek())
			if act == "start_deny" then
				start_deny()
			elseif act == "submit_deny" then
				submit_deny()
			elseif act then
				decide(act :: Decision)
			else
				return nil
			end
			return true
		end,
		ui.show(is_pending, pending, function(): Node
			return receipt(decision() :: Decision, action.command, receipt_note())
		end),
	}))
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzPermissionPrompt(props)
	end,
})
