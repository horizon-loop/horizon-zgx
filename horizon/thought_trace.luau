-- HzThoughtTrace: the agent's visible working (web: horizon-ui
-- `ThoughtTrace`, components/ai/ThoughtTrace.tsx; desktop `HzThoughtTrace`,
-- Components/AI/HzThoughtTrace.swift). A header button (the AI sparkle,
-- "Thinking…" or "Thought for 8s", a chevron that turns when open) over one
-- of four bodies: a status list on a hairline rail, italic reasoning, source
-- chips or a code box.
--
--   HzThoughtTrace { steps = { { id = "read", label = "Reading InvoiceService.kt", status = "done" } }, elapsed_ms = 8000 }
--   HzThoughtTrace { variant = "reasoning", reasoning = text }   -- still thinking: no elapsed_ms
--
-- Settled (the header reads "Thought…"): every step done, or, for the other
-- bodies, `elapsed_ms` given. While it is not, the sparkle turns once each
-- 3 s, the label and the active step take the AI colour, and reasoning and
-- code end in the caret (all at rest under reduced motion or static
-- rendering, `horizon.static`). `collapsed` is a boolean state the header
-- toggles (else its own, starting at `default_collapsed`); reasoning stays in
-- view collapsed, clamped to four lines. The web's `simulate` (the trace
-- playing itself) is a demo device and isn't offered: the host drives it.

local HzCaret = require("@self/caret")
local HzSpinner = require("@self/spinner")
local control = require("@self/control")
local icons = require("@self/icons")
local markdown = require("@self/markdown")
local syntax = require("@self/syntax")

export type Status = "pending" | "active" | "done"
export type Step = { id: string, label: string, detail: string?, status: Status }
export type Source = { title: string, url: string?, icon: icons.Name? }
export type Variant = "steps" | "reasoning" | "search" | "coding"
export type Props = {
	variant: Variant?,
	steps: { Step }?,
	reasoning: string?,
	sources: { Source }?,
	code: string?,
	elapsed_ms: number?,
	collapsed: any?,
	default_collapsed: boolean?,
	on_collapsed_change: ((collapsed: boolean) -> ())?,
}

local M = {}

-- web STEP_STATUS_TEXT (lib/stepStatus.ts): what a step's mark says.
local SPOKEN: { [Status]: string } = { pending = "Pending", active = "In progress", done = "Completed" }

-- Settled: every step done, or (other bodies) the time given.
function M.is_settled(props: Props): boolean
	if (props.variant or "steps") == "steps" then
		for _, s in props.steps or {} do
			if s.status ~= "done" then
				return false
			end
		end
		return true
	end
	return props.elapsed_ms ~= nil
end

-- web `formatElapsed`: "8s", "1m 5s" (at least a second).
function M.format_elapsed(ms: number): string
	-- hz-literal: milliseconds a second, seconds a minute.
	local s = math.max(1, math.floor(ms / 1000 + 0.5))
	if s < 60 then
		return `{s}s`
	end
	return `{s // 60}m {s % 60}s`
end

-- The header's text.
function M.label(props: Props): string
	if not M.is_settled(props) then
		return "Thinking…"
	end
	return if props.elapsed_ms then `Thought for {M.format_elapsed(props.elapsed_ms)}` else "Thought"
end

-- Whether the body shows: open, or reasoning (clamped while collapsed).
function M.shows_body(variant: Variant, collapsed: boolean): boolean
	return not collapsed or variant == "reasoning"
end

local BASE = { size = "$horizon.text.base.size", line = "$horizon.text.base.line" }

local function label_text(text: string, color: string, weight: string?): Node
	return control.text {
		text,
		literal = true,
		wrap = true,
		font = "$horizon.font.sans",
		text_size = BASE.size,
		line_height = BASE.line,
		weight = weight,
		color = color,
	}
end

-- hz-literal: the header's icons (web `size-4`), the sparkle's turn (web
-- `hz-animate-spin [animation-duration:3s]`), a step's mark slot (`size-4`),
-- spinner (`size={14}`) and pending dot (`size-1.5`): literals there too.
local ICON = 16
local TURN_MS = 3000
local SPINNER = 14
local DOT = 6
local HALF_TURN = 180

