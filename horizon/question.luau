-- HzQuestion: a question for the user, one answer (radio rows) or several
-- (checkbox rows); each option opens to its gains and costs, the
-- recommendation starred; Other takes free text, Tell me more asks the agent
-- first; Send answers it, the thread under it carries the conversation and
-- an answered question collapses to its answer (desktop: horizon-native
-- HzQuestion, Components/AI/HzQuestion.swift, rules HzQuestionLogic; web:
-- horizon-ui `Question`, components/ai/Question.tsx).
--
--   HzQuestion {
--       title = "Which retry policy should the payment client use?",
--       options = { { id = "backoff", label = "Exponential backoff", recommended = true, pros = { … } }, … },
--       value = picked,            -- a list state of ids ("other", "more" reserved), or a plain list
--       on_submit = function(value, other_text) … end,
--   }
--
-- `value`, `other_text`, `status` and `open` are bindings (states the card
-- reads and writes) or plain values; without a `status` Send answers in
-- place. Under 512 wide (its own width, a container query) it takes the
-- narrow layout: taller rows, the star alone, a 36 Send. Cmd-Return sends
-- from anywhere in it; Up and Down move between the answers of a
-- single-answer question.
--
-- `row` (the option row, web `OptionRow`) and `list` are HzDecisionCard's
-- too.

local HzButton = require("@self/button")
local agent = require("@self/agent_thread")
local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Effort = "low" | "medium" | "high"
export type Option = {
	id: string,
	label: string,
	-- One line: beside the label while the row is closed, above the
	-- trade-offs once it is open.
	description: string?,
	-- Listed under Gains, and Costs, when the row is open.
	pros: { string }?,
	cons: { string }?,
	-- Starred as the agent's recommendation.
	recommended: boolean?,
	effort: Effort?,
	-- A footnote after the effort ("12 lines in `retry.ts`").
	detail: string?,
}
export type Status = "open" | "sending" | "answered"

export type Props = {
	title: string,
	description: string?,
	options: { Option },
	multiple: boolean?,
	allow_other: boolean?,
	allow_more: boolean?,
	value: any?,
	other_text: any?,
	-- Tell me more's text, what the user wants explained (a binding); its
	-- field opens under the row while Tell me more is the pick.
	more_text: any?,
	-- The Tell me more field's placeholder (a string or binding).
	more_placeholder: any?,
	-- Send's label, "Send answer" by default (a string or binding); it reads
	-- "Ask" while Tell me more is the pick.
	submit_label: any?,
	status: any?,
	-- The conversation, oldest first: a list (or list state) of replies.
	thread: any?,
	disabled: any?,
	-- Whether the body shows (a binding); an answered question starts closed.
	open: any?,
	on_submit: ((value: { string }, other_text: string?) -> ())?,
	-- Shows the reply field under the thread; called with each reply.
	on_reply: ((text: string) -> ())?,
	id: string?,
}

local OTHER = "other"
local MORE = "more"
local EFFORT = { low = "Low effort", medium = "Medium effort", high = "High effort" }

local M = {}

