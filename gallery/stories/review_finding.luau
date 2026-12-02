-- HzReviewFinding: horizon-ui's demo review (a blocker open with its
-- excerpt, reasoning, fix, actions and thread; three more and one resolved
-- below), and the same in a phone's column (the narrow layout), both cut
-- at 900 (the harness window's height). Web references:
-- tools/references/stories.tsx `review-finding`, `review-finding-narrow`.

local horizon = require("@horizon")
local HzReviewFinding = horizon.HzReviewFinding

-- horizon-ui's demo findings (components/ai/fixtures.ts DEMO_FINDINGS).
local RETRY_CODE = [[export async function charge(req: ChargeRequest) {
  for (let attempt = 1; attempt <= 3; attempt++) {
    try {
      return await gateway.post("/charges", req.body, {
        timeout: 4_000,
      });
    } catch (err) {
      if (!isTimeout(err) || attempt === 3) throw err;
    }]]

local function demo(): { any }
	return {
		{
			id = "double-charge",
			severity = "blocker",
			title = "A retry can charge the card twice",
			file = "src/payments/retry.ts",
			line = 43,
			end_line = 45,
			reviewer = "Reviewer",
			category = "correctness",
			code = RETRY_CODE,
			code_start = 40,
			reasoning = "The loop retries `gateway.post` after a timeout without an idempotency key. If the gateway took the first charge but its reply timed out, attempt 2 charges the card again. Make one key per charge, outside the loop, and send it on every attempt.",
			fix = {
				" export async function charge(req: ChargeRequest) {",
				"+  const key = req.idempotencyKey ?? randomUUID();",
				"   for (let attempt = 1; attempt <= 3; attempt++) {",
				"     try {",
				'       return await gateway.post("/charges", req.body, {',
				"-        timeout: 4_000,",
				'+        timeout: 4_000, headers: { "Idempotency-Key": key },',
				"       });",
			},
			replies = {
				{ id = "r1", author = "Dana", meta = "author", text = "Do refunds need the key too?" },
				{
					id = "r2",
					author = "Reviewer",
					agent = true,
					text = "Yes: refunds call the same `post`, so this fix covers them.",
				},
			},
		},
		{
			id = "retry-after",
			severity = "major",
			title = "Backoff ignores the gateway's Retry-After header",
			file = "src/payments/retry.ts",
			line = 52,
			reviewer = "Reviewer",
			category = "correctness",
			code_start = 50,
			code = "function delay(attempt: number) {\n  return 500 * 2 ** (attempt - 1);\n}",
			reasoning = "A 429 from the gateway says how long to wait in `Retry-After`. The fixed schedule retries sooner and gets throttled again.",
		},
		{
			id = "max-attempts",
			severity = "minor",
			title = "Max attempts 3 is written twice, on lines 41 and 47",
			file = "src/payments/retry.ts",
			line = 41,
			reviewer = "Reviewer",
			category = "maintainability",
			code = RETRY_CODE,
			code_start = 40,
			reasoning = "Name it once, `MAX_ATTEMPTS`, so the loop and the last-attempt check cannot drift apart.",
		},
		{
			id = "timeout",
			severity = "nit",
			title = "Timeout literal duplicates GATEWAY_TIMEOUT_MS",
			file = "src/payments/retry.ts",
			line = 44,
			reviewer = "Reviewer",
			category = "style",
			code = RETRY_CODE,
			code_start = 40,
			reasoning = "`4_000` is `GATEWAY_TIMEOUT_MS` from `config.ts`; use the constant.",
		},
		{
			id = "catch",
			severity = "minor",
			title = "catch swallows errors that are not Error objects",
			file = "src/payments/retry.ts",
			line = 46,
			reviewer = "Reviewer",
			category = "correctness",
			status = "resolved",
			resolution = "Fixed in 3f2c1a9",
		},
	}
end

local function noop() end

local function review(): Node
	return HzReviewFinding {
		findings = demo(),
		apply_hint = "Apply commits the fix to this branch",
		on_apply_fix = noop,
		on_reply = noop,
		on_dismiss = noop,
		on_reopen = noop,
	}
end

return {
	{
		id = "review-finding",
		component = "HzReviewFinding",
		w = 752,
		h = 900,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column { p = "$horizon.space.16", review() }
		end,
	},
	{
		id = "review-finding-narrow",
		component = "HzReviewFinding",
		w = 390,
		h = 900,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column { p = "$horizon.space.16", review() }
		end,
	},
}