local function header(props: Props, collapsed: any, settled: boolean, still: boolean): Node
	local motion = control.motion("horizon.duration.1", "horizon.ease.out")
	local turn = if motion
		then ui.tween(collapsed, { from = HALF_TURN, to = 0, duration = motion.duration, ease = motion.ease })
		else function(): number
			return if collapsed:get() then 0 else HALF_TURN
		end
	local spin = if settled or still
		then nil
		else ui.loop { from = 0, to = 360, duration = TURN_MS, ease = "linear", yoyo = false } -- hz-literal: a turn
	return ui.button {
		variant = "ghost",
		self = "start",
		h = "$horizon.thought.header",
		px = "$horizon.space.0",
		py = "$horizon.space.0",
		pr = "$horizon.space.6",
		gap = "$horizon.space.6",
		items = "center",
		rounded = "$horizon.radius.control",
		bg = "transparent",
		hover = { bg = "transparent" },
		active = { bg = "transparent" },
		focus = control.ring,
		label = M.label(props),
		expanded = function(): boolean
			return not collapsed:get()
		end,
		on_click = function()
			local now = not collapsed:peek()
			collapsed:set(now)
			if props.on_collapsed_change then
				props.on_collapsed_change(now)
			end
		end,
		icons.svg("spark", { size = ICON, tint = "$horizon.color.ai_2", rotate = spin }),
		control.text {
			M.label(props),
			literal = true,
			font = "$horizon.font.sans",
			text_size = BASE.size,
			line_height = BASE.line,
			weight = "$horizon.weight.medium",
			-- (Still thinking: the web's `hz-ai-shimmer`, at rest; Gaps.md.)
			color = if settled then "$horizon.color.fg_muted" else "$horizon.depth.shimmer",
		},
		icons.svg("chevronDown", { size = ICON, tint = "$horizon.color.fg_subtle", rotate = turn }),
	}
end

-- A step's mark in its 16 slot: the AI spinner, the success check, a dot.
local function mark(status: Status): Node
	local inner = if status == "active"
		then HzSpinner { size = SPINNER, tone = "ai" }
		elseif status == "done" then icons.svg("check", { size = ICON, tint = "$horizon.color.success" })
		else ui.div { w = DOT, h = DOT, rounded = "$radius.full", bg = "$horizon.color.fg_subtle" }
	return ui.row {
		w = ICON,
		h = ICON,
		shrink = 0,
		items = "center",
		justify = "center",
		aria_hidden = true,
		inner,
	}
end

-- web: `ml-1.5 border-l border-hz-line-strong pl-4`, steps 10 apart; a 16
-- slot 8 before the label and its detail.
local function steps(list: { Step }): Node
	local rows: { Node } = {}
	for _, s in list do
		table.insert(
			rows,
			ui.row {
				items = "start",
				gap = "$horizon.space.8",
				label = `{SPOKEN[s.status]}: {s.label}`,
				mark(s.status),
				ui.column {
					grow = 1,
					min_w = 0,
					label_text(
						s.label,
						if s.status == "active"
							then "$horizon.depth.shimmer"
							elseif s.status == "done" then "$horizon.color.fg"
							else "$horizon.color.fg_muted"
					),
					if s.detail
						then control.text {
							s.detail,
							literal = true,
							wrap = true,
							font = "$horizon.font.sans",
							text_size = "$horizon.text.sm.size",
							line_height = "$horizon.text.sm.line",
							color = "$horizon.color.fg_muted",
						}
						else nil,
				},
			}
		)
	end
	return ui.column {
		ml = "$horizon.space.6",
		border_sides = { 0, 0, 0, 1 },
		border_color = "$horizon.color.line_strong",
		pl = "$horizon.space.16",
		gap = "$horizon.space.10",
		table.unpack(rows),
	}
end

-- web: md italic muted prose, four lines at most while collapsed, the
-- caret and the fading tail while it streams.
local function reasoning(text: string, collapsed: any, typing: boolean): Node
	local style = {
		size = "$horizon.text.md.size",
		line = "$horizon.text.md.line",
		color = "$horizon.color.fg_muted",
		italic = true,
	}
	-- hz-literal: the collapsed clamp (web `line-clamp-4`), a count of lines.
	local clamp = 4
	local opts = { tail = typing, caret = if typing then text == "" else nil }
	local clamped = table.clone(opts)
	clamped.lines = clamp
	return ui.show(collapsed, markdown.prose(text, style, clamped), markdown.prose(text, style, opts))
end

-- A source pill (web `SourceChip`): 24 tall, at most 224 wide, hover_2, the
-- glyph and the title (sm) 6 apart; a link when its URL is safe.
function M.source_chip(title: string, url: string?, lead: Node, px: string): Node
	local link = url and markdown.is_safe_url(url)
	return ui.row {
		h = "$horizon.chat.chip",
		max_w = "$horizon.chat.chip_max",
		px = px,
		gap = "$horizon.space.6",
		items = "center",
		rounded = "$radius.full",
		bg = "$horizon.color.hover_2",
		hover = if link then { bg = "$horizon.color.hover" } else nil,
		lead,
		control.rich {
			min_w = 0,
			truncate = true,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			color = "$horizon.color.fg",
			if link
				then ui.span { title, literal = true, href = url, hover = { underline = false } }
				else ui.span { title, literal = true },
		},
	}
end

-- hz-literal: a source's glyph (web `size-3.5`), a literal there too.
local GLOBE = 14

local function search(list: { Source }): Node
	local chips: { Node } = {}
	for _, s in list do
		table.insert(
			chips,
			M.source_chip(
				s.title,
				s.url,
				icons.svg(s.icon or "globe", { size = GLOBE, tint = "$horizon.color.fg_subtle" }),
				"$horizon.space.10"
			)
		)
	end
	return ui.column {
		gap = "$horizon.space.8",
		control.text {
			`{#list} {if #list == 1 then "source" else "sources"}`,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			color = "$horizon.color.fg_muted",
		},
		ui.row { flex_wrap = true, gap = "$horizon.space.6", table.unpack(chips) },
	}
end

-- web: a code box on the inset well (card radius, 12 × 8), Kotlin colours,
-- mono sm on 20-point lines, the caret after the last line while it types.
local function coding(code: string, typing: boolean): Node
	local lines = syntax.highlight(code, "kotlin")
	local rows: { Node } = {}
	for i, line in lines do
		local props: { [any]: any } = {
			literal = true,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.code.line",
			color = "$horizon.color.fg",
		}
		for _, t in line.tokens do
			table.insert(props, ui.span { t.text, literal = true, color = syntax.COLOR[t.kind or "plain"] })
		end
		if #line.tokens == 0 then
			table.insert(props, ui.span { " ", literal = true })
		end
		local last = i == #lines
		table.insert(
			rows,
			ui.row {
				h = "$horizon.code.line",
				items = "center",
				control.rich(props),
				if last and typing then HzCaret { idle = code == "", text = "sm" } else nil,
			}
		)
	end
	return ui.column {
		w_full = true,
		px = "$horizon.space.12",
		py = "$horizon.space.8",
		bg = "$horizon.color.inset",
		rounded = "$horizon.radius.card",
		overflow = "hidden",
		ui.scroll_x { ui.column { table.unpack(rows) } },
	}
end

local HzThoughtTrace = ui.component(function(props: Props): Node
	local variant: Variant = props.variant or "steps"
	local collapsed = control.binding(props.collapsed, props.default_collapsed == true)
	local settled = M.is_settled(props)
	local still = ui.use_context("horizon.static", false) or ui.prefers.reduced_motion:peek()
	local textual = variant == "reasoning" or variant == "coding"
	local typing = textual and not settled
	local body: Node
	if variant == "steps" then
		body = steps(props.steps or {})
	elseif variant == "reasoning" then
		body = reasoning(props.reasoning or "", collapsed, typing)
	elseif variant == "search" then
		body = search(props.sources or {})
	else
		body = coding(props.code or "", typing)
	end
	return ui.column {
		w_full = true,
		gap = "$horizon.space.8",
		header(props, collapsed, settled, still),
		ui.show(function(): boolean
			return M.shows_body(variant, collapsed:get())
		end, ui.column {
			w_full = true,
			pl = if variant == "steps" then nil else "$horizon.space.6",
			body,
		}),
	}
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzThoughtTrace(props)
	end,
})
