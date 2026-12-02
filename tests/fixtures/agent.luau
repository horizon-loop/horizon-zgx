-- The chat and agent components (CONTRACT.md: HzChatThread, HzChatMessage,
-- HzMarkdown, HzStreamedAnswer, HzThoughtTrace, HzToolRun, HzPermissionPrompt,
-- HzAgentStatus, HzContextMeter, HzTokenUsage, HzPlanChecklist) with ids on
-- what tests/agent.test.luau drives, and the pure rules' answers as states
-- (the Markdown parser, the number formats).

local horizon = require("@horizon")
horizon.HzTheme.setup()
local markdown = require("@horizon/markdown")
local context_meter = require("@horizon/context_meter")
local token_usage = require("@horizon/token_usage")
local thought_trace = require("@horizon/thought_trace")
local tool_run = require("@horizon/tool_run")
local agent_status = require("@horizon/agent_status")

-- ---- The parser's answers.
local DEMO = table.concat({
	"I moved the rate handling in **InvoiceService.kt** onto `RateTable`.",
	"",
	"### What changed",
	"",
	"- Removed the inline rate map",
	"- `post()` calls `rateTable.lookup(currency)`",
	"",
	"```kt",
	"fun post() = 1",
	"```",
	"",
	"| File | Change |",
	"|---|:---:|",
	"| InvoiceService.kt | use RateTable |",
	"| a \\| b | `x | y` |",
	"",
	"> quoted",
	"> on",
	"1. one",
	"2) two",
}, "\n")
local kinds = {}
for _, b in markdown.blocks(DEMO) do
	table.insert(kinds, b.kind)
end
ui.state("md_kinds", table.concat(kinds, " "))
local blocks = markdown.blocks(DEMO)
ui.state("md_lang", markdown.language(blocks[4].lang :: string))
ui.state("md_cells", table.concat((blocks[5].rows :: any)[2], "/"))
ui.state("md_align", table.concat(blocks[5].align :: any, " "))
ui.state("md_quote", blocks[6].text)

local function describe(spans: { markdown.Span }): string
	local out = {}
	for _, s in spans do
		if s.children then
			table.insert(out, `{s.kind}({describe(s.children)})`)
		elseif s.kind == "link" then
			table.insert(out, `link({s.text}->{s.url})`)
		else
			table.insert(out, `{s.kind}:{s.text}`)
		end
	end
	return table.concat(out, " ")
end
ui.state("md_spans", describe(markdown.spans("a **b *c* d** `e` *f* [g](https://x.y/(z)) [h](javascript:alert(1))")))
ui.state("md_strong_em", describe(markdown.spans("***both***")))
ui.state(
	"md_safe",
	table.concat({
		tostring(markdown.is_safe_url("https://a.b")),
		tostring(markdown.is_safe_url("mailto:x@y.z")),
		tostring(markdown.is_safe_url("/docs")),
		tostring(markdown.is_safe_url(" JavaScript:alert(1)")),
		tostring(markdown.is_safe_url("//evil.com")),
		tostring(markdown.is_safe_url("data:text/html,x")),
	}, " ")
)
ui.state("md_dangling", {
	markdown.hide_dangling("Some **bold"),
	markdown.hide_dangling("a `co"),
	markdown.hide_dangling("- item *it"),
	markdown.hide_dangling("```\nx **y"),
	markdown.hide_dangling("done **b** and *i*"),
})

-- ---- The number formats.
ui.state("tokens_fmt", {
	context_meter.format_tokens(840),
	context_meter.format_tokens(1200),
	context_meter.format_tokens(84200),
	context_meter.format_tokens(200000),
	context_meter.format_tokens(1240000),
})
ui.state("money_fmt", { token_usage.money(18.42, "USD"), token_usage.money(1240, "USD"), token_usage.money(3, "XYZ") })
ui.state("budget_fmt", { token_usage.budget_caption(18.42, 50, "USD") })
ui.state("elapsed_fmt", { thought_trace.format_elapsed(8000), thought_trace.format_elapsed(65000), agent_status.elapsed(84000) })
ui.state("duration_fmt", { tool_run.format_duration(340), tool_run.format_duration(4200) })

