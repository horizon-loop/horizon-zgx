-- The agent cards with ids on what tests/agent_cards.test.luau drives: a
-- single-answer question (`q_value`, `q_other`, `q_submits`, `q_replies`),
-- a several-answer one (`m_value`), one with its own Send label and Tell me
-- more placeholder (`a_value`, `a_more`), a decision card (`d_value`,
-- `d_confirms`) and a review (`active`, `applied`, `dismissed`, `reopened`,
-- `f_replies`), every binding a state the test reads.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local q_value = ui.state("q_value", {} :: { string })
local q_other = ui.state("q_other", "")
local q_submits = ui.state("q_submits", 0)
local q_sent = ui.state("q_sent", "")
local q_replies = ui.state("q_replies", {} :: { string })
local m_value = ui.state("m_value", { "web" } :: { string })
local a_value = ui.state("a_value", {} :: { string })
local a_more = ui.state("a_more", "")
local d_value = ui.state("d_value", "")
local d_confirms = ui.state("d_confirms", "")
local active = ui.state("active", "a")
local applied = ui.state("applied", "")
local dismissed = ui.state("dismissed", "")
local reopened = ui.state("reopened", "")
local f_replies = ui.state("f_replies", 0)

-- The pure rules, worked out here for the test to read (`rules`).
local agent = require("@horizon/agent_thread")
local question = require("@horizon/question")
local review = require("@horizon/review_finding")
local runs = {}
for _, r in agent.runs("a `b` and `` empty") do
	table.insert(runs, `{if r.code then "code" else "plain"}:{r.text}`)
end
local picks, value = {}, { "web" }
for _, id in { "android", "web", "more", "web" } do
	value = question.logic.picking(id, value, true)
	table.insert(picks, table.concat(value, ","))
end
local lines = {
	question.logic.status_line("open", {}, false),
	question.logic.status_line("open", { "more" }, false),
	question.logic.status_line("open", { "a", "b" }, true),
	question.logic.status_line("open", { "a" }, false),
}
local rows = {}
for _, r in review.logic.fix_rows({ fix = { " x", "-y", "+z", " w" }, fix_start = 5 } :: any) do
	table.insert(rows, `{r.sign or " "}{r.old or ""}/{r.new or ""}`)
end
local same = {}
for i = 1, 4 do
	table.insert(same, { id = tostring(i), file = "src/payments/retry.ts" })
end
ui.state("rules", {
	table.concat(runs, "|"),
	table.concat(picks, "|"),
	table.concat(lines, "|"),
	table.concat(rows, "|"),
	review.logic.others_title(same :: any)
		.. "|"
		.. review.logic.others_title({ { file = "a.ts" }, { file = "b.ts" } } :: any),
})

local OPTIONS = {
	{
		id = "backoff",
		label = "Exponential backoff",
		recommended = true,
		effort = "low",
		description = "Waits 0.5 s, 1 s, then 2 s.",
		pros = { "Stays under the limit" },
		cons = { "Slowest failure" },
	},
	{ id = "fixed", label = "Fixed 1 s", description = "Simple and predictable." },
	{ id = "none", label = "Fail fast" },
}

local FINDINGS = {
	{
		id = "a",
		severity = "blocker",
		title = "A retry can charge the card twice",
		file = "src/payments/retry.ts",
		line = 2,
		end_line = 3,
		code = "one\ntwo\nthree\nfour",
		code_start = 1,
		reasoning = "Make one `key` per charge.",
		fix = { " one", "-two", "+two(key)", " three" },
	},
	{ id = "b", severity = "major", title = "Backoff ignores Retry-After", file = "src/payments/retry.ts", line = 9 },
	{
		id = "c",
		severity = "minor",
		title = "catch swallows errors",
		file = "src/payments/retry.ts",
		line = 12,
		status = "resolved",
		resolution = "Fixed in 3f2c1a9",
	},
}

-- Three columns side by side (the tests make the window wide enough).
return ui.row {
	items = "start",
	gap = "$horizon.space.16",
	p = "$horizon.space.16",
	ui.column {
		w = 720,
		gap = "$horizon.space.16",
		horizon.HzQuestion {
			id = "question",
			title = "Which retry policy?",
			description = "Recommend backoff.",
			options = OPTIONS,
			allow_other = true,
			allow_more = true,
			value = q_value,
			other_text = q_other,
			thread = { { id = "t1", author = "Dana", text = "Longer spinner?" } },
			on_submit = function(value: { string }, other: string?)
				q_submits:set(q_submits:peek() + 1)
				q_sent:set(table.concat(value, ",") .. (if other then `:{other}` else ""))
			end,
			on_reply = function(text: string)
				q_replies:push(text)
			end,
		},
		horizon.HzQuestion {
			id = "multiple",
			title = "Which platforms?",
			multiple = true,
			allow_more = true,
			options = {
				{ id = "web", label = "Web" },
				{ id = "android", label = "Android" },
			},
			value = m_value,
		},
		horizon.HzQuestion {
			id = "asking",
			title = "Where should notes live?",
			allow_more = true,
			options = {
				{ id = "sqlite", label = "SQLite", recommended = true },
				{ id = "json", label = "JSON files" },
			},
			value = a_value,
			more_text = a_more,
			more_placeholder = "What about search?",
			submit_label = "Pick this",
		},
	},
	ui.column {
		w = 720,
		gap = "$horizon.space.16",
		horizon.HzDecisionCard {
			id = "decision",
			title = "How should I fix it?",
			options = {
				{ id = "clock", title = "Inject a fake clock", recommended = true, description = "Removes the race." },
				{ id = "retry", title = "Retry up to 3 times", description = "Hides the race." },
			},
			value = d_value,
			on_confirm = function(id: string)
				d_confirms:set(id)
			end,
		},
		-- A review in a phone's column (358 inside 16s: the narrow layout),
		-- and the three narrow action buttons at their own width.
		ui.column {
			w = 390,
			p = "$horizon.space.16",
			horizon.HzReviewFinding { id = "review-narrow", findings = FINDINGS },
		},
		ui.row {
			id = "tall-buttons",
			gap = "$horizon.space.8",
			horizon.HzButton { title = "Apply fix", variant = "primary", size = "sm", tall = true, icon = "check" },
			horizon.HzButton { title = "Reply", size = "sm", tall = true, icon = "reply" },
			horizon.HzButton { title = "Dismiss", variant = "ghost", size = "sm", tall = true, icon = "x" },
		},
	},
	ui.column {
		w = 720,
		horizon.HzReviewFinding {
			id = "review",
			findings = FINDINGS,
			active = active,
			on_apply_fix = function(id: string)
				applied:set(id)
			end,
			on_dismiss = function(id: string)
				dismissed:set(id)
			end,
			on_reopen = function(id: string)
				reopened:set(id)
			end,
			on_reply = function()
				f_replies:set(f_replies:peek() + 1)
			end,
		},
	},
}
