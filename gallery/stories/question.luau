-- HzQuestion: one answer (horizon-ui's demo question: the recommended row
-- open, Other, Tell me more, the thread and the reply field), several
-- answers, an answered question, the demo in a phone's column (the narrow
-- layout) and Tell me more picked, its field open and Send reading Ask. Web
-- references: tools/references/stories.tsx `question`, `question-multiple`,
-- `question-answered`, `question-narrow`, `question-tell-me-more`.

local horizon = require("@horizon")
local HzQuestion = horizon.HzQuestion

-- horizon-ui's demo question (components/ai/fixtures.ts DEMO_QUESTION).
local function demo(): { [string]: any }
	return {
		title = "Which retry policy should the payment client use?",
		description = "Recommend exponential backoff: the gateway rate-limits bursts of retries.",
		options = {
			{
				id = "backoff",
				label = "Exponential backoff, 3 tries",
				recommended = true,
				effort = "low",
				detail = "12 lines in `retry.ts`",
				description = "Waits 0.5 s, 1 s, then 2 s; a failed checkout shows its error after at most 3.5 s.",
				pros = { "Stays under the gateway's 10-per-second limit", "Recovers from the usual 1–2 s blips" },
				cons = { "Slowest failure: 3.5 s of spinner", "Needs jitter to avoid synced retries" },
			},
			{
				id = "fixed",
				label = "Fixed 1 s, 5 tries",
				effort = "low",
				description = "Simple and predictable; up to 5 s before the error shows, and bursts hit the rate limit.",
			},
			{
				id = "none",
				label = "Fail fast, no retry",
				effort = "low",
				description = "The error shows at once; on flaky networks about 2 % of checkouts fail.",
			},
		},
		allow_other = true,
		allow_more = true,
		value = { "backoff" },
		thread = {
			{ id = "q1", author = "You", meta = "rev 1", text = "Does backoff keep the checkout spinner up longer?" },
			{
				id = "q2",
				author = "Agent",
				meta = "rev 2",
				agent = true,
				text = "Only when a try fails: the spinner reads “Retrying…” after the first timeout, and the error shows by 3.5 s.",
			},
		},
		on_reply = function() end,
	}
end

local FLAG = {
	{ id = "flag", label = "Behind a flag", description = "Roll out to 5 % first." },
	{ id = "ship", label = "No flag, ship it", description = "One change, no cleanup later." },
}

local function boxed(child: Node): Node
	return ui.column { p = "$horizon.space.16", child }
end

return {
	{
		id = "question",
		component = "HzQuestion",
		w = 752,
		h = 666,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return boxed(HzQuestion(demo()))
		end,
	},
	{
		id = "question-multiple",
		component = "HzQuestion",
		w = 752,
		h = 310,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return boxed(HzQuestion {
				multiple = true,
				title = "Which platforms get the fix first?",
				description = "Recommend web and Android: 80 % of checkouts. Pick any.",
				options = {
					{ id = "web", label = "Web", recommended = true },
					{ id = "android", label = "Android", recommended = true },
					{ id = "ios", label = "iOS" },
					{ id = "desktop", label = "Desktop" },
				},
				value = { "web", "android" },
				on_submit = function() end,
			})
		end,
	},
	{
		id = "question-answered",
		component = "HzQuestion",
		w = 752,
		h = 100,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return boxed(HzQuestion {
				title = "Ship the fix behind a feature flag?",
				options = FLAG,
				value = { "ship" },
				status = "answered",
				thread = { { author = "You", text = "Ship it." } },
			})
		end,
	},
	{
		id = "question-narrow",
		component = "HzQuestion",
		w = 390,
		h = 852,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return boxed(HzQuestion(demo()))
		end,
	},
	{
		id = "question-tell-me-more",
		component = "HzQuestion",
		w = 752,
		h = 320,
		bg = "$horizon.color.canvas",
		build = function(): Node
			-- horizon-ui's story `TellMeMore` (.design-sync/previews/Question.tsx).
			return boxed(HzQuestion {
				title = "Where should notes live?",
				description = "Recommend SQLite: search stays fast past a few thousand notes.",
				options = {
					{ id = "sqlite", label = "SQLite", recommended = true },
					{ id = "json", label = "JSON files" },
				},
				allow_more = true,
				value = { "more" },
				more_text = "How much slower is search with JSON files at 5,000 notes?",
				more_placeholder = "What should the agent explain?",
				on_submit = function() end,
			})
		end,
	},
}