-- ---- Live pieces.
local reply = ui.state("reply", "")
local live = ui.state("live", true)
local decisions = ui.state("decisions", "")
local toggled = ui.state("toggled", "")
local suggested = ui.state("suggested", "")
local retried = ui.state("retried", "")
local messages = ui.state("messages", {
	{ id = "m1", role = "user", content = "Refactor InvoiceService.", created_at = "10:42" },
	{
		id = "m2",
		role = "assistant",
		content = "Done. `post()` fails fast.",
		model = "Apollo Deep",
		thinking = { steps = { { id = "read", label = "Reading InvoiceService.kt", status = "done" } }, elapsed_ms = 8000 },
		tool_calls = {
			{ id = "t1", tool = "read_file", title = "Read InvoiceService.kt", status = "success", duration_ms = 120 },
		},
	},
})

-- The permission prompt's key rules.
local prompt = require("@horizon/permission_prompt")
ui.state("key_rules", {
	tostring(prompt.key_action("Escape", {}, "other", false)),
	tostring(prompt.key_action("Escape", {}, "note", true)),
	tostring(prompt.key_action("Enter", { cmd = true }, "other", false)),
	tostring(prompt.key_action("Enter", { cmd = true }, "note", true)),
	tostring(prompt.key_action("Enter", {}, "other", false)),
	tostring(prompt.key_action("Enter", {}, "button", false)),
	tostring(prompt.key_action("Enter", { shift = true }, "other", false)),
})

local function boxed(id: string, w: number, child: Node): Node
	return ui.column { id = id, w = w, child }
end

-- Two columns, so every part shows in the test window (1200 × 900).
local left = ui.column {
	w = 560,
	gap = "$horizon.space.12",
	items = "start",
	boxed(
		"answer",
		520,
		horizon.HzStreamedAnswer {
			content = reply,
			streaming = live,
			sources = { { id = "1", title = "RateTable.kt", url = "https://example.com/rate" } },
			follow_ups = { "Add a test" },
		}
	),
	boxed(
		"trace",
		520,
		horizon.HzThoughtTrace {
			steps = {
				{ id = "read", label = "Reading InvoiceService.kt", status = "done" },
				{ id = "plan", label = "Planning the edit", status = "done", detail = "Two call sites" },
			},
			elapsed_ms = 8000,
		}
	),
	boxed(
		"tools",
		520,
		tool_run.HzToolRunGroup {
			calls = {
				{
					id = "t1",
					tool = "bash",
					title = "Run tests",
					status = "error",
					duration_ms = 4200,
					args = { { key = "cmd", value = "./build test" }, { key = "retries", value = 2 } },
					error = "1 test failed",
				},
				{ id = "t2", tool = "read_file", title = "Read RateTable.kt", status = "success", duration_ms = 120 },
			},
		}
	),
	boxed(
		"permission",
		520,
		horizon.HzPermissionPrompt {
			action = {
				tool = "bash",
				summary = "Run the InvoiceService tests",
				command = "./build test --only InvoiceServiceTest",
				files = { "billing/InvoiceServiceTest.kt" },
				risk = "medium",
			},
			description = "The run checks the InvoiceService change.",
			on_decision = function(d: string, note: string?)
				decisions:append(d .. (if note then `({note})` else "") .. ";")
			end,
		}
	),
	boxed(
		"plan",
		520,
		horizon.HzPlanChecklist {
			title = "Plan",
			items = {
				{ id = "a", label = "Read the service", status = "done" },
				{ id = "b", label = "Skip the cache", status = "skipped" },
				{ id = "c", label = "Move the rates", status = "pending" },
			},
			on_toggle = function(id: string)
				toggled:set(id)
			end,
		}
	),
	ui.row {
		id = "meters",
		gap = "$horizon.space.12",
		ui.column {
			w = 280,
			horizon.HzContextMeter {
				used = 170000,
				limit = 200000,
				breakdown = { { label = "Files", tokens = 170000, category = 2 } },
			},
		},
		horizon.HzAgentStatus { name = "Apollo", state = "done", elapsed_milliseconds = 84000, model = "apollo-deep" },
	},
	boxed(
		"usage",
		384,
		horizon.HzTokenUsage { input = 1240000, output = 182000, cost = 18.42, period = "Today", budget = 50 }
	),
}

local right = ui.column {
	w = 580,
	gap = "$horizon.space.12",
	ui.column {
		id = "thread",
		w = 580,
		h = 480,
		horizon.HzChatThread {
			messages = messages,
			on_retry = function(id: string)
				retried:set(id)
			end,
		},
	},
	ui.column {
		id = "empty",
		w = 580,
		h = 320,
		horizon.HzChatThread {
			messages = {},
			suggestions = { "Explain this repo" },
			on_suggestion = function(s: string)
				suggested:set(s)
			end,
		},
	},
}

return ui.row { p = "$horizon.space.20", gap = "$horizon.space.12", items = "start", left, right }
