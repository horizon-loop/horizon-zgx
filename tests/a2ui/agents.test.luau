-- HorizonUI's agent components on A2UI surfaces (horizon/a2ui/render/horizon/agents.luau), as
-- views.tsx maps them: props drawn, two-way props written back before their actions fire
-- (PermissionPrompt `decided`, DiffReview hunk `status`, DecisionCard `value`, Question
-- `value`/`status`/`thread`, ReviewFinding finding `status`/`replies`, Blueprint `step`), item
-- actions with their metadata (`itemId`, `nodeId`, `fileIndex`/`hunkId`/`decision`,
-- `findingId`, `text`) (tests/fixtures/a2ui_agents.luau).

local FIXTURE = "tests/fixtures/a2ui_agents.luau"

local function sent_containing(app, needle: string): string?
	for _, text in app:state("sent") do
		if string.find(text, needle, 1, true) then
			return text
		end
	end
	return nil
end

local function shows(app, text: string): boolean
	return app:has(`~"{text}"`)
end

local function open(view: string)
	local app = mount(FIXTURE)
	app:set_state("view", view)
	app:frames(2)
	return app
end

local function expect_shows(app, texts: { string })
	for _, text in texts do
		if not shows(app, text) then
			print(`missing: {text}`)
		end
		expect(shows(app, text)).to_be(true)
	end
end

local function expect_sent(app, name: string, parts: { string }): string
	local text = sent_containing(app, `"name":"{name}"`)
	if text == nil then
		print(`not sent: {name}`)
	end
	expect(text ~= nil).to_be(true)
	for _, part in parts do
		if not string.find(text :: string, part, 1, true) then
			print(`{name} lacks {part}: {text}`)
		end
		expect(text).to_contain(part)
	end
	return text :: string
end

test("a2ui agents: the fixtures resolve without errors", function()
	local app = mount(FIXTURE)
	app:frames(2)
	expect(app:state("errors")).to_be(0)
	expect(sent_containing(app, '"error"')).to_be_nil()
end)

test("a2ui agents: AgentStatus and PermissionPrompt draw their props", function()
	local app = open("approval")
	expect_shows(app, {
		"Apollo",
		"apollo-deep",
		"Waiting for your approval to run the migration",
		"Run the billing migration?",
		"Apply migration 0042_split_invoice_lines to the production database",
	})
end)

test("a2ui agents: a permission decision writes decided and decidedNote, then fires onDecision", function()
	local app = open("approval")
	app:click('#surface >> role:button "Allow once"')
	app:frames(2)
	local model = app:state("models").approval
	expect(model.approval.decision).to_be("allow-once")
	expect(model.approval.note).to_be("")
	expect_sent(app, "approval.decided", { '"decision":"allow-once"', '"requestId":"req-7f3a"' })
	expect(shows(app, "Allowed once")).to_be(true)
end)

test("a2ui agents: Markdown and DiffReview draw; a hunk decision is written, then sent with its item", function()
	local app = open("review")
	expect_shows(app, { "InvoiceTotals", "InvoiceService.kt" })
	-- The hunk's buttons show on hover (web group-hover).
	app:hover('#surface >> "@@ -38,12 +38,9 @@ class InvoiceService"')
	app:click('#surface >> role:button "Accept hunk"[1]')
	app:frames(2)
	local files = app:state("models").review.review.files
	expect(files[1].hunks[1].status).to_be("accepted")
	expect_sent(app, "review.hunkDecided", { '"fileIndex":0', '"hunkId":"h1"', '"decision":"accepted"' })
end)

test("a2ui agents: DiffReview Accept all writes every pending hunk, then fires onAcceptAll", function()
	local app = open("review")
	app:click('#surface >> role:button "Accept all"')
	app:frames(2)
	for _, f in app:state("models").review.review.files do
		for _, h in f.hunks do
			expect(h.status).to_be("accepted")
		end
	end
	expect_sent(app, "review.acceptAll", { '"changeId":"chg-118"' })
	expect(sent_containing(app, "review.hunkDecided")).to_be_nil()
end)

