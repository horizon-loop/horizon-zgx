-- HzChatThread: horizon-ui's demo conversation (a user turn with its file,
-- then Apollo's answer after a settled trace and two tool calls), resting
-- at its end; and the empty thread with its suggestions. Web references:
-- tools/references/stories.tsx `chat-thread`, `chat-thread-empty`.

local horizon = require("@horizon")
local demo = require("@self/agent_demo")

return {
	{
		id = "chat-thread",
		component = "HzChatThread",
		w = 640,
		h = 560,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column { w_full = true, h = 560, horizon.HzChatThread { messages = demo.MESSAGES } }
		end,
	},
	{
		id = "chat-thread-empty",
		component = "HzChatThread",
		w = 640,
		h = 360,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				w_full = true,
				h = 360,
				horizon.HzChatThread { messages = {}, suggestions = demo.SUGGESTIONS },
			}
		end,
	},
}
