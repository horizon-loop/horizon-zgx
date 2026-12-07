-- The agent cards (HzQuestion, HzDecisionCard, HzReviewFinding and the
-- thread pieces): picking, opening rows, Other, Tell me more, Send and the
-- answered collapse, replies that show at once, the decision's first pick
-- and Confirm, a finding's Apply fix / Dismiss / Reopen, the other findings
-- and the fix's rows; the pure rules the fixture works out (`rules`).

local FIXTURE = "tests/fixtures/agent_cards.luau"

-- The fixture, in a window that holds its three columns.
local function open(): any
	local app = mount(FIXTURE)
	app:resize(2300, 1700)
	return app
end

test("a single-answer question opens the recommended row and picks by row", function()
	local app = open()
	expect(app:error()).to_be_nil()
	-- Nothing picked: the recommended row is open, its gains and costs show.
	expect(app:has('#question >> "Stays under the limit"')).to_be(true)
	expect(app:text('#question >> role:status')).to_be("Nothing picked yet")
	app:click('#question >> role:radio "Fixed 1 s"')
	expect(app:state("q_value")).to_equal({ "fixed" })
	-- A row with details opens as it is picked; the other closes.
	expect(app:has('#question >> "Stays under the limit"')).to_be(false)
	expect(app:text('#question >> role:status')).to_be("1 picked · not sent yet")
	app:key("ArrowDown")
	expect(app:state("q_value")).to_equal({ "none" })
end)

test("the chevron opens and closes a row alone", function()
	local app = open()
	app:click('#question >> role:button "Hide trade-offs: Exponential backoff"')
	expect(app:has('#question >> "Stays under the limit"')).to_be(false)
	expect(app:state("q_value")).to_equal({})
	app:click('#question >> role:button "Show trade-offs: Exponential backoff"')
	expect(app:has('#question >> "Stays under the limit"')).to_be(true)
end)

test("typing into Other picks it; Send needs its text and answers", function()
	local app = open()
	app:click('#question >> role:radio "Other"')
	expect(app:state("q_value")).to_equal({ "other" })
	app:click('#question >> role:button "Send answer"')
	expect(app:state("q_submits")).to_be(0)
	app:set_state("q_value", {})
	app:type('#question >> role:textbox "Your own answer"', "Ask the gateway")
	expect(app:state("q_value")).to_equal({ "other" })
	expect(app:state("q_other")).to_be("Ask the gateway")
	app:key("Enter")
	expect(app:state("q_submits")).to_be(1)
	expect(app:state("q_sent")).to_be("other:Ask the gateway")
	-- Answered in place: collapsed to its answer, no more replies.
	expect(app:has('#question >> "Answered · 1 reply"')).to_be(true)
	expect(app:has('#question >> "Ask the gateway"')).to_be(true)
	expect(app:has('#question >> role:radio "Fixed 1 s"')).to_be(false)
	app:click('#question >> role:button "Expand question"')
	expect(app:has('#question >> role:radio "Fixed 1 s"')).to_be(true)
	expect(app:has('#question >> role:button "Send answer"')).to_be(false)
end)

test("Cmd-Return sends from anywhere in the question", function()
	local app = open()
	app:click('#question >> role:radio "Fail fast"')
	app:key("cmd+Enter")
	expect(app:state("q_submits")).to_be(1)
	expect(app:state("q_sent")).to_be("none")
end)

test("Tell me more replaces the pick, and several answers toggle", function()
	local app = open()
	app:click('#question >> role:radio "Tell me more"')
	expect(app:state("q_value")).to_equal({ "more" })
	expect(app:text('#question >> role:status')).to_be("Tell me more · not sent yet")
	app:click('#multiple >> role:checkbox "Android"')
	expect(app:state("m_value")).to_equal({ "web", "android" })
	expect(app:text('#multiple >> role:status')).to_be("2 picked")
	app:click('#multiple >> role:checkbox "Web"')
	expect(app:state("m_value")).to_equal({ "android" })
	app:click('#multiple >> role:radio "Tell me more"')
	expect(app:state("m_value")).to_equal({ "more" })
	app:click('#multiple >> role:checkbox "Web"')
	expect(app:state("m_value")).to_equal({ "web" })
end)

test("Tell me more opens its field, typing writes the text, and Send reads Ask", function()
	local app = open()
	-- Without the new props: no field, Send answer.
	expect(app:has('#question >> role:textbox "What should the agent explain?"')).to_be(false)
	expect(app:has('#question >> role:button "Send answer"')).to_be(true)
	app:click('#question >> role:radio "Tell me more"')
	expect(app:has('#question >> role:textbox "What should the agent explain?"')).to_be(true)
	expect(app:has('#question >> role:button "Ask"')).to_be(true)
	expect(app:has('#question >> role:button "Send answer"')).to_be(false)
	-- Another pick closes the field and Send reads its label again.
	app:click('#question >> role:radio "Fixed 1 s"')
	expect(app:has('#question >> role:textbox "What should the agent explain?"')).to_be(false)
	expect(app:has('#question >> role:button "Send answer"')).to_be(true)
end)

