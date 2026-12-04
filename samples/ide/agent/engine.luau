-- Apollo, scripted: it answers the composer's prompts the way horizonui.dev's
-- live agent does (site/src/a2ui/live/agent.ts): it thinks, runs its tools,
-- streams a short answer, then streams an A2UI surface one message at a
-- time into a session of its own and keeps it live with data-model updates
-- for a few ticks. A surface's actions come back through the session's
-- `on_send` and Apollo answers them. Some prompts act on the IDE instead
-- (explain the open file, run the tests, review the change).
--
-- One effect owns the only timer, made for the current step and gone when
-- the step changes; idle, nothing is scheduled and nothing runs.

local horizon = require("@horizon")
local a2ui = horizon.a2ui
local replies = require("./replies")
local scenarios = require("./scenarios")
local project = require("../ide/project")
local S = require("../ide/state")
local Run = require("../ide/run")

local A = {}

export type Phase = "idle" | "thinking" | "tools" | "answering" | "streaming" | "live"
export type Plan = {
	-- What it says, streamed.
	text: string,
	-- Its tool runs before the answer: `{ tool, title, result? }`.
	tools: { { tool: string, title: string, result: string? } },
	-- The scenario whose surface follows the answer.
	scenario: string?,
	-- What it does in the IDE once it has answered.
	effect: ("review" | "run" | nil)?,
	-- The thread's note for a surface action that started it.
	note: string?,
}
export type Run = { phase: Phase, message: string, step: number, plan: Plan? }

