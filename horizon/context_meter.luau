-- HzContextMeter: context window usage (web: horizon-ui `ContextMeter`,
-- components/ai/ContextMeter.tsx; desktop `HzContextMeter`,
-- Components/AI/HzContextMeter.swift).
--
--   HzContextMeter { used = 84200, limit = 200000, breakdown = {
--       { label = "Files", tokens = 52000, category = 2 }, … } }
--   HzContextMeter { used = used, limit = 200000, compact = true }
--
-- "Context" and "used / limit tokens" (sm; the figure muted, warning from
-- 80%, danger from 95%) over an 8-tall segmented bar by category (1 apart,
-- on the hover_2 track) and a legend (xs: dot, label, subtle count), 8
-- between rows. A breakdown entry is `{ label, tokens, category }`,
-- `category` 1 to 6 (the `cat_*` colours); without `breakdown` the used
-- tokens draw one "Used" segment. `limit` 0 shows the count alone.
--
-- `compact`: a 24-tall pill with a 16 HzProgressRing (stroke 2: ink,
-- warning or danger) and the rounded percentage; hovering it (after
-- `horizon.tooltip.delay`) or focusing it opens the full meter in a card
-- above it (zgx's interactive tooltip: docs/Gaps.md).

local control = require("@self/control")
local hzDepth = require("@self/depth")
local HzProgressRing = require("@self/progress_bar").Ring
local tone = require("@self/tone")

export type Breakdown = { label: string, tokens: number, category: number }
export type Level = "ok" | "warn" | "full"
export type Props = {
	used: number?,
	limit: number?,
	breakdown: { Breakdown }?,
	compact: boolean?,
}

local M = {}

-- web `formatTokens`: 840, 1.2k, 84.2k, 200k, 1.24M.
function M.format_tokens(n: number): string
	-- hz-literal: a thousand and a million, and their decimals (`toFixed`).
	local abs = math.abs(n)
	if abs < 1000 then
		return tostring(math.floor(n + 0.5))
	end
	local function trimmed(v: number, places: number): string
		local s = string.format(`%.{places}f`, v)
		s = string.gsub(s, "0+$", "")
		return (string.gsub(s, "%.$", ""))
	end
	local k = tonumber(string.format("%.1f", n / 1000)) :: number
	if math.abs(k) < 1000 then
		return `{trimmed(k, 1)}k`
	end
	return `{trimmed(n / 1000000, 2)}M`
end

-- web `levelOf`: warning from 80%, danger from 95%.
function M.level(percent: number): Level
	-- hz-literal: the web's thresholds, percentages.
	if percent >= 95 then
		return "full"
	elseif percent >= 80 then
		return "warn"
	end
	return "ok"
end

local LEVEL_TEXT: { [Level]: string } = {
	ok = "$horizon.color.fg_muted",
	warn = "$horizon.color.warning_fg",
	full = "$horizon.color.danger_fg",
}
-- The ring's tone per level (web ContextMeter RING_TONE).
local RING: { [Level]: tone.DesktopTone } = { ok = "neutral", warn = "warning", full = "danger" }
local NOTE: { [Level]: string? } = { ok = nil, warn = "Context is nearly full", full = "Almost out of context" }

-- hz-literal: percent of the limit, as the web computes it.
local PERCENT = 100

function M.percent(used: number, limit: number): number
	return if limit > 0 then used / limit * PERCENT else 0
end

-- "84.2k / 200k tokens", or "84.2k tokens" without a limit.
function M.label(used: number, limit: number): string
	if limit > 0 then
		return `{M.format_tokens(used)} / {M.format_tokens(limit)} tokens`
	end
	return `{M.format_tokens(used)} tokens`
end

local function text(s: string, step: string, color: string, tabular: boolean?): Node
	return ui.text {
		s,
		literal = true,
		tabular = tabular,
		shrink = 0,
		font = "$horizon.font.sans",
		text_size = `$horizon.text.{step}.size`,
		line_height = `$horizon.text.{step}.line`,
		color = color,
	}
end

local function parts_of(props: Props): { Breakdown }
	local used = props.used or 0
	if props.breakdown then
		return props.breakdown
	end
	return if used > 0 then { { label = "Used", tokens = used, category = 1 } } else {}
end

-- The full meter.
function M.full(props: Props): Node
	local used, limit = props.used or 0, props.limit or 0
	local level = M.level(M.percent(used, limit))
	local parts = parts_of(props)
	local scale = if limit > 0 then limit else math.max(used, 1)
	local segments: { Node } = {}
	local legend: { Node } = {}
	for i, p in parts do
		if i > 1 then
			-- web `gap-px`: a 1-point seam.
			table.insert(segments, ui.div { w = 1, shrink = 0 })
		end
		local share = math.min(PERCENT, p.tokens / scale * PERCENT)
		local fill = `$horizon.color.cat_{p.category}`
		table.insert(segments, ui.div { w = `{share}%`, h_full = true, shrink = 0, bg = fill })
		table.insert(
			legend,
			ui.row {
				items = "center",
				gap = "$horizon.space.6",
				ui.div { w = "$horizon.context.dot", h = "$horizon.context.dot", rounded = "$radius.full", bg = fill },
				text(p.label, "xs", "$horizon.color.fg_muted"),
				text(M.format_tokens(p.tokens), "xs", "$horizon.color.fg_subtle", true),
			}
		)
	end
	return ui.column {
		w_full = true,
		min_w = 0,
		gap = "$horizon.space.8",
		label = NOTE[level],
		ui.row {
			w_full = true,
			items = "start",
			gap = "$horizon.space.12",
			text("Context", "sm", "$horizon.color.fg_muted"),
			ui.div { grow = 1 },
			text(M.label(used, limit), "sm", LEVEL_TEXT[level], true),
		},
		ui.row {
			w_full = true,
			h = "$horizon.context.bar",
			rounded = "$radius.full",
			overflow = "hidden",
			bg = "$horizon.color.hover_2",
			role = "img",
			label = "Context window",
			table.unpack(segments),
		},
		ui.row {
			w_full = true,
			flex_wrap = true,
			gap_x = "$horizon.space.12",
			gap_y = "$horizon.space.4",
			label = "Breakdown",
			table.unpack(legend),
		},
	}
end

local HzContextMeter = ui.component(function(props: Props): Node
	if not props.compact then
		return M.full(props)
	end
	local used, limit = props.used or 0, props.limit or 0
	local percent = M.percent(used, limit)
	local level = M.level(percent)
	local shown = math.floor(percent + 0.5) -- hz-literal: rounding (web `Math.round`)
	-- The card (web HoverCard: `w-[300px] p-4`, the popover surface, 8 above).
	local card = ui.column(hzDepth("popover", {
		w = "$horizon.context.card",
		p = "$horizon.space.16",
		M.full(props),
	}))
	return ui.row {
		role = "button",
		label = if limit > 0
			then `Context {shown}% used, {M.format_tokens(used)} of {M.format_tokens(limit)} tokens`
			else `Context {M.format_tokens(used)} tokens`,
		h = "$horizon.chat.header",
		px = "$horizon.space.6",
		gap = "$horizon.space.6",
		items = "center",
		rounded = "$radius.full",
		focusable = true,
		focus = control.ring,
		tooltip = card,
		tooltip_interactive = true,
		tooltip_delay = ui.theme.get("horizon.tooltip.delay") :: number,
		tooltip_placement = { side = "top", align = "start", offset = control.points("$horizon.space.8") },
		-- hz-literal: the web's `size={16} stroke={2}`, its centre empty.
		HzProgressRing { value = percent, size = 16, stroke = 2, tone = RING[level], label = "Context used", center = false },
		text(`{shown}%`, "sm", LEVEL_TEXT[level], true),
	}
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzContextMeter(props)
	end,
})
