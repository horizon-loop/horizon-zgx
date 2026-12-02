-- HzStreamedAnswer: an answer still arriving (the caret after its text, the
-- tail fading, an unclosed `**` hidden) over a finished one with its source
-- chips and follow-ups. Web reference: tools/references/stories.tsx
-- `streamed-answer`.

local horizon = require("@horizon")
local demo = require("@self/agent_demo")

return {
	{
		id = "streamed-answer",
		component = "HzStreamedAnswer",
		w = 560,
		h = 248,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.16",
				gap = "$horizon.space.24",
				horizon.HzStreamedAnswer {
					content = "I moved the rate handling onto `RateTable`. A missing rate now **fails",
					streaming = true,
				},
				horizon.HzStreamedAnswer {
					content = "Done: `post()` throws `MissingRateException` when a rate is absent.",
					sources = demo.SOURCES,
					follow_ups = demo.FOLLOW_UPS,
				},
			}
		end,
	},
}