-- The scripted pace (the site's DEFAULT_TIMING), divided by the speed setting.
-- hz-literal: a demo's pacing in milliseconds, no token.
local TIMING = { think = 1100, tool = 520, chunk = 28, stream = 320, tick = 1000 }

A.messages = ui.state("agent.messages", {} :: { any })
A.run = ui.state("agent.run", { phase = "idle", message = "", step = 0 } :: Run)
-- The answer whose surface the thread shows: `{ message, scenario }`.
A.shown = ui.state("agent.shown", nil :: { message: string, scenario: string }?)
-- What each answer's session has applied (replayed after a reload).
A.wire = ui.state("agent.wire", {} :: { [string]: { string } })
-- Answers waiting for the current one (a surface's actions while it streams).
A.queue = ui.state("agent.queue", {} :: { Plan })
local seq = ui.state("agent.seq", 0)

local BY_ID: { [string]: scenarios.Scenario } = {}
for _, s in scenarios do
	BY_ID[s.id] = s
end
A.scenarios = scenarios

-- Words that pick a scenario from a typed prompt.
local KEYWORDS: { { string } } = {
	{ "prod-deploy-approval", "deploy", "production", "ship" },
	{ "rename-diff", "rename", "accountid", "userid" },
	{ "preview-env-form", "preview", "environment", " env" },
	{ "audit-log-question", "audit" },
	{ "checkout-incident", "checkout", "incident", "failing", "outage" },
	{ "release-pipeline", "release", "pipeline" },
	{ "react-upgrade-plan", "react", "upgrade" },
	{ "cache-decision", "cache", "caching" },
}

local function now(): string
	local ok, text = pcall(os.date, "%H:%M")
	return if ok and type(text) == "string" then text else ""
end

local function next_id(prefix: string): string
	seq:add(1)
	return `{prefix}{seq:peek()}`
end

local function index(id: string): number?
	return A.messages:index_of("id", id)
end

function A.busy(): boolean
	local phase = A.run:get().phase
	return phase ~= "idle" and phase ~= "live"
end

-- Sessions by answer, made as their surface first shows; a reload makes them
-- again from `wire` (the `id` brings the user's edits back).
local sessions: { [string]: any } = {}

function A.session(message: string): any
	local existing = sessions[message]
	if existing then
		return existing
	end
	local session = a2ui.session {
		id = `ide.{message}`,
		on_send = function(out: { [string]: any })
			if type(out.action) == "table" then
				A.on_action(out.action)
			elseif type(out.error) == "table" then
				print(`a2ui error: {out.error.message or "?"}`)
			end
		end,
	}
	sessions[message] = session
	for _, text in A.wire:peek()[message] or {} do
		session:process(text)
	end
	session:caught_up()
	return session
end

local function send(message: string, text: string)
	local session = A.session(message)
	local wire = A.wire:peek()[message]
	A.wire:set_key({ message, (if wire then #wire else 0) + 1 }, text)
	session:process(text)
end

-- The answer to a typed prompt.
local function plan_for(prompt: string): Plan
	local lower = string.lower(prompt)
	for _, s in scenarios do
		if lower == string.lower(s.prompt) then
			return { text = s.reply, tools = {}, scenario = s.id }
		end
	end
	for _, k in KEYWORDS do
		for i = 2, #k do
			if string.find(lower, k[i], 1, true) then
				local s = BY_ID[k[1]]
				return { text = s.reply, tools = {}, scenario = s.id }
			end
		end
	end
	local active = S.active:peek()
	local file = if active then project.BY_ID[active] else nil
	if string.find(lower, "review", 1, true) or string.find(lower, "diff", 1, true) or string.find(lower, "fix", 1, true) then
		return {
			text = "The fix is staged in **Review changes**: `post()` looks the rate up in `RateTable` and throws `MissingRateException` when it's missing, plus a test for that path. Accept the hunks you want; I'll leave the rest.",
			tools = {
				{ tool = "read_file", title = "Read InvoiceService.kt", result = "11 lines" },
				{ tool = "edit_file", title = "Edit InvoiceService.kt", result = "1 hunk" },
				{ tool = "edit_file", title = "Edit InvoiceServiceTest.kt", result = "1 hunk" },
			},
			effect = "review",
		}
	end
	if string.find(lower, "test", 1, true) or string.find(lower, "run", 1, true) then
		return {
			text = "Running `./build test --only InvoiceServiceTest` in the console. Failures show up under **Issues**.",
			tools = { { tool = "bash", title = "./build test --only InvoiceServiceTest" } },
			effect = "run",
		}
	end
	if file and (string.find(lower, "explain", 1, true) or string.find(lower, "what", 1, true)) then
		local text = S.buffers[file.id]:peek()
		local count = 0
		for _ in string.gmatch(text, "\n") do
			count += 1
		end
		local funs = {}
		for name in string.gmatch(text, "fun ([%w_`]+)") do
			table.insert(funs, `\`{name}\``)
		end
		local first = string.match(text, "\n(    fun [^\n]*\n[^\n]*\n[^\n]*\n)") or ""
		return {
			text = table.concat({
				`**{file.name}** is {count} lines of {file.language}.`,
				if #funs > 0 then `It defines {table.concat(funs, ", ")}.` else "",
				"",
				if first ~= "" then `\`\`\`{file.language}\n{first}\`\`\`` else "",
				"",
				"Ask me to review the change or run the tests.",
			}, "\n"),
			tools = { { tool = "read_file", title = `Read {file.name}`, result = `{count} lines` } },
		}
	end
	local list = {}
	for _, s in scenarios do
		table.insert(list, `- *{s.prompt}* ({string.lower(s.kind)})`)
	end
	return {
		text = table.concat({
			"I'm a scripted Apollo: I answer with generated UI for prompts like these,",
			"",
			table.concat(list, "\n"),
			"",
			"and in this workspace I can **explain** the open file, **run the tests** or **review** my change.",
		}, "\n"),
		tools = {},
	}
end

-- Starts answering `plan`: an assistant turn that thinks first.
local function start(plan: Plan)
	ui.batch(function()
		if plan.note then
			A.messages:push({ id = next_id("s"), role = "system", content = plan.note })
		end
		local id = next_id("a")
		A.messages:push({
			id = id,
			role = "assistant",
			model = S.model:peek(),
			created_at = now(),
			content = "",
			streaming = true,
			thinking = {
				variant = "steps",
				steps = {
					{ id = "read", label = "Reading the request", status = "done" },
					{ id = "plan", label = if plan.scenario then "Planning the interface" else "Planning the answer", status = "active" },
				},
			},
		})
		A.run:set({ phase = "thinking", message = id, step = 0, plan = plan })
	end)
end

-- Ends the current answer; starts the next queued one, if any.
local function finish()
	local run = A.run:peek()
	local at = index(run.message)
	ui.batch(function()
		if at then
			A.messages:set_key({ at, "streaming" }, false)
		end
		local effect = run.plan and run.plan.effect
		if effect == "review" then
			S.review_open:set(true)
		elseif effect == "run" then
			Run.start()
		end
		local queued = A.queue:peek()
		if #queued > 0 then
			A.queue:remove(1)
			start(queued[1])
		else
			A.run:set({ phase = "idle", message = "", step = 0 })
		end
	end)
end

local function set_tool(at: number, i: number, fields: { [string]: any })
	for k, v in fields do
		A.messages:set_key({ at, "tool_calls", i, k }, v)
	end
end

-- One step of the current answer.
local function advance()
	local run = A.run:peek()
	local plan = run.plan
	local at = index(run.message)
	if not plan or not at then
		A.run:set({ phase = "idle", message = "", step = 0 })
		return
	end
	if run.phase == "thinking" then
		ui.batch(function()
			A.messages:set_key({ at, "thinking", "steps", 2, "status" }, "done")
			A.messages:set_key({ at, "thinking", "elapsed_ms" }, TIMING.think)
			if #plan.tools > 0 then
				local calls = {}
				for i, t in plan.tools do
					table.insert(calls, { id = `{run.message}-t{i}`, tool = t.tool, title = t.title, status = "pending" })
				end
				calls[1].status = "running"
				A.messages:set_key({ at, "tool_calls" }, calls)
				A.run:set({ phase = "tools", message = run.message, step = 1, plan = plan })
			else
				A.run:set({ phase = "answering", message = run.message, step = 0, plan = plan })
			end
		end)
	elseif run.phase == "tools" then
		ui.batch(function()
			local t = plan.tools[run.step]
			set_tool(at, run.step, { status = "success", duration_ms = TIMING.tool, result = t.result })
			if run.step < #plan.tools then
				set_tool(at, run.step + 1, { status = "running" })
				A.run:set({ phase = "tools", message = run.message, step = run.step + 1, plan = plan })
			else
				A.run:set({ phase = "answering", message = run.message, step = 0, plan = plan })
			end
		end)
	elseif run.phase == "answering" then
		-- The next few characters, to the end of a word.
		local from = run.step + 1
		local stop = string.find(plan.text, "[%s]", from + 3) or #plan.text
		A.messages:append({ at, "content" }, string.sub(plan.text, from, stop))
		if stop < #plan.text then
			A.run:set({ phase = "answering", message = run.message, step = stop, plan = plan })
		elseif plan.scenario then
			local s = BY_ID[plan.scenario]
			ui.batch(function()
				local calls = A.messages:peek()[at].tool_calls or {}
				table.insert(calls, {
					id = `{run.message}-a2ui`,
					tool = "a2ui.render",
					title = `Render a {string.lower(s.kind)} surface`,
					status = "running",
				})
				A.messages:set_key({ at, "tool_calls" }, calls)
				A.shown:set({ message = run.message, scenario = s.id })
				A.run:set({ phase = "streaming", message = run.message, step = 0, plan = plan })
			end)
		else
			finish()
		end
	elseif run.phase == "streaming" then
		local s = BY_ID[plan.scenario :: string]
		local step = run.step + 1
		send(run.message, s.messages[step])
		local calls = A.messages:peek()[at].tool_calls or {}
		local tool = #calls
		ui.batch(function()
			set_tool(at, tool, { result = `{step} A2UI messages` })
			if step < #s.messages then
				A.run:set({ phase = "streaming", message = run.message, step = step, plan = plan })
			else
				set_tool(at, tool, { status = "success" })
				A.messages:set_key({ at, "streaming" }, false)
				if #s.live > 0 then
					A.run:set({ phase = "live", message = run.message, step = 0, plan = plan })
				else
					finish()
				end
			end
		end)
	elseif run.phase == "live" then
		local s = BY_ID[plan.scenario :: string]
		local step = run.step + 1
		if s.live[step] ~= "[]" then
			send(run.message, s.live[step])
		end
		if step < #s.live then
			A.run:set({ phase = "live", message = run.message, step = step, plan = plan })
		else
			finish()
		end
	end
end

local function delay(run: Run): number
	local speed = math.max(S.agent_speed:peek(), 0.25)
	local ms = if run.phase == "thinking"
		then TIMING.think
		elseif run.phase == "tools" then TIMING.tool
		elseif run.phase == "answering" then TIMING.chunk
		elseif run.phase == "streaming" then (if run.step == 0 then 0 else TIMING.stream)
		else TIMING.tick
	return ms / speed
end

-- The engine: one timer for the current step, none while idle.
ui.effect(function()
	local run = A.run:get()
	if run.phase == "idle" then
		return
	end
	ui.after(delay(run), advance)
end)

-- The composer's send: the user's turn, then Apollo's answer. A live
-- surface stops updating (it stays as it is).
function A.send(prompt: string)
	local text = string.match(prompt, "^%s*(.-)%s*$") or prompt
	if text == "" or A.busy() then
		return
	end
	ui.batch(function()
		A.messages:push({ id = next_id("u"), role = "user", content = text, created_at = now() })
		start(plan_for(text))
	end)
end

-- A surface's action: a note for the gesture, then Apollo's answer, at once
-- when it is free (a live surface stops updating), else after the current one.
function A.on_action(action: replies.Action)
	local reply = replies.reply(action)
	local plan: Plan = { text = reply.text, tools = {}, note = reply.note }
	if A.busy() then
		A.queue:push(plan)
	else
		start(plan)
	end
end

-- Stop: the answer ends where it is; nothing queued runs.
function A.stop()
	local run = A.run:peek()
	if run.phase == "idle" then
		return
	end
	local at = index(run.message)
	ui.batch(function()
		A.queue:set({})
		if at then
			local m = A.messages:peek()[at]
			A.messages:set_key({ at, "streaming" }, false)
			for i, c in m.tool_calls or {} do
				if c.status == "running" or c.status == "pending" then
					set_tool(at, i, { status = "denied" })
				end
			end
			if run.phase ~= "live" then
				A.messages:append({ at, "content" }, if (m.content or "") == "" then "*Stopped.*" else "\n\n*Stopped.*")
			end
		end
		A.run:set({ phase = "idle", message = "", step = 0 })
	end)
end

-- The status line over the thread (HzAgentStatus): state and detail.
function A.status(): (string, string)
	local phase = A.run:get().phase
	if phase == "thinking" then
		return "thinking", "Planning the interface"
	elseif phase == "tools" then
		return "acting", "Running tools"
	elseif phase == "answering" then
		return "acting", "Answering"
	elseif phase == "streaming" then
		return "acting", "Streaming A2UI"
	elseif phase == "live" then
		return "acting", "Live · updating the data model"
	end
	return "idle", "Waiting for your prompt"
end

-- Clears the conversation.
function A.clear()
	A.stop()
	ui.batch(function()
		A.messages:set({})
		A.shown:set(nil)
		A.wire:set({})
		table.clear(sessions)
	end)
end

return A
