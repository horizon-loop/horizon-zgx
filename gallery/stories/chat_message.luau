-- HzChatMessage: a user turn with its attachment and time, a system pill,
-- an assistant turn with its header, tool runs and answer, and one that
-- failed (the danger alert with Retry). Web reference:
-- tools/references/stories.tsx `chat-message`.

local horizon = require("@horizon")
local HzChatMessage = horizon.HzChatMessage

local function none() end

return {
	{
		id = "chat-message",
		component = "HzChatMessage",
		w = 560,
		h = 470,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				gap = "$horizon.space.24",
				HzChatMessage {
					message = {
						id = "u",
						role = "user",
						content = "Can you make post() fail fast when a rate is missing?",
						attachments = { { id = "a1", name = "InvoiceService.kt", kind = "kotlin", tokens = 1850 } },
						created_at = "10:42",
					},
				},
				HzChatMessage { message = { id = "s", role = "system", content = "Apollo Deep joined the session" } },
				HzChatMessage {
					message = {
						id = "a",
						role = "assistant",
						model = "Apollo Deep",
						created_at = "10:43",
						tool_calls = {
							{ id = "t1", tool = "read_file", title = "Read InvoiceService.kt", status = "success", duration_ms = 120 },
						},
						content = "Done. `post()` now throws **MissingRateException** instead of falling back to 1.0.",
					},
				},
				HzChatMessage {
					message = {
						id = "e",
						role = "assistant",
						content = "",
						error = "The model is overloaded. Try again in a moment.",
					},
					on_retry = none,
				},
			}
		end,
	},
}