-- Whether the row opens (native `hasDetails`).
function M.has_details(o: Option): boolean
	return (o.description ~= nil and o.description ~= "")
		or (o.pros ~= nil and #o.pros > 0)
		or (o.cons ~= nil and #o.cons > 0)
		or o.effort ~= nil
		or (o.detail ~= nil and o.detail ~= "")
end

local function contains(list: { string }, id: string): boolean
	return table.find(list, id) ~= nil
end

local function trim(s: string): string
	return (string.gsub(string.gsub(s, "^%s+", ""), "%s+$", ""))
end

-- The rules (native `HzQuestionLogic`), pure functions of plain values.
M.logic = {}

-- The value after picking `id`: single answers replace the value; Tell me
-- more replaces it (and toggles off again with several answers); several
-- answers toggle `id` and drop Tell me more.
function M.logic.picking(id: string, value: { string }, multiple: boolean): { string }
	local picked = contains(value, id)
	if not multiple or id == MORE then
		return if multiple and picked then {} else { id }
	end
	local out = {}
	for _, v in value do
		if v ~= id and v ~= MORE then
			table.insert(out, v)
		end
	end
	if not picked then
		table.insert(out, id)
	end
	return out
end

-- The value after typing into Other: typing picks it (nil: unchanged).
function M.logic.typing_other(text: string, value: { string }, multiple: boolean): { string }?
	if text == "" or contains(value, OTHER) then
		return nil
	end
	if not multiple then
		return { OTHER }
	end
	local out = {}
	for _, v in value do
		if v ~= MORE then
			table.insert(out, v)
		end
	end
	table.insert(out, OTHER)
	return out
end

function M.logic.is_ready(value: { string }, other: string): boolean
	return #value > 0 and (not contains(value, OTHER) or trim(other) ~= "")
end

function M.logic.status_line(status: Status, value: { string }, multiple: boolean): string
	local count = 0
	for _, v in value do
		if v ~= MORE then
			count += 1
		end
	end
	if status == "sending" then
		return "Sending…"
	elseif contains(value, MORE) then
		return "Tell me more · not sent yet"
	elseif count == 0 then
		return "Nothing picked yet"
	end
	return if multiple then `{count} picked` else `{count} picked · not sent yet`
end

function M.logic.answer(options: { Option }, value: { string }, other: string): string
	local parts = {}
	for _, o in options do
		if contains(value, o.id) then
			table.insert(parts, o.label)
		end
	end
	if contains(value, OTHER) and trim(other) ~= "" then
		table.insert(parts, trim(other))
	end
	if contains(value, MORE) then
		table.insert(parts, "Tell me more")
	end
	return table.concat(parts, ", ")
end

function M.logic.answered_line(replies: number): string
	if replies == 0 then
		return "Answered"
	end
	return `Answered · {replies} {if replies == 1 then "reply" else "replies"}`
end

-- The row open at first (single answers): the first picked option with
-- details, else (nothing picked) the first recommended one with details.
function M.logic.initially_open(options: { Option }, value: { string }, multiple: boolean): string?
	if multiple then
		return nil
	end
	for _, o in options do
		if (contains(value, o.id) or (#value == 0 and o.recommended)) and M.has_details(o) then
			return o.id
		end
	end
	return nil
end

-- The open row's footnote: "Low effort · 12 lines in `retry.ts`".
function M.footnote(o: Option): string?
	local parts = {}
	if o.effort then
		table.insert(parts, EFFORT[o.effort])
	end
	if o.detail and o.detail ~= "" then
		table.insert(parts, o.detail)
	end
	return if #parts > 0 then table.concat(parts, " · ") else nil
end

-- hz-literal: the pick mark's box, its dot and check (web `size-4`,
-- `size-1.5`, `size-3`; literals there too).
local MARK = 16
local DOT = 6
local CHECK = 12

-- The pick mark (web `Mark`): a 16 radio dot or checkbox in a well, the ink
-- fill when on (a 6 on-ink dot, or a 12 check on the chip corner).
function M.mark(on: () -> boolean, multiple: boolean): Node
	local corner = if multiple then "$horizon.radius.chip" else "$radius.full"
	local fill: { [any]: any } = {
		absolute = true,
		top = 0,
		left = 0,
		right = 0,
		bottom = 0,
		items = "center",
		justify = "center",
		rounded = corner,
		shadow = "$horizon.shadow.fill",
		inset_shadow = "$horizon.inset.fill",
		if multiple
			then icons.svg("check", { size = CHECK, tint = "$horizon.color.on_ink" })
			else ui.div { w = DOT, h = DOT, rounded = "$radius.full", bg = "$horizon.color.on_ink" },
	}
	for k, v in hzDepth.fill("horizon.gradient.ink") do
		fill[k] = v
	end
	local well = hzDepth("well", {
		w = MARK,
		h = MARK,
		shrink = 0,
		relative = true,
		aria_hidden = true,
		pointer_events = "none",
		ui.show(on, ui.row(fill)),
	})
	well.rounded = corner
	return ui.row(well)
end

-- A label in base medium, one line.
local function label(text: string): Node
	return control.text {
		text,
		literal = true,
		shrink = 0,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.base.size",
		line_height = "$horizon.text.base.line",
		weight = "$horizon.weight.medium",
		color = "$horizon.color.fg",
	}
end

local function small(text: any, color: string, extra: { [any]: any }?): Node
	local p: { [any]: any } = {
		text,
		literal = true,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.sm.size",
		line_height = "$horizon.text.sm.line",
		color = color,
	}
	for k, v in extra or {} do
		p[k] = v
	end
	return control.text(p)
end

-- "★ Recommended" in the AI text gradient; narrow, the star alone.
local function recommended(): Node
	local function star(text: string, shown: { [any]: any }): Node
		-- (The query is on a box around the text: the text paints through
		-- a layer of its own.)
		shown.shrink = 0
		table.insert(
			shown,
			control.text(agent.ai_text {
				text,
				literal = true,
				shrink = 0,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				weight = "$horizon.weight.medium",
			})
		)
		return ui.row(shown)
	end
	return ui.row {
		shrink = 0,
		label = "Recommended",
		star("★ Recommended", agent.only_wide {}),
		star("★", agent.only_narrow {}),
	}
end

-- The gains or costs of an open row: the caption in the box's base line,
-- then the items 4 apart, each a 14 check (success) or minus (subtle).
local function notes(caption: string, items: { string }, pros: boolean): Node
	local col: { [any]: any } = {
		grow = 1,
		w = 0,
		min_w = 0,
		-- Narrow, the columns stack, each the box's width.
		queries = agent.narrow { grow = 0, w = "100%" },
		-- (Caption and list are the web's inline span in an 18 line, then
		-- `mt-1`.)
		gap = "$horizon.space.4",
		ui.row {
			h = "$horizon.text.base.line",
			items = "center",
			agent.caps(caption),
		},
	}
	for _, t in items do
		table.insert(
			col,
			ui.row {
				w_full = true,
				gap = "$horizon.space.6",
				items = "start",
				ui.column {
					shrink = 0,
					ui.div { h = 1 },
					icons.svg(if pros then "check" else "minus", {
						-- hz-literal: the web's `size-3.5` icons.
						size = 14,
						tint = if pros then "$horizon.color.success" else "$horizon.color.fg_subtle",
					}),
				},
				small(t, "$horizon.color.fg", { wrap = true, grow = 1, w = 0, min_w = 0 }),
			}
		)
	end
	return ui.column(col)
end

-- An open row's body (web `TradeOffs`): 0 12 12 38 (narrow 0 12 12 12), 8
-- apart: the description, the gains and costs in a panel box (key corner,
-- line_soft ring, 10 12; two columns 12 apart, narrow one column 8 apart),
-- the footnote.
local function trade_offs(o: Option): Node
	local body: { [any]: any } = {
		w_full = true,
		gap = "$horizon.space.8",
		pl = "$horizon.agent.trade_offs",
		pr = "$horizon.space.12",
		pb = "$horizon.space.12",
		queries = agent.narrow { pl = "$horizon.space.12" },
		class = "hz-trade-offs",
	}
	if o.description and o.description ~= "" then
		table.insert(body, agent.text(o.description))
	end
	local pros, cons = o.pros or {}, o.cons or {}
	if #pros > 0 or #cons > 0 then
		table.insert(
			body,
			ui.row {
				w_full = true,
				items = "start",
				gap = "$horizon.space.12",
				px = "$horizon.space.12",
				py = "$horizon.space.10",
				bg = "$horizon.color.panel",
				rounded = "$horizon.radius.key",
				outline = 1,
				outline_offset = 0,
				outline_color = "$horizon.color.line_soft",
				queries = agent.narrow { direction = "column", gap = "$horizon.space.8" },
				if #pros > 0 then notes("Gains", pros, true) else ui.div(agent.only_wide { grow = 1, w = 0 }),
				if #cons > 0 then notes("Costs", cons, false) else ui.div(agent.only_wide { grow = 1, w = 0 }),
			}
		)
	end
	local foot = M.footnote(o)
	if foot then
		table.insert(body, agent.text(foot, { step = "xs", color = "$horizon.color.fg_subtle", plain = true }))
	end
	return ui.column(body)
end

export type RowContext = {
	multiple: boolean,
	picked: (id: string) -> boolean,
	-- The row open now.
	open: (id: string) -> boolean,
	locked: () -> boolean,
	pick: (id: string) -> (),
	-- The chevron: open or close `id` alone.
	set_open: (id: string, open: boolean) -> (),
}

-- The picked rows' tint (web `bg-hz-accent/7`), else nothing.
local function tint(on: () -> boolean): () -> string
	return function(): string
		return if on() then "$horizon.depth.pick" else "$horizon.depth.clear"
	end
end

-- hz-literal: a row's least height (web `min-h-10`; its narrow one is the
-- query's `min-h-12`).
local ROW_H = 40

-- The inside focus ring of a row in the clipped list.
local INNER_RING = {
	border = "$horizon.focus.width",
	border_color = "$horizon.color.focus_ring",
	border_over = true,
}

-- One answer row (web `OptionRow`, native `HzOptionRow`): the row (min 40,
-- narrow 48; 12 sideways, 10 between) with the mark, the label, the star,
-- the description (truncated; hidden narrow and on the open row), "Your
-- pick" on the open picked row of a single-answer list, a 24 chevron when
-- the option has details; then, open, its trade-offs. The whole row picks;
-- the chevron opens it alone. `following`: a hairline above it.
function M.row(o: Option, ctx: RowContext, following: boolean): Node
	local function on(): boolean
		return ctx.picked(o.id)
	end
	local details = M.has_details(o)
	local function is_open(): boolean
		return details and ctx.open(o.id)
	end
	local head: { [any]: any } = {
		w_full = true,
		min_h = ROW_H,
		items = "center",
		gap = "$horizon.space.10",
		pl = "$horizon.space.12",
		pr = "$horizon.space.12",
		-- hz-literal: the narrow row's height (web `@max-[32rem]:min-h-12`).
		queries = agent.narrow { min_h = 48 },
		role = if ctx.multiple then "checkbox" else "radio",
		checked = on,
		label = o.label,
		class = "hz-option",
		focusable = function(): boolean
			return not ctx.locked()
		end,
		focus = INNER_RING,
		on_click = function()
			if not ctx.locked() then
				ctx.pick(o.id)
			end
		end,
		M.mark(on, ctx.multiple),
		label(o.label),
	}
	if o.recommended then
		table.insert(head, recommended())
	end
	-- The flex-1 room stays when empty, pushing "Your pick" and the chevron
	-- to the end.
	table.insert(
		head,
		ui.row {
			grow = 1,
			min_w = 0,
			if o.description
				then ui.show(function(): boolean
					return not is_open()
				end, small(o.description, "$horizon.color.fg_muted", agent.only_wide { truncate = true, min_w = 0 }))
				else nil,
		}
	)
	if not ctx.multiple then
		table.insert(
			head,
			ui.show(function(): boolean
				return on() and is_open()
			end, control.text(agent.only_wide {
				"Your pick",
				literal = true,
				shrink = 0,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.xs.size",
				line_height = "$horizon.text.xs.line",
				color = "$horizon.color.fg_subtle",
			}))
		)
	end
	if details then
		table.insert(
			head,
			agent.round(function(): string
				return if is_open() then "chevronUp" else "chevronDown"
			end, function(): string
				return `{if is_open() then "Hide" else "Show"} trade-offs: {o.label}`
			end, function()
				ctx.set_open(o.id, not is_open())
			end, { pull = true, expanded = is_open })
		)
	end
	return ui.column {
		w_full = true,
		relative = true,
		bg = tint(on),
		if following then agent.hairline() else nil,
		ui.row(head),
		if details then ui.show(is_open, trade_offs(o)) else nil,
	}
end

-- The rows' list (native `HzOptionList`): one card-corner list with a
-- 1-point `line` ring, rows split by `line` hairlines.
function M.list(rows: { Node }, extra: { [any]: any }?): Node
	local p: { [any]: any } = {
		w_full = true,
		-- (A clipped box would shrink below its rows in a short column.)
		shrink = 0,
		rounded = "$horizon.radius.card",
		overflow = "hidden",
		outline = 1,
		outline_offset = 0,
		outline_color = "$horizon.color.line",
	}
	for k, v in extra or {} do
		p[k] = v
	end
	for _, r in rows do
		table.insert(p, r)
	end
	return ui.column(p)
end

-- A list prop as a list now (a state, a function or a plain list).
local function list_of(v: any): { any }
	return (control.value(v) or {}) :: { any }
end

-- A binding of a list or string: the caller's state, or one of our own.
local HzQuestion = ui.component(function(props: Props): Node
	local options = props.options or {}
	local multiple = props.multiple == true
	local value = control.binding(props.value, {})
	local other = control.binding(props.other_text, "")
	local more_text = control.binding(props.more_text, "")
	local own_status = ui.use_state("open")
	local function status(): Status
		if props.status == nil then
			return own_status:get()
		end
		return control.value(props.status) :: Status
	end
	local function answered(): boolean
		return status() == "answered"
	end
	local function is_disabled(): boolean
		return control.value(props.disabled) == true
	end
	local function locked(): boolean
		return is_disabled() or status() ~= "open"
	end
	local open = control.binding(props.open, not answered())
	local expanded = ui.use_state(M.logic.initially_open(options, value:peek(), multiple))
	local echo = ui.use_state(nil :: any)

	-- An answered question collapses (once, as it becomes answered; the
	-- reader may open it again).
	local was_answered = answered()
	ui.effect(function()
		local now = answered()
		if now ~= was_answered then
			was_answered = now
			if now then
				open:set(false)
			end
		end
	end)

	local function picked(id: string): boolean
		return contains(value:get(), id)
	end
	local function pick(id: string)
		if locked() then
			return
		end
		value:set(M.logic.picking(id, value:peek(), multiple))
		if not multiple then
			for _, o in options do
				if o.id == id and M.has_details(o) then
					expanded:set(id)
				end
			end
		end
	end
	local function type_other(text: string)
		other:set(text)
		local next = M.logic.typing_other(text, value:peek(), multiple)
		if next then
			value:set(next)
		end
	end
	local function ready(): boolean
		return M.logic.is_ready(value:get(), other:get())
	end
	local function submit()
		if locked() or not M.logic.is_ready(value:peek(), other:peek()) then
			return
		end
		if props.status == nil then
			own_status:set("answered")
		end
		if props.on_submit then
			local v = value:peek()
			props.on_submit(table.clone(v), if contains(v, OTHER) then trim(other:peek()) else nil)
		end
	end

	local shown = ui.computed(function(): { any }
		return agent.shown(list_of(props.thread), echo:get())
	end)
	local function replies(): number
		return #shown:get()
	end

	local ctx: RowContext = {
		multiple = multiple,
		picked = picked,
		open = function(id: string): boolean
			return expanded:get() == id
		end,
		locked = locked,
		pick = pick,
		set_open = function(id: string, next: boolean)
			expanded:set(if next then id else nil)
		end,
	}

	-- The header: the status mark (dashed ring open, success check
	-- answered), the title over the description or "Answered · N replies",
	-- the answer badge, the chevron.
	local header = ui.row {
		w_full = true,
		gap = "$horizon.space.10",
		items = function(): string
			return if answered() then "center" else "start"
		end,
		ui.show(
			answered,
			ui.row {
				w = "$horizon.agent.mark",
				h = "$horizon.agent.mark",
				shrink = 0,
				items = "center",
				justify = "center",
				rounded = "$radius.full",
				bg = "$horizon.color.success",
				aria_hidden = true,
				icons.svg("check", { size = CHECK, tint = "$horizon.color.on_fill" }),
			},
			ui.column {
				shrink = 0,
				aria_hidden = true,
				-- (The web's `mt-px`.)
				ui.div { h = 1 },
				ui.div {
					w = "$horizon.agent.mark",
					h = "$horizon.agent.mark",
					rounded = "$radius.full",
					-- hz-literal: the web's `border-[1.5px] border-dashed` ring;
					-- the dash is the native's 3 on 3.
					border = 1.5,
					border_dash = { 3, 3 },
					border_color = "$horizon.color.line_strong",
				},
			}
		),
		ui.column {
			grow = 1,
			min_w = 0,
			control.text {
				props.title,
				literal = true,
				role = "heading",
				heading = 3, -- hz-literal: a heading level (web h3)
				wrap = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.md.size",
				line_height = "$horizon.text.md.line",
				weight = "$horizon.weight.semibold",
				color = "$horizon.color.fg",
			},
			ui.show(
				answered,
				small(function(): string
					return M.logic.answered_line(replies())
				end, "$horizon.color.fg_muted"),
				if props.description
					then small(props.description, "$horizon.color.fg_muted", { wrap = true })
					else nil
			),
		},
		ui.show(
			function(): boolean
				return answered() and M.logic.answer(options, value:get(), other:get()) ~= ""
			end,
			ui.row {
				-- hz-literal: the answer badge's height (web `h-[18px]`).
				h = 18,
				max_w = "45%",
				min_w = 0,
				shrink = 0,
				items = "center",
				gap = "$horizon.space.4",
				px = "$horizon.agent.badge_px",
				rounded = "$radius.full",
				bg = "$horizon.color.success_tint",
				color = "$horizon.color.success_fg",
				-- hz-literal: the web's `size-[11px]` check.
				icons.svg("check", { size = 11, shrink = 0 }),
				control.text {
					function(): string
						return M.logic.answer(options, value:get(), other:get())
					end,
					truncate = true,
					min_w = 0,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.xs.size",
					line_height = "$horizon.text.xs.line",
					weight = "$horizon.weight.medium",
				},
			}
		),
		agent.round(function(): string
			return if open:get() then "chevronUp" else "chevronDown"
		end, function(): string
			return if open:get() then "Collapse question" else "Expand question"
		end, function()
			open:set(not open:peek())
		end, {
			pull = true,
			lift = function(): boolean
				return not answered()
			end,
			expanded = open,
			id = if props.id then `{props.id}-toggle` else nil,
		}),
	}

	-- The rows, Other and Tell me more.
	local rows: { Node } = {}
	table.insert(
		rows,
		ui.each(options, function(o: Option, i: number): Node
			return M.row(o, ctx, i > 1)
		end, {
			key = function(o: Option): string
				return o.id
			end,
			w_full = true,
		})
	)
	if props.allow_other then
		local function other_on(): boolean
			return picked(OTHER)
		end
		table.insert(
			rows,
			ui.row {
				w_full = true,
				relative = true,
				min_h = ROW_H,
				-- hz-literal: the narrow row's height (web `@max-[32rem]:min-h-12`).
				queries = agent.narrow { min_h = 48 },
				items = "center",
				gap = "$horizon.space.10",
				px = "$horizon.space.12",
				bg = tint(other_on),
				if #options > 0 then agent.hairline() else nil,
				ui.row {
					self = "stretch",
					items = "center",
					gap = "$horizon.space.10",
					role = if multiple then "checkbox" else "radio",
					checked = other_on,
					label = "Other",
					focusable = function(): boolean
						return not locked()
					end,
					focus = INNER_RING,
					on_click = function()
						pick(OTHER)
					end,
					M.mark(other_on, multiple),
					label("Other"),
				},
				ui.row {
					grow = 1,
					min_w = 0,
					py = "$horizon.space.4",
					M.other_field { other = other, on_type = type_other, submit = submit, locked = locked },
				},
			}
		)
	end
	local body_rows = {
		w_full = true,
		gap = "$horizon.space.12",
		role = if multiple then "group" else "radiogroup",
		label = props.title,
		opacity = function(): number
			return if is_disabled() then control.DISABLED_OPACITY else 1
		end,
		on_key = function(e): boolean
			if multiple or locked() or e.editing or #options == 0 then
				return false
			end
			if e.key ~= "ArrowDown" and e.key ~= "ArrowUp" then
				return false
			end
			local ids = {}
			for _, o in options do
				table.insert(ids, o.id)
			end
			if props.allow_other then
				table.insert(ids, OTHER)
			end
			local current = 0
			for i, id in ids do
				if picked(id) then
					current = i
					break
				end
			end
			local next = if e.key == "ArrowDown" then math.min(current + 1, #ids) else math.max(current - 1, 1)
			pick(ids[next])
			return true
		end,
		M.list(rows),
	}
	if props.allow_more then
		local function more_on(): boolean
			return picked(MORE)
		end
		-- The row, and under it, once picked, the field for what the user
		-- wants explained; the card rounds to the card corner around both.
		table.insert(
			body_rows,
			ui.column(agent.card {
				w_full = true,
				rounded = function(): string
					return if more_on() then "$horizon.radius.card" else "$radius.full"
				end,
				-- (Its ring is `line`, the web's `ring-hz-line`.)
				outline_color = "$horizon.color.line",
				ui.row {
					w_full = true,
					-- hz-literal: Tell me more's height (web `min-h-[38px]`).
					min_h = 38,
					items = "center",
					gap = "$horizon.space.8",
					px = "$horizon.space.12",
					rounded = "$radius.full",
					role = "radio",
					checked = more_on,
					label = "Tell me more",
					focusable = function(): boolean
						return not locked()
					end,
					focus = control.ring,
					on_click = function()
						pick(MORE)
					end,
					class = "hz-more",
					M.mark(more_on, false),
					-- hz-literal: the web's `size-3.5` chat icon.
					icons.svg("chat", { size = 14, tint = "$horizon.color.fg_muted", shrink = 0 }),
					small("Tell me more", "$horizon.color.fg", { weight = "$horizon.weight.semibold", shrink = 0 }),
					small(
						"None of these yet: the agent answers before you pick.",
						"$horizon.color.fg_muted",
						agent.only_wide { truncate = true, min_w = 0 }
					),
				},
				ui.show(
					more_on,
					ui.row {
						w_full = true,
						px = "$horizon.space.12",
						-- (The web's `pb-2.5`.)
						pb = "$horizon.space.10",
						M.other_field {
							other = more_text,
							on_type = function(text: string)
								more_text:set(text)
							end,
							submit = submit,
							locked = locked,
							label = "What should the agent explain?",
							placeholder = function(): string
								return control.value(props.more_placeholder) or "What should the agent explain?"
							end,
						},
					}
				),
			})
		)
	end

	-- The footer: the status line and Send (sm; narrow control_lg tall with
	-- base type and `agent.narrow_px` sides, web `@max-[32rem]:h-hz-control-lg
	-- px-4 text-hz-base`).
	local function send_button(narrow: boolean): Node
		return HzButton {
			title = function(): string
				return if props.allow_more and picked(MORE)
					then "Ask"
					else control.value(props.submit_label) or "Send answer"
			end,
			variant = "primary",
			size = "sm",
			tall = narrow,
			px = if narrow then "$horizon.agent.narrow_px" else nil,
			is_loading = function(): boolean
				return status() == "sending"
			end,
			disabled = function(): boolean
				return is_disabled() or not ready()
			end,
			action = submit,
		}
	end
	local footer = ui.row {
		w_full = true,
		items = "center",
		gap = "$horizon.space.8",
		control.text {
			function(): string
				return M.logic.status_line(status(), value:get(), multiple)
			end,
			role = "status",
			grow = 1,
			min_w = 0,
			truncate = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			color = "$horizon.color.fg_subtle",
		},
		ui.row(agent.only_wide { shrink = 0, send_button(false) }),
		ui.row(agent.only_narrow { shrink = 0, send_button(true) }),
	}

	-- The conversation: the thread, then (while a host listens and it isn't
	-- answered) the reply field.
	local function can_reply(): boolean
		return props.on_reply ~= nil and not answered()
	end
	local conversation = ui.show(
		function(): boolean
			return replies() > 0 or can_reply()
		end,
		agent.section {
			agent.caps("Conversation"),
			ui.show(function(): boolean
				return replies() > 0
			end, agent.HzThreadMessages { replies = shown }),
			ui.show(
				can_reply,
				agent.HzReplyField {
					placeholder = "Reply to the agent…",
					label = "Reply to the agent",
					disabled = props.disabled,
					on_send = function(text: string)
						echo:set(agent.adding(text, list_of(props.thread), echo:peek()))
						if props.on_reply then
							props.on_reply(text)
						end
					end,
				}
			),
		}
	)

	-- The outer box is the query container; the card follows its width.
	return ui.column {
		id = props.id,
		w_full = true,
		min_w = 0,
		container = true,
		role = "group",
		label = props.title,
		on_key = function(e): boolean
			if e.key == "Enter" and e.cmd then
				submit()
				return true
			end
			return false
		end,
		ui.column(agent.card {
			w_full = true,
			gap = "$horizon.space.12",
			p = "$horizon.space.16",
			queries = agent.narrow { p = "$horizon.agent.narrow_p" },
			class = "hz-question",
			header,
			ui.show(
				function(): boolean
					return open:get()
				end,
				ui.column {
					w_full = true,
					gap = "$horizon.space.12",
					ui.column(body_rows),
					ui.show(function(): boolean
						return not answered()
					end, footer),
					conversation,
				}
			),
		}),
	}
end)

-- The Other row's field (and Tell me more's): the field well (`size.field`,
-- field corner, 10 in, base type); typing picks Other, Return sends.
M.other_field = ui.component(function(p: { [string]: any }): Node
	local other, on_type, submit, locked = p.other, p.on_type, p.submit, p.locked
	do
		local focused = ui.use_state(false)
		local hovered = ui.use_state(false)
		return ui.row {
			w_full = true,
			min_w = 0,
			h = "$horizon.size.field",
			px = "$horizon.space.10",
			items = "center",
			rounded = "$horizon.radius.field",
			cursor = "text",
			bg = function(): string
				if focused:get() then
					return "$horizon.color.surface"
				elseif hovered:get() and not locked() then
					return "$horizon.depth.field_hover"
				end
				return "$horizon.color.well"
			end,
			shadow = function(): string
				return if focused:get() then "$horizon.shadow.focus" else "$horizon.shadow.well"
			end,
			inset_shadow = function(): string
				return if focused:get() then "$horizon.inset.focus" else "$horizon.inset.well"
			end,
			on_hover = function(inside: boolean)
				hovered:set(inside)
			end,
			ui.input {
				value = function(): string
					return other:get()
				end,
				on_change = on_type,
				label = p.label or "Your own answer",
				placeholder = p.placeholder or "Your own answer",
				placeholder_color = "$horizon.color.fg_subtle",
				caret_color = "$horizon.color.accent",
				font = "$horizon.font.sans",
				text_size = "$horizon.text.base.size",
				line_height = "$horizon.text.base.line",
				color = "$horizon.color.fg",
				-- (Fully transparent: the well is the field's.)
				bg = "transparent",
				hover = { bg = "transparent" },
				focus = { outline = 0, border = 0 },
				px = 0,
				py = 0,
				h = "100%",
				grow = 1,
				w = 0,
				min_w = 0,
				rounded = 0,
				border = 0,
				dim = false,
				read_only = locked,
				disabled = locked,
				on_focus = function()
					focused:set(true)
				end,
				on_blur = function()
					focused:set(false)
				end,
				on_key = function(e): boolean
					if e.key == "Enter" and not e.cmd then
						submit()
						return true
					end
					return false
				end,
			},
		}
	end
end)

M.HzQuestion = HzQuestion

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzQuestion(props)
	end,
})
