-- The chat and agent components (CONTRACT.md: HzChatThread, HzChatMessage,
-- HzMarkdown, HzStreamedAnswer, HzThoughtTrace, HzToolRun,
-- HzPermissionPrompt, HzAgentStatus, HzContextMeter, HzTokenUsage,
-- HzPlanChecklist): the Markdown parser's rules (the web's, ported), the
-- streaming answer, the trace's and tool runs' disclosure, the permission
-- prompt's keys and decisions, the thread's turns, and the number formats.

local FIXTURE = "tests/fixtures/agent.luau"

local function joined(list: { string }): string
	return table.concat(list, "|")
end

test("the Markdown parser breaks the web's blocks", function()
	local app = mount(FIXTURE)
	expect(app:error()).to_be_nil()
	expect(app:state("md_kinds")).to_be("p h ul code table quote ol")
	expect(app:state("md_lang")).to_be("kotlin")
	-- `\|` is a pipe; a pipe inside a code span splits nothing.
	expect(app:state("md_cells")).to_be("a | b/`x | y`")
	expect(app:state("md_align")).to_be("left center")
	expect(app:state("md_quote")).to_be("quoted on")
end)

test("inline Markdown: strong, emphasis, code, and only safe links", function()
	local app = mount(FIXTURE)
	expect(app:state("md_spans")).to_be(
		"text:a  strong(text:b  em(text:c) text: d) text:  code:e text:  em(text:f) text:  link(g->https://x.y/(z)) text:  text:h"
	)
	expect(app:state("md_strong_em")).to_be("strong(em(text:both))")
	expect(app:state("md_safe")).to_be("true true true false false false")
end)

test("while streaming, an unclosed opener on the last line is hidden", function()
	local app = mount(FIXTURE)
	expect(joined(app:state("md_dangling"))).to_be(
		joined({ "Some bold", "a co", "- item it", "```\nx **y", "done **b** and *i*" })
	)
end)

test("a streamed answer grows as its text arrives, and shows its sources once done", function()
	local app = mount(FIXTURE)
	expect(app:has('#answer >> "RateTable.kt"')).to_be(false)
	app:set_state("reply", "First **block**.")
	app:frames(2)
	expect(app:has('#answer >> "First block."')).to_be(true)
	app:set_state("reply", "First **block**.\n\n- one\n- two")
	app:frames(2)
	expect(app:has('#answer >> "First block."')).to_be(true)
	expect(app:has('#answer >> "two"')).to_be(true)
	-- A chunk builds only the block it lands in: the paragraph before it
	-- keeps its node.
	local function node(text: string): string?
		return string.match(app:tree("#answer"), `@(%d+) [^\n]*"{text}"`)
	end
	local before = node("First block.")
	expect(before ~= nil).to_be(true)
	app:set_state("reply", "First **block**.\n\n- one\n- two\n- three")
	app:frames(2)
	expect(app:has('#answer >> "three"')).to_be(true)
	expect(node("First block.")).to_be(before)
	expect(app:has('#answer >> "RateTable.kt"')).to_be(false)
	app:set_state("live", false)
	app:frames(2)
	expect(app:has('#answer >> "RateTable.kt"')).to_be(true)
	expect(app:has('#answer >> role:button "Add a test"')).to_be(true)
end)

test("a thought trace reads its time and collapses from its header", function()
	local app = mount(FIXTURE)
	expect(app:has('#trace >> role:button "Thought for 8s"')).to_be(true)
	expect(app:has('#trace >> "Planning the edit"')).to_be(true)
	app:click('#trace >> role:button "Thought for 8s"')
	app:frames(2)
	expect(app:has('#trace >> "Planning the edit"')).to_be(false)
	app:click('#trace >> role:button "Thought for 8s"')
	app:frames(2)
	expect(app:has('#trace >> "Two call sites"')).to_be(true)
end)

test("a tool group opens to its runs, and a run to its arguments and error", function()
	local app = mount(FIXTURE)
	expect(app:has('#tools >> "1 failed"')).to_be(true)
	expect(app:has('#tools >> "Run tests"')).to_be(false)
	app:click('#tools >> role:button "Used 2 tools"')
	app:frames(2)
	expect(app:has('#tools >> "Run tests"')).to_be(true)
	expect(app:has('#tools >> "4.2s"')).to_be(true)
	app:click('#tools >> role:button "Run tests, Failed"')
	app:frames(2)
	expect(app:has('#tools >> "ARGS"')).to_be(true)
	expect(app:has('#tools >> "./build test"')).to_be(true)
	-- A value that is no string shows as JSON.
	expect(app:has('#tools >> "2"')).to_be(true)
	expect(app:has('#tools >> "1 test failed"')).to_be(true)
end)