test("a2ui agents: Question writes value, sends replies with their text, and submits answered", function()
	local app = open("retry-policy")
	expect_shows(app, { "Which retry policy should the payment client use?", "Exponential backoff, 3 tries" })
	app:click('#surface >> role:radio "Fixed 1 s, 5 tries"')
	app:frames(2)
	expect(app:state("models")["retry-policy"].answer.value[1]).to_be("fixed")
	app:type('#surface >> role:textbox "Reply to the agent"', "Why 3 tries?")
	app:key("Enter")
	app:frames(2)
	local thread = app:state("models")["retry-policy"].question.thread
	expect(thread[#thread].author).to_be("You")
	expect(thread[#thread].text).to_be("Why 3 tries?")
	expect_sent(app, "retry.replied", { '"text":"Why 3 tries?"' })
	app:click('#surface >> role:button "Send answer"')
	app:frames(2)
	expect(app:state("models")["retry-policy"].answer.status).to_be("answered")
	expect_sent(app, "retry.answered", { '"value":["fixed"]' })
end)

test("a2ui agents: Question Tell me more opens its field, writes moreText two-way and sends it as Ask", function()
	local app = open("retry-policy")
	expect(app:has('#surface >> role:textbox "What should the agent explain?"')).to_be(false)
	app:click('#surface >> role:radio "Tell me more"')
	app:frames(2)
	expect(app:has('#surface >> role:textbox "What should the agent explain?"')).to_be(true)
	expect(app:has('#surface >> role:button "Ask"')).to_be(true)
	app:type('#surface >> role:textbox "What should the agent explain?"', "Why not jitter?")
	app:frames(2)
	expect(app:state("models")["retry-policy"].answer.more).to_be("Why not jitter?")
	app:click('#surface >> role:button "Ask"')
	app:frames(2)
	expect_sent(app, "retry.answered", { '"value":["more"]', '"more":"Why not jitter?"' })
end)

test("a2ui agents: Question submitLabel and morePlaceholder bind; Ask while Tell me more is the pick", function()
	local app = open("ask")
	expect(app:has('#surface >> role:button "Pick this"')).to_be(true)
	app:click('#surface >> role:radio "Tell me more"')
	app:frames(2)
	expect(app:has('#surface >> role:button "Ask"')).to_be(true)
	expect(string.find(app:tree("#surface"), "What about search?", 1, true) ~= nil).to_be(true)
	app:click('#surface >> role:radio "SQLite"')
	app:frames(2)
	expect(app:has('#surface >> role:textbox "What should the agent explain?"')).to_be(false)
	expect(app:has('#surface >> role:button "Pick this"')).to_be(true)
end)

test("a2ui agents: a Question without the new props reads Send answer", function()
	local app = open("plain")
	expect(app:has('#surface >> role:button "Send answer"')).to_be(true)
	expect(app:has('#surface >> role:textbox')).to_be(false)
end)

test("a2ui agents: ReviewFinding writes a finding's status and replies, then sends findingId", function()
	local app = open("review-212")
	expect_shows(app, { "A retry can charge the card twice", "Apply commits the fix to this branch" })
	app:click('#surface >> role:button "Reply"')
	app:frames(2)
	app:type('#surface >> role:textbox "Reply to: A retry can charge the card twice"', "On it")
	app:key("Enter")
	app:frames(2)
	local findings = app:state("models")["review-212"].review.findings
	local replies = findings[1].replies
	expect(replies[#replies].author).to_be("You")
	expect(replies[#replies].text).to_be("On it")
	expect_sent(app, "review.replied", { '"findingId":"double-charge"', '"text":"On it"' })
	app:click('#surface >> role:button "Apply fix"')
	app:frames(2)
	findings = app:state("models")["review-212"].review.findings
	expect(findings[1].status).to_be("applying")
	expect_sent(app, "review.applyFix", { '"findingId":"double-charge"' })
end)

test("a2ui agents: Blueprint steps write the 0-based step; a node click sends nodeId", function()
	local app = open("architecture")
	expect(app:has('#surface >> role:button "Agent: Model"')).to_be(true)
	app:click('#surface >> role:button "Next step"')
	app:frames(2)
	expect(app:state("models").architecture.view.step).to_be(3)
	app:click('#surface >> role:button "Agent: Model"')
	app:frames(2)
	expect_sent(app, "diagram.nodeOpened", { '"nodeId":"model"' })
end)

test("a2ui agents: run summary draws PlanChecklist, ToolRun and TokenUsage", function()
	local app = open("run")
	expect_shows(app, { "Read the billing schema", "Read schema.sql", "This run" })
end)

test("a2ui agents: Markdown, CodeBlock actions and applied, PlanChecklist itemId", function()
	local app = open("misc")
	expect_shows(app, { "bold", "Main.kt", "fun main() {}", "Read the code" })
	app:click('#surface >> role:button "Insert"')
	app:click('#surface >> role:button "Apply"')
	app:frames(2)
	expect_sent(app, "code.insert", {})
	expect_sent(app, "code.apply", {})
	app:set_state("applied", true)
	app:frames(2)
	expect(shows(app, "Applied")).to_be(true)
	expect(app:has('#surface >> role:button "Apply"')).to_be(false)
	app:click('#surface >> role:button "Pending: Fix the bug"')
	app:frames(2)
	expect_sent(app, "plan.toggle", { '"itemId":"s2"' })
end)

test("a2ui agents: DecisionCard writes value, and Confirm sends it", function()
	local app = open("misc")
	app:click('#surface >> role:radio "Option B"')
	app:frames(2)
	expect(app:state("models").misc.choice).to_be("b")
	app:click('#surface >> role:button "Confirm"')
	app:frames(2)
	expect_sent(app, "decision.confirm", { '"choice":"b"' })
end)

test("a2ui agents: WorkflowGraph sends nodeId; InsightCarousel pages", function()
	local app = open("flow")
	-- (HzStat's label is set in caps; `pageSize` 1: one card a page.)
	expect_shows(app, { "Start", "Work", "LATENCY", "Page 1 of 2" })
	app:click("#flow-node-work")
	app:frames(2)
	expect_sent(app, "graph.click", { '"nodeId":"work"' })
	app:click('#surface >> role:button "Next page"')
	app:frames(30)
	expect(shows(app, "ERRORS")).to_be(true)
	expect(shows(app, "LATENCY")).to_be(false)
end)

test("a2ui agents: ToolRun lists its args in the order the agent sent them", function()
	local app = open("flow")
	app:click('#surface >> role:button "Run the suite, Done"')
	app:frames(30)
	local tree = app:tree("#surface")
	local zeta = string.find(tree, '"zeta"', 1, true)
	local alpha = string.find(tree, '"alpha"', 1, true)
	local mid = string.find(tree, '"mid"', 1, true)
	expect(zeta ~= nil and alpha ~= nil and mid ~= nil).to_be(true)
	expect(zeta < alpha and alpha < mid).to_be(true)
	-- A nested object keeps its keys' order too (the web's `JSON.stringify`).
	expect(tree).to_contain('text "{\\"b\\":1,\\"a\\":[true]}"')
	expect(shows(app, "last first")).to_be(true)
end)
