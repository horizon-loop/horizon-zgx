-- HzTokenUsage: spend and token totals for a period (web: horizon-ui
-- `TokenUsage`, components/ai/TokenUsage.tsx; desktop `HzTokenUsage`,
-- Components/AI/HzTokenUsage.swift).
--
--   HzTokenUsage { input = 1240000, output = 182000, cached = 640000, cost = 18.42, period = "Today", budget = 50, history = days }
--
-- An HzCard (at most `horizon.usage.width` wide) titled "Token usage" with
-- the period as its description: the cost (caps label over xxl semibold
-- tabular, 4 apart); with a `budget` above 0 the budget row, "Budget $50.00"
-- (sm muted) and the spent percent (sm subtle tabular), over the budget bar
-- (ink, warning from 80%), 6 apart; input / output / cached in three columns
-- 8 apart (caps label over md medium tabular, 2 apart); and a fluid 36-tall
-- neutral trend of `history` when it has two or more days. A missing value
-- shows "—".

local HzCard = require("@self/card")
local HzProgressBar = require("@self/progress_bar")
local HzSparkline = require("@self/sparkline")
local context_meter = require("@self/context_meter")
local control = require("@self/control")

export type Props = {
	input: number?,
	output: number?,
	cached: number?,
	cost: number?,
	currency: string?,
	period: string?,
	history: { number }?,
	budget: number?,
}

local M = {}

M.format_tokens = context_meter.format_tokens

-- The symbols `Intl.NumberFormat("en-US", { style: "currency" })` prints
-- for the common codes; another code prints "CODE 0.00" as the web's
-- fallback does for one it can't format.
local SYMBOL = { USD = "$", EUR = "€", GBP = "£", JPY = "¥", CAD = "CA$", AUD = "A$", INR = "₹", CNY = "CN¥" }
-- hz-literal: currencies without minor units, and the thousands grouping
-- (every 3 digits), counts.
local NO_CENTS = { JPY = true }
local GROUP = 3

local function grouped(whole: string): string
	local out = {}
	local first = #whole % GROUP
	if first > 0 then
		table.insert(out, string.sub(whole, 1, first))
	end
	for i = first + 1, #whole, GROUP do
		table.insert(out, string.sub(whole, i, i + GROUP - 1))
	end
	return table.concat(out, ",")
end

-- `value` in `currency` as the web prints it ("$18.42", "$1,240.00").
function M.money(value: number, currency: string): string
	local code = string.upper(currency)
	local symbol = SYMBOL[code]
	if not symbol then
		return `{currency} {string.format("%.2f", value)}`
	end
	local fixed = string.format(if NO_CENTS[code] then "%.0f" else "%.2f", math.abs(value))
	local whole, cents = string.match(fixed, "^(%d+)(.*)$")
	return `{if value < 0 then "-" else ""}{symbol}{grouped(whole :: string)}{cents}`
end

-- The share of the budget spent; 0 without a budget or a cost.
function M.budget_ratio(cost: number?, budget: number): number
	if budget <= 0 or cost == nil then
		return 0
	end
	return cost / budget
end

-- The budget row (web ProgressBar `label` and value): "Budget $50.00" and
-- the spent share rounded (the cost held within the budget); nil without a
-- budget.
function M.budget_caption(cost: number?, budget: number, currency: string): (string?, string?)
	if budget <= 0 then
		return nil, nil
	end
	local spent = math.clamp(cost or 0, 0, budget)
	-- hz-literal: percent.
	local percent = math.floor(spent / budget * 100 + 0.5)
	return `Budget {M.money(budget, currency)}`, `{percent}%`
end

local function caps(text: string): Node
	return control.text {
		string.upper(text),
		literal = true,
		font = "$horizon.font.mono",
		text_size = "$horizon.text.xs.size",
		line_height = "$horizon.text.xs.line",
		letter_spacing = "$horizon.text.xs.caps",
		weight = "$horizon.weight.caps",
		color = "$horizon.color.fg_subtle",
	}
end

local function figure(text: string, step: string, weight: string): Node
	return control.text {
		text,
		literal = true,
		tabular = true,
		font = "$horizon.font.sans",
		text_size = `$horizon.text.{step}.size`,
		line_height = `$horizon.text.{step}.line`,
		weight = weight,
		color = "$horizon.color.fg",
	}
end

-- hz-literal: the budget bar turns warning from 80% (a ratio).
local WARN = 0.8

local HzTokenUsage = ui.component(function(props: Props): Node
	local currency = props.currency or "USD"
	local budget = props.budget or 0
	local history = props.history or {}
	local parts: { Node } = {}
	table.insert(
		parts,
		ui.column {
			gap = "$horizon.space.4",
			caps("Cost"),
			figure(if props.cost then M.money(props.cost, currency) else "—", "xxl", "$horizon.weight.semibold"),
		}
	)
	local label, percent = M.budget_caption(props.cost, budget, currency)
	if label then
		local warn = M.budget_ratio(props.cost, budget) >= WARN
		table.insert(
			parts,
			ui.column {
				w_full = true,
				gap = "$horizon.space.6",
				ui.row {
					w_full = true,
					items = "baseline",
					gap = "$horizon.space.12",
					control.text {
						label,
						literal = true,
						truncate = true,
						font = "$horizon.font.sans",
						text_size = "$horizon.text.sm.size",
						line_height = "$horizon.text.sm.line",
						color = "$horizon.color.fg_muted",
					},
					ui.div { grow = 1 },
					control.text {
						percent,
						literal = true,
						tabular = true,
						shrink = 0,
						font = "$horizon.font.sans",
						text_size = "$horizon.text.sm.size",
						line_height = "$horizon.text.sm.line",
						color = "$horizon.color.fg_subtle",
					},
				},
				HzProgressBar {
					value = math.clamp(props.cost or 0, 0, budget),
					total = budget,
					tone = if warn then "warning" else "neutral",
					label = label,
				},
			}
		)
	end
	local stats: { Node } = {}
	for _, s in { { "Input", props.input }, { "Output", props.output }, { "Cached", props.cached } } do
		local n = s[2] :: number? -- hz-literal: the pair's second entry, an index
		table.insert(
			stats,
			ui.column {
				min_w = 0,
				gap = "$horizon.space.2",
				caps(s[1] :: string),
				figure(if n then M.format_tokens(n) else "—", "md", "$horizon.weight.medium"),
			}
		)
	end
	-- hz-literal: three columns (web `grid-cols-3`), a count.
	table.insert(parts, ui.div { grid = true, w_full = true, cols = 3, gap = "$horizon.space.8", table.unpack(stats) })
	if #history > 1 then
		table.insert(
			parts,
			HzSparkline {
				data = history,
				width = "fill",
				height = control.points("$horizon.usage.trend"),
				tone = "neutral",
				label = `Token usage over the last {#history} days`,
			}
		)
	end
	return ui.column {
		w_full = true,
		max_w = "$horizon.usage.width",
		HzCard { title = "Token usage", description = props.period, table.unpack(parts) },
	}
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzTokenUsage(props)
	end,
})
