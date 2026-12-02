-- The composite components with ids on what tests/composite.test.luau
-- drives: a toast stack and buttons that show toasts (`fast` 1 s, `stay`
-- kept until dismissed), a composer counting sends, a sheet (`sheet_open`,
-- `dismissals`) and a locked one, a code block, an action bar, and the
-- tokenizer's round trip (`syntax_ok`).

local horizon = require("@horizon")
horizon.HzTheme.setup()
local syntax = require("@horizon/syntax")

local HzToast = horizon.HzToast
local HzButton = horizon.HzButton

local draft = ui.state("draft", "")
local sends = ui.state("sends", 0)
local sheet_open = ui.state("sheet_open", false)
local locked_open = ui.state("locked_open", false)
local dismissals = ui.state("dismissals", 0)
local acted = ui.state("acted", 0)

-- Every language's tokens joined give back the source.
local SOURCE = 'fun main() { val s = "a\\"b"; /* c */ 0x1F + 2.5e3 } // done\n@Tag class A<B>\n"open'
local ok = true
for _, lang in { "kotlin", "typescript", "tsx", "javascript", "python", "go", "rust", "json", "bash", "diff", "plain" } do
	local parts = {}
	for _, line in syntax.highlight(SOURCE, lang) do
		local text = {}
		for _, t in line.tokens do
			table.insert(text, t.text)
		end
		table.insert(parts, table.concat(text))
	end
	ok = ok and table.concat(parts, "\n") == SOURCE
end
ui.state("syntax_ok", ok)
local kinds = {}
for _, t in syntax.highlight('val n = 42 // x\nfun f() = "s"', "kotlin")[1].tokens do
	if t.kind then
		table.insert(kinds, `{t.text}:{t.kind}`)
	end
end
ui.state("kotlin_kinds", table.concat(kinds, " "))

local function button(id: string, title: string, action: () -> ()): Node
	return ui.row { id = id, HzButton { title = title, action = action } }
end

return ui.column {
	w = 900,
	p = "$horizon.space.20",
	gap = "$horizon.space.12",
	items = "start",
	ui.row {
		gap = "$horizon.space.8",
		button("show-fast", "Fast", function()
			HzToast.show { id = "fast", message = "Saved", duration = 1000 }
		end),
		button("show-default", "Default", function()
			HzToast.show { message = "Pushed 3 commits", tone = "success" }
		end),
		button("show-stay", "Stay", function()
			HzToast.show {
				id = "stay",
				message = "Build failed",
				tone = "danger",
				duration = math.huge,
				action_title = "Open log",
				action = function()
					acted:set(acted:peek() + 1)
				end,
			}
		end),
		button("open-sheet", "Open", function()
			sheet_open:set(true)
		end),
		button("open-locked", "Locked", function()
			locked_open:set(true)
		end),
	},
	ui.column {
		id = "composer",
		w = 480,
		horizon.HzComposer {
			placeholder = "Ask Apollo…",
			text = draft,
			on_send = function()
				sends:set(sends:peek() + 1)
			end,
		},
	},
	ui.column {
		id = "action-bar",
		w = 400,
		horizon.HzActionBar {
			secondary = { title = "Cancel" },
			primary = { title = "Save", variant = "primary" },
		},
	},
	ui.column {
		id = "code",
		w = 480,
		horizon.HzCodeBlock { title = "a.kt", code = "val a = 1", language = "kotlin" },
	},
	-- A diff narrower than its longest line: the text scrolls sideways, the
	-- tints span the body.
	ui.column {
		id = "code-diff",
		w = 240,
		horizon.HzCodeBlock {
			title = "b.kt",
			lines = {
				{ hunk = "@@ -1,2 +1,2 @@" },
				{ text = "val a = 1", kind = "remove" },
				{ text = "val a = listOf(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12)", kind = "add" },
			},
		},
	},
	horizon.HzSheet {
		open = sheet_open,
		title = "Settings",
		on_dismiss = function()
			dismissals:set(dismissals:peek() + 1)
		end,
		ui.text { "Sheet body" },
	},
	horizon.HzSheet {
		open = locked_open,
		title = "Locked",
		side = "bottom",
		is_dismissible = false,
		ui.text { "Locked body" },
	},
	HzToast.Stack {},
}
