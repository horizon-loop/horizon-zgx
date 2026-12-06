-- The pieces the agent cards share (HzQuestion, HzDecisionCard,
-- HzReviewFinding): the card look, the narrow layout's bound, agent text
-- with `inline code`, the round icon button, the thread of replies and the
-- reply field (desktop: horizon-native HzAgentThread.swift, `HzThreadMessages`,
-- `HzReplyField`; web: horizon-ui components/ai/thread.tsx `ThreadMessages`,
-- `ReplyField`, `InlineText`).
--
--   HzThreadMessages { replies = { { author = "Dana", meta = "author", text = "Do refunds need the key?" } } }
--   HzReplyField { placeholder = "Reply…", on_send = function(text) … end }
--
-- A reply is `{ id?, author, text, meta?, agent? }` (native `HzThreadReply`):
-- `agent` draws the AI gradient avatar with a sparkle, else the author's
-- initial on hover_2.

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Reply = { id: string?, author: string, text: string, meta: string?, agent: boolean? }

local M = {}

-- hz-literal: the narrow layout's bound (web `@max-[32rem]`: under 512 wide,
-- a container query there too), inclusive here.
M.NARROW = 511.5

-- `queries` for a style taken while the card is narrow (the nearest
-- `container` is the card's own outer box).
function M.narrow(style: { [string]: any }): { any }
	return { { max_width = M.NARROW, style = style } }
end

-- Shown only while narrow, or only while wide. (Each hides by a query: a
-- query that would show a node hidden by its props doesn't, at b9e744d.)
function M.only_narrow(props: { [any]: any }): { [any]: any }
	-- hz-literal: the wide layout's least width (web 32rem, 512).
	props.queries = { { min_width = 512, style = { hidden = true } } }
	return props
end
function M.only_wide(props: { [any]: any }): { [any]: any }
	props.queries = M.narrow { hidden = true }
	return props
end

-- The agent cards' look (web `rounded-hz-card bg-hz-surface shadow-hz-1
-- ring-1 ring-hz-line-soft`; native `hzAgentCard`): the card recipe and a
-- 1-point `line_soft` ring outside the edge. Adds it to `props`.
function M.card(props: { [any]: any }): { [any]: any }
	hzDepth("card", props)
	props.outline = 1
	props.outline_offset = 0
	props.outline_color = props.outline_color or "$horizon.color.line_soft"
	return props
end

-- `hz-hairline-t`: a 1-point line along the top edge, inside the box (its
-- parent `relative`).
function M.hairline(color: string?): Node
	return ui.div {
		absolute = true,
		top = 0,
		left = 0,
		right = 0,
		h = 1,
		bg = color or "$horizon.color.line",
		aria_hidden = true,
	}
end

-- A token's value now (span sizes and fonts take plain values).
local function get(name: string): any
	return control.metric(name)
end

-- `text` split at backtick pairs (native `HzInlineCode.runs`): a run of at
-- least one character between backticks is code; the rest, unmatched
-- backticks included, is plain.
function M.runs(text: string): { { text: string, code: boolean } }
	local out = {}
	local plain = ""
	local i = 1
	while i <= #text do
		local open = string.find(text, "`", i, true)
		if not open then
			break
		end
		local close = string.find(text, "`", open + 1, true)
		if not close or close == open + 1 then
			plain ..= string.sub(text, i, open)
			i = open + 1
		else
			plain ..= string.sub(text, i, open - 1)
			if plain ~= "" then
				table.insert(out, { text = plain, code = false })
			end
			plain = ""
			table.insert(out, { text = string.sub(text, open + 1, close - 1), code = true })
			i = close + 1
		end
	end
	plain ..= string.sub(text, i)
	if plain ~= "" then
		table.insert(out, { text = plain, code = false })
	end
	return out
end

export type TextOptions = {
	-- A `horizon.text.<step>` (default "sm").
	step: string?,
	-- A line height token in place of the step's.
	line: string?,
	color: string?,
	weight: string?,
	-- Code in plain mono (a footnote), not on a chip.
	plain: boolean?,
	-- One line, ending in "…".
	truncate: boolean?,
}

-- Agent text (web `InlineText`): wraps; `inline code` sits on a hover_2
-- chip (mono `text.sm`, 4 across, the chip corner), or is plain mono.
function M.text(text: string, opts: TextOptions?): Node
	local o = opts or {}
	local step = o.step or "sm"
	local props: { [any]: any } = {
		literal = true,
		font = "$horizon.font.sans",
		text_size = `$horizon.text.{step}.size`,
		line_height = o.line or `$horizon.text.{step}.line`,
		weight = o.weight,
		color = o.color or "$horizon.color.fg",
		wrap = not o.truncate,
		truncate = o.truncate,
		w_full = true,
		label = text,
	}
	local mono = get("horizon.font.mono")
	for _, run in M.runs(text) do
		if not run.code then
			table.insert(props, ui.span { run.text, literal = true })
		elseif o.plain then
			table.insert(props, ui.span { run.text, literal = true, font = mono })
		else
			table.insert(
				props,
				ui.span {
					run.text,
					literal = true,
					font = mono,
					text_size = get("horizon.text.sm.size"),
					bg = "$horizon.color.hover_2",
					padding = get("horizon.space.4"),
					radius = get("horizon.radius.chip"),
				}
			)
		end
	end
	return control.rich(props)
end

-- A mono caps caption (web `hz-caps text-hz-xs text-hz-fg-subtle`).
function M.caps(text: string, color: string?): Node
	return control.text {
		-- (zgx has no text-transform: the web's `uppercase`, applied here.)
		string.upper(text),
		literal = true,
		label = text,
		shrink = 0,
		font = "$horizon.font.mono",
		text_size = "$horizon.text.xs.size",
		line_height = "$horizon.text.xs.line",
		letter_spacing = "$horizon.text.xs.caps",
		weight = "$horizon.weight.caps",
		color = color or "$horizon.color.fg_subtle",
	}
end

export type RoundOptions = {
	-- Whether it takes clicks (a function follows state).
	enabled: any?,
	-- The web's `-mr-1`: 4 points past the end of its box.
	pull: boolean?,
	-- The web's `-mt-0.5`: 2 points above its place (a function follows state).
	lift: any?,
	expanded: any?,
	id: string?,
}

-- hz-literal: the round icon button's box and glyph (web `size-6`,
-- `size-3.5`; literals there too).
local ROUND = 24
local ROUND_ICON = 14

-- A 24 round ghost icon button (the cards' chevrons, the reply field's
-- send; native `HzRoundIconButton`): `fg_subtle`, under the pointer the
-- `hover` fill and `fg`. `icon` may be a function of state (a name).
function M.round(icon: any, label: any, action: () -> (), opts: RoundOptions?): Node
	local o = opts or {}
	local function enabled(): boolean
		return o.enabled == nil or control.value(o.enabled) == true
	end
	local glyph: Node
	if type(icon) == "function" then
		glyph = ui.presence(icon, function(name: string): Node
			return icons.svg(name :: any, { size = ROUND_ICON })
		end)
	else
		glyph = icons.svg(icon, { size = ROUND_ICON })
	end
	return ui.row {
		id = o.id,
		role = "button",
		label = label,
		expanded = o.expanded,
		w = ROUND,
		h = ROUND,
		shrink = 0,
		items = "center",
		justify = "center",
		rounded = "$radius.full",
		mr = if o.pull then "$horizon.agent.pull" else nil,
		mt = if o.lift == nil
			then nil
			else function(): any
				return if control.value(o.lift) then "$horizon.agent.lift" else 0
			end,
		color = "$horizon.color.fg_subtle",
		focusable = enabled,
		focus = control.ring,
		disabled = function(): boolean
			return not enabled()
		end,
		hover = { bg = "$horizon.color.hover", color = "$horizon.color.fg" },
		on_click = function()
			if enabled() then
				action()
			end
		end,
		glyph,
	}
end

-- hz-literal: the avatar's box and its sparkle (web `size-5`, `size-3`;
-- literals there too) and the initial's line (native 10/12).
local AVATAR = 20
local SPARKLE = 12
local INITIAL_LINE = 12

-- The web's `text-hz-ai` (the same 110° line of ai_text_1, ai_text_2 at
-- 55%, ai_text_3, clipped to the glyphs) as a layer shader recolouring its
-- text: `text_gradient` takes no theme colours either.
M.AI_TEXT = ui.layer_shader([[
fn layer(input: LayerInput) -> vec4<f32> {
	let a = radians(110.0);
	let dir = vec2<f32>(sin(a), -cos(a));
	let len = abs(input.size.x * sin(a)) + abs(input.size.y * cos(a));
	let t = clamp(dot(input.p - input.size * 0.5, dir) / max(len, 1.0) + 0.5, 0.0, 1.0);
	let c0 = input.params[0];
	let c1 = input.params[1];
	let c2 = input.params[2];
	var c = mix(c1, c2, (t - 0.55) / 0.45);
	if (t < 0.55) {
		c = mix(c0, c1, t / 0.55);
	}
	return vec4<f32>(c.rgb, c.a * input.color.a);
}]])

