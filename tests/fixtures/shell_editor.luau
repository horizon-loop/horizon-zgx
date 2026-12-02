-- HzCodeEditor and HzTerminal with ids on what tests/shell_editor.test.luau
-- measures: an editor whose breakpoints are the `bps` state (written out
-- sorted as `bp_text`), the caret on line 3; a terminal whose prompt line
-- shows its cwd, and a narrow one whose long line wraps.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local bps = ui.state("bps", { 2 } :: { number })
local bp_text = ui.state("bp_text", "")
ui.effect(function()
	local list = {}
	for _, n in bps:get() do
		table.insert(list, n)
	end
	table.sort(list)
	bp_text:set(table.concat(list, ","))
end)

local CODE = "fun main() {\n    // greet\n    println(\"hi\")\n}"

return ui.column {
	w = 900,
	p = "$horizon.space.20",
	gap = "$horizon.space.12",
	items = "start",
	ui.column {
		id = "editor",
		w = 480,
		h = 160,
		horizon.HzCodeEditor { code = CODE, language = "kotlin", caret_line = 3, breakpoints = bps },
	},
	ui.column {
		id = "terminal",
		w = 480,
		h = 120,
		horizon.HzTerminal {
			cwd = "~/kotlin-service",
			lines = { { text = "./build test", is_prompt = true }, { text = "ok", tone = "success" } },
		},
	},
	ui.column {
		id = "narrow",
		w = 200,
		h = 200,
		horizon.HzTerminal {
			lines = { { text = "a long line of terminal output that cannot fit in two hundred points" } },
		},
	},
}