test("a question's own Send label and Tell me more text", function()
	local app = open()
	expect(app:has('#asking >> role:button "Pick this"')).to_be(true)
	app:click('#asking >> role:radio "Tell me more"')
	expect(app:has('#asking >> role:button "Ask"')).to_be(true)
	expect(app:has('#asking >> role:button "Pick this"')).to_be(false)
	expect(string.find(app:tree("#asking"), "What about search?", 1, true) ~= nil).to_be(true)
	app:type('#asking >> role:textbox "What should the agent explain?"', "How slow is JSON?")
	expect(app:state("a_more")).to_be("How slow is JSON?")
	expect(app:state("a_value")).to_equal({ "more" })
	app:click('#asking >> role:radio "JSON files"')
	expect(app:has('#asking >> role:textbox "What should the agent explain?"')).to_be(false)
	expect(app:has('#asking >> role:button "Pick this"')).to_be(true)
end)

test("a reply shows at once and the field clears", function()
	local app = open()
	expect(app:count('#question >> .hz-reply')).to_be(1)
	app:type('#question >> role:textbox "Reply to the agent"', "Why 3 tries?")
	app:key("Enter")
	expect(app:state("q_replies")).to_equal({ "Why 3 tries?" })
	expect(app:count('#question >> .hz-reply')).to_be(2)
	expect(app:has('#question >> "Why 3 tries?"')).to_be(true)
	expect(app:text('#question >> role:textbox "Reply to the agent"')).to_be("")
end)

test("a decision starts on the recommended option, open, and confirms the pick", function()
	local app = open()
	expect(app:state("d_value")).to_be("")
	expect(app:has('#decision >> "Your pick"')).to_be(false)
	app:click('#decision >> role:radio "Retry up to 3 times"')
	expect(app:state("d_value")).to_be("retry")
	expect(app:has('#decision >> "Your pick"')).to_be(true)
	expect(app:has('#decision >> "Hides the race."')).to_be(true)
	app:key("ArrowUp")
	expect(app:state("d_value")).to_be("clock")
	app:click('#decision >> role:button "Confirm"')
	expect(app:state("d_confirms")).to_be("clock")
end)

test("a finding applies its fix, settles, and reopens", function()
	local app = open()
	expect(app:has('#review >> "A retry can charge the card twice"')).to_be(true)
	expect(app:has('#review >> "2 more findings in retry.ts"')).to_be(true)
	expect(app:has('#review >> "1 resolved"')).to_be(true)
	app:click('#review >> role:button "Apply fix"')
	expect(app:state("applied")).to_be("a")
	expect(app:has('#review >> role:button "Reopen: A retry can charge the card twice"')).to_be(true)
	app:click('#review >> role:button "Reopen: A retry can charge the card twice"')
	expect(app:state("reopened")).to_be("a")
	expect(app:has('#review >> role:button "Apply fix"')).to_be(true)
end)

test("Dismiss settles a finding; another opens from the list", function()
	local app = open()
	app:click('#review >> role:button "Dismiss"')
	expect(app:state("dismissed")).to_be("a")
	expect(app:has('#review >> "Dismissed"')).to_be(true)
	app:click('#review >> role:button "Major: Backoff ignores Retry-After, retry.ts:9"')
	expect(app:state("active")).to_be("b")
	expect(app:has('#review >> role:heading "Backoff ignores Retry-After"')).to_be(true)
	expect(app:has('#review >> "2 more findings in retry.ts"')).to_be(true)
	expect(app:has('#review >> "2 resolved"')).to_be(true)
end)

test("Reply opens the reply field; a reply shows; Escape closes it", function()
	local app = open()
	expect(app:has('#review >> role:textbox')).to_be(false)
	app:click('#review >> role:button "Reply"')
	app:type('#review >> role:textbox "Reply to: A retry can charge the card twice"', "On it")
	app:key("Enter")
	expect(app:state("f_replies")).to_be(1)
	expect(app:count('#review >> .hz-reply')).to_be(1)
	app:key("Escape")
	expect(app:has('#review >> role:textbox')).to_be(false)
end)

test("the fix is numbered on both sides and copies the fixed code", function()
	local app = open()
	expect(app:has('#review >> "+1 −1"')).to_be(true)
	expect(app:has('#review >> "lines 1–4"')).to_be(true)
	app:click('#review >> role:button "Copy fix"')
	expect(app:clipboard()).to_be("one\ntwo(key)\nthree")
	expect(app:has('#review >> role:button "Copied"')).to_be(true)
end)

test("the rules: inline code, picking, the status line, fix rows", function()
	local app = open()
	expect(app:state("rules")).to_equal({
		"plain:a |code:b|plain: and `` empty",
		"web,android|android|more|web",
		"Nothing picked yet|Tell me more · not sent yet|2 picked|1 picked · not sent yet",
		" 5/5|-6/|+/6| 7/7",
		"4 more findings in retry.ts|2 more findings",
	})
end)

-- The widest box a button named `name` has in `tree` (a hidden twin is 0 wide).
local function button_w(tree: string, name: string): number
	local w = 0
	for x in string.gmatch(tree, `button "{name}" [%-%d.]+,[%-%d.]+ ([%d.]+)x`) do
		w = math.max(w, tonumber(x) :: number)
	end
	return w
end

test("at 390 the three narrow actions are tall and their labels whole", function()
	local app = open()
	local narrow, own = app:tree("#review-narrow"), app:tree("#tall-buttons")
	for _, name in { "Apply fix", "Reply", "Dismiss" } do
		local w, need = button_w(narrow, name), button_w(own, name)
		expect(need > 0).to_be(true)
		-- Each at least as wide as its whole label needs.
		expect(w >= need - 0.5).to_be(true)
		expect(string.find(narrow, `button "{name}" [%-%d.]+,[%-%d.]+ [%d.]+x36`) ~= nil).to_be(true)
	end
end)