test("a permission prompt allows once, and collapses to its receipt", function()
	local app = mount(FIXTURE)
	app:click('#permission >> role:button "Allow once"')
	app:frames(2)
	expect(app:state("decisions")).to_be("allow-once;")
	expect(app:has('#permission >> "Allowed once"')).to_be(true)
	expect(app:has('#permission >> role:button "Deny"')).to_be(false)
end)

test("Deny opens the note, and Send denies with it", function()
	local app = mount(FIXTURE)
	app:click('#permission >> role:button "Deny"')
	app:frames(2)
	app:type('#permission >> role:textbox', "Run only the fast suite")
	app:click('#permission >> role:button "Send"')
	app:frames(2)
	expect(app:state("decisions")).to_be("deny(Run only the fast suite);")
	expect(app:has('#permission >> "Denied"')).to_be(true)
end)

test("the prompt's keys: Escape opens the note, Return in it denies; Cmd-Return always allows", function()
	local app = mount(FIXTURE)
	app:click('#permission >> role:heading "Apollo wants to run a command"')
	app:key("Escape")
	app:frames(2)
	expect(app:has('#permission >> role:textbox')).to_be(true)
	app:type('#permission >> role:textbox', "no")
	app:key("Enter")
	app:frames(2)
	expect(app:state("decisions")).to_be("deny(no);")
end)

test("the prompt's key rules (desktop HzPermissionPromptLogic)", function()
	local app = mount(FIXTURE)
	-- Escape and Cmd-Return from the prompt and from the note; Return on the
	-- prompt, on a button (its own), and with Shift (nothing).
	expect(joined(app:state("key_rules"))).to_be(
		"start_deny|submit_deny|allow-always|submit_deny|allow-once|nil|nil"
	)
end)

test("a plan counts what is resolved and reports a toggled step", function()
	local app = mount(FIXTURE)
	expect(app:has('#plan >> "2 of 3"')).to_be(true)
	app:click('#plan >> role:button "Pending: Move the rates"')
	expect(app:state("toggled")).to_be("c")
end)

test("the meters and the usage card format their numbers as the web does", function()
	local app = mount(FIXTURE)
	expect(joined(app:state("tokens_fmt"))).to_be("840|1.2k|84.2k|200k|1.24M")
	expect(joined(app:state("money_fmt"))).to_be("$18.42|$1,240.00|XYZ 3.00")
	expect(joined(app:state("budget_fmt"))).to_be("Budget $50.00|37%")
	expect(joined(app:state("elapsed_fmt"))).to_be("8s|1m 5s|01:24")
	expect(joined(app:state("duration_fmt"))).to_be("340ms|4.2s")
	-- 85% of the context: the figure warns.
	expect(app:has('#meters >> "170k / 200k tokens"')).to_be(true)
	expect(app:has('#usage >> "Budget $50.00"')).to_be(true)
	expect(app:has('#usage >> "—"')).to_be(true)
end)

test("a thread shows its turns, follows a pushed one, and passes a retry its id", function()
	local app = mount(FIXTURE)
	expect(app:has('#thread >> "Refactor InvoiceService."')).to_be(true)
	expect(app:has('#thread >> role:button "Thought for 8s"')).to_be(true)
	local messages = app:state("messages")
	local more = table.clone(messages)
	table.insert(more, { id = "m3", role = "assistant", content = "Second answer.", error = "Rate limited" })
	app:set_state("messages", more)
	app:frames(2)
	expect(app:has('#thread >> "Second answer."')).to_be(true)
	expect(app:has('#thread >> "Apollo could not finish"')).to_be(true)
	app:click('#thread >> role:button "Retry"')
	expect(app:state("retried")).to_be("m3")
end)

test("an empty thread offers its suggestions", function()
	local app = mount(FIXTURE)
	expect(app:has('#empty >> "Ask Apollo"')).to_be(true)
	app:click('#empty >> role:button "Explain this repo"')
	expect(app:state("suggested")).to_be("Explain this repo")
end)
