-- HzMarkdown: horizon-ui's demo answer, every block (a paragraph with bold
-- and code, a heading, a list, a Kotlin fence, a table, a quote and a
-- link). Web reference: tools/references/stories.tsx `markdown`.

local horizon = require("@horizon")
local demo = require("@self/agent_demo")

return {
	{
		id = "markdown",
		component = "HzMarkdown",
		w = 560,
		h = 600,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column { p = "$horizon.space.16", horizon.HzMarkdown { source = demo.ANSWER } }
		end,
	},
}