-- Props painting a text in the AI text gradient (`text-hz-ai`).
function M.ai_text(props: { [any]: any }): { [any]: any }
	props.color = "$horizon.color.ai_text_2"
	props.layer_shader = M.AI_TEXT
	props.layer_params = { "$horizon.color.ai_text_1", "$horizon.color.ai_text_2", "$horizon.color.ai_text_3" }
	-- (A drive with its clock off binds every row's theme colour: Gaps.md.)
	props.layer_clock = false
	return props
end

local function avatar(reply: Reply): Node
	if reply.agent then
		local p = hzDepth.ai_fill()
		p.w = AVATAR
		p.h = AVATAR
		p.shrink = 0
		p.items = "center"
		p.justify = "center"
		p.rounded = "$radius.full"
		p.bg = "$horizon.color.ai_2"
		p.aria_hidden = true
		table.insert(p, icons.svg("sparkles", { size = SPARKLE, tint = "$horizon.color.fg_on_accent" }))
		return ui.row(p)
	end
	local initial = string.upper(string.sub(string.gsub(reply.author, "^%s+", ""), 1, 1))
	return ui.row {
		w = AVATAR,
		h = AVATAR,
		shrink = 0,
		items = "center",
		justify = "center",
		rounded = "$radius.full",
		bg = "$horizon.color.hover_2",
		aria_hidden = true,
		control.text {
			initial,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.agent.initial",
			line_height = INITIAL_LINE,
			weight = "$horizon.weight.semibold",
			color = "$horizon.color.fg_muted",
		},
	}
end

-- One reply: the avatar, the name (sm semibold) and meta (xs subtle) 8
-- apart on a baseline, the text (sm) a point below.
function M.reply(reply: Reply): Node
	return ui.row {
		w_full = true,
		gap = "$horizon.space.10",
		items = "start",
		role = "listitem",
		class = "hz-reply",
		avatar(reply),
		ui.column {
			grow = 1,
			min_w = 0,
			ui.row {
				gap = "$horizon.space.8",
				items = "baseline",
				control.text {
					reply.author,
					literal = true,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.sm.size",
					line_height = "$horizon.text.sm.line",
					weight = "$horizon.weight.semibold",
					color = "$horizon.color.fg",
				},
				if reply.meta
					then control.text {
						reply.meta,
						literal = true,
						font = "$horizon.font.sans",
						text_size = "$horizon.text.xs.size",
						line_height = "$horizon.text.xs.line",
						color = "$horizon.color.fg_subtle",
					}
					else nil,
			},
			-- (The web's `mt-px`.)
			ui.div { h = 1 },
			M.text(reply.text),
		},
	}
end

-- The thread shown: the host's replies, then the ones the user sent while
-- the host's value is still the one they were sent against (native
-- `HzThreadEcho`). `echo` is `{ base: string, replies: { Reply } }`.
function M.signature(thread: { Reply }): string
	local parts = {}
	for _, r in thread do
		table.insert(parts, `{r.id or ""}\31{r.author}\31{r.text}`)
	end
	return table.concat(parts, "\30")
end

function M.shown(thread: { Reply }, echo: any): { Reply }
	if not echo or echo.base ~= M.signature(thread) then
		return thread
	end
	local out = table.clone(thread)
	for _, r in echo.replies do
		table.insert(out, r)
	end
	return out
end

function M.adding(text: string, thread: { Reply }, echo: any): any
	local base = M.signature(thread)
	local kept = if echo and echo.base == base then table.clone(echo.replies) else {}
	table.insert(kept, { author = "You", text = text })
	return { base = base, replies = kept }
end

-- A list state of replies keyed for `ui.each`: each its `id`, else its place.
function M.keyed(replies: { Reply }): { any }
	local out = {}
	for i, r in replies do
		local row = table.clone(r) :: any
		row.key = r.id or `#{i}`
		table.insert(out, row)
	end
	return out
end

export type MessagesProps = {
	-- The replies, oldest first: a list or a list state.
	replies: any,
}

-- The replies, oldest first, 10 apart (web `ThreadMessages`).
M.HzThreadMessages = ui.component(function(props: MessagesProps): Node
	local list = if control.is_state(props.replies)
		then ui.computed(function()
			return M.keyed(props.replies:get())
		end)
		else M.keyed(props.replies or {})
	return ui.each(list, function(r: any): Node
		return M.reply(r)
	end, {
		key = function(r: any): string
			return r.key
		end,
		w_full = true,
		gap = "$horizon.space.10",
		role = "list",
	})
end)

export type ReplyProps = {
	placeholder: string,
	label: string?,
	disabled: any?,
	-- Focus the field as it appears (ReviewFinding's Reply).
	auto_focus: boolean?,
	on_send: (text: string) -> (),
	-- Escape (ReviewFinding closes its field).
	on_cancel: (() -> ())?,
	id: string?,
}

local function trim(s: string): string
	return (string.gsub(string.gsub(s, "^%s+", ""), "%s+$", ""))
end

-- A one-line reply well (web `ReplyField` on `TextField`, `px-2.5
-- text-hz-base`): the field well, `size.field` tall, a 24 round send button
-- inside its end. Return sends (the text clears); Escape calls `on_cancel`.
M.HzReplyField = ui.component(function(props: ReplyProps): Node
	local text = ui.use_state("")
	local focused = ui.use_state(false)
	local hovered = ui.use_state(false)
	local function is_disabled(): boolean
		return control.value(props.disabled) == true
	end
	local function send()
		local t = trim(text:peek())
		if t == "" or is_disabled() then
			return
		end
		props.on_send(t)
		text:set("")
	end
	return ui.row {
		id = props.id,
		w_full = true,
		min_w = 0,
		h = "$horizon.size.field",
		pl = "$horizon.space.10",
		pr = "$horizon.space.10",
		gap = "$horizon.space.8",
		items = "center",
		rounded = "$horizon.radius.field",
		cursor = "text",
		opacity = function(): number
			return if is_disabled() then control.DISABLED_OPACITY else 1
		end,
		-- The well (web `hz-field`): lighter under the pointer, the surface
		-- with the focus glow while typed in (as HzField).
		bg = function(): string
			if focused:get() then
				return "$horizon.color.surface"
			elseif hovered:get() and not is_disabled() then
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
			value = text,
			label = props.label or props.placeholder,
			placeholder = props.placeholder,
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
			on_mount = if props.auto_focus
				then function(el: any)
					el:focus()
				end
				else nil,
			read_only = is_disabled,
			disabled = is_disabled,
			on_focus = function()
				focused:set(true)
			end,
			on_blur = function()
				focused:set(false)
			end,
			on_key = function(e): boolean
				if e.key == "Enter" and not e.cmd then
					send()
					return true
				elseif e.key == "Escape" and props.on_cancel then
					props.on_cancel()
					return true
				end
				return false
			end,
		},
		M.round("paperPlane", "Send reply", send, {
			pull = true,
			enabled = function(): boolean
				return not is_disabled() and trim(text:get()) ~= ""
			end,
		}),
	}
end)

-- The conversation block under a card (native `HzThreadSection`): 12 above
-- a `line` hairline, its content 10 apart.
function M.section(children: { Node }): Node
	local props: { [any]: any } = {
		w_full = true,
		relative = true,
		pt = "$horizon.space.12",
		gap = "$horizon.space.10",
		M.hairline(),
	}
	for _, c in children do
		table.insert(props, c)
	end
	return ui.column(props)
end

return M
