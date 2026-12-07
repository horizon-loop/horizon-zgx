--!nonstrict
-- HorizonUI catalog components for agents, drawn with horizon-zgx components
-- as horizon-ui's web renderer draws them (packages/a2ui/src/views.tsx):
-- Markdown, CodeBlock, ToolRun, PlanChecklist, PermissionPrompt, DiffReview,
-- DecisionCard, AgentStatus, TokenUsage, WorkflowGraph, InsightCarousel,
-- Blueprint, Question, ReviewFinding.
--
-- Written back before the action fires, as the web's setters (and
-- horizon-gpui's render/horizon/agents.rs): PermissionPrompt `decided` and
-- `decidedNote`; DiffReview each hunk's `status` in `files`; DecisionCard
-- `value`; Question `value`, `otherText`, `moreText`, `status` ("answered"
-- on submit) and `thread` (the user's reply); ReviewFinding `active` and each
-- finding's `status` and `replies`. Two-way as the user changes them:
-- Blueprint `flow`, `step` (0-based in A2UI, 1-based in HzBlueprint) and
-- `level`, DecisionCard and Question `value`, Question `otherText` and
-- `moreText`, ReviewFinding `active`. Item metadata (`action.metadata.extensions.horizonui`):
-- PlanChecklist `onToggle` `{ itemId }`, WorkflowGraph and Blueprint
-- `onNodeClick` `{ nodeId }`, DiffReview `onHunkDecision` `{ fileIndex
-- (0-based), hunkId, decision }`, Question `onReply` `{ text }`,
-- ReviewFinding `{ findingId }` (and `text` for `onReply`).

local render = require("../init")
local J = require("../../json")
local HzMarkdown = require("../../../markdown")
local HzCodeBlock = require("../../../code_block")
local HzToolRun = require("../../../tool_run").HzToolRun
local HzPlanChecklist = require("../../../plan_checklist")
local HzPermissionPrompt = require("../../../permission_prompt")
local HzDiffReview = require("../../../diff_review")
local HzDecisionCard = require("../../../decision_card")
local HzAgentStatus = require("../../../agent_status")
local HzTokenUsage = require("../../../token_usage")
local HzWorkflowGraph = require("../../../workflow_graph")
local HzInsightCarousel = require("../../../insight_carousel")
local HzBlueprint = require("../../../blueprint")
local HzQuestion = require("../../../question")
local HzReviewFinding = require("../../../review_finding")

local register = render.register

-- A canonical text of a plain value (keys sorted), for `ctx:rebuild` keys.
local function canon(v: any): string
	if type(v) ~= "table" then
		return tostring(v)
	end
	local keys = {}
	for k in v do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local parts = {}
	for _, k in keys do
		table.insert(parts, tostring(k) .. "=" .. canon(v[k]))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

-- A key over some props (Hz props read once at build).
local function shape(ctx, names: { string }): () -> string
	return function()
		local node = ctx.node:get()
		if node == nil then
			return ""
		end
		local t = {}
		for _, name in names do
			t[name] = node.props[name]
		end
		return canon(t)
	end
end

local function list(v: any): { any }
	return if type(v) == "table" then v else {}
end

local function str(v: any): string?
	return if type(v) == "string" and v ~= "" then v else nil
end

local function num(v: any): number?
	return if type(v) == "number" then v else nil
end

-- ---- Markdown ----

register("Markdown", function(ctx): Node
	return HzMarkdown {
		source = ctx:text("source", ""),
		streaming = ctx:prop("streaming", false),
	}
end)

-- ---- CodeBlock ----

register("CodeBlock", function(ctx): Node
	return ctx:rebuild(
		shape(ctx, { "code", "language", "filename", "variant", "showLineNumbers", "maxHeight", "label" }),
		function(): Node
			local language = ctx:read("language")
			if language == nil then
				language = if ctx:read("variant") == "diff" then "diff" else "plain"
			end
			return HzCodeBlock {
				code = ctx:read("code", ""),
				language = language,
				title = str(ctx:read("filename")),
				show_line_numbers = ctx:read("showLineNumbers") == true,
				max_height = num(ctx:read("maxHeight")),
				label = str(ctx:read("label")),
				applied = ctx:prop("applied", false),
				on_apply = ctx:action("onApply"),
				on_insert = ctx:action("onInsert"),
			}
		end
	)
end)

-- ---- ToolRun ----

-- `args` as HzToolRun's ordered `{ key, value }` list, in the order the agent
-- sent the keys (a value that is no string as its JSON, keys as sent too: the
-- web's `JSON.stringify`).
local function arguments(args: any): { { key: string, value: string } }?
	if not J.is_object(args) then
		return nil
	end
	local out = {}
	for _, k in J.keys(args) do
		local v = args[k]
		table.insert(out, { key = k, value = if type(v) == "string" then v else J.encode(v) })
	end
	return out
end

register("ToolRun", function(ctx): Node
	-- (Keyed on the call as sent, its keys' order included.)
	return ctx:rebuild(function(): string
		return if ctx.node:get() then J.encode(ctx:json("call") or J.NULL) else ""
	end, function(): Node
		local call = ctx:read("call")
		if type(call) ~= "table" then
			return ui.div { display = "none" }
		end
		local ordered = ctx:json("call")
		return HzToolRun {
			call = {
				id = call.id or "",
				tool = call.tool or "",
				title = call.title,
				args = arguments(J.get(ordered, "args")),
				result = call.result,
				result_kind = call.resultKind,
				status = call.status or "pending",
				duration_ms = call.durationMs,
				error = call.error,
			},
		}
	end)
end)

-- ---- PlanChecklist ----

register("PlanChecklist", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "items", "title", "variant" }), function(): Node
		return HzPlanChecklist {
			items = list(ctx:read("items")),
			title = str(ctx:read("title")),
			variant = if ctx:read("variant") == "capsules" then "capsules" else "list",
			on_toggle = ctx:action("onToggle", function(id: string)
				return { itemId = id }
			end),
		}
	end)
end)

-- ---- PermissionPrompt ----

register("PermissionPrompt", function(ctx): Node
	local decided = ctx:prop("decided")
	local fire = ctx:action("onDecision")
	return ctx:rebuild(shape(ctx, { "action", "title", "description", "assistantName", "decidedNote" }), function(): Node
		local action = ctx:read("action")
		if type(action) ~= "table" then
			action = {}
		end
		return HzPermissionPrompt {
			action = {
				tool = action.tool or "",
				summary = action.summary or "",
				command = action.command,
				files = action.files,
				risk = action.risk,
			},
			title = str(ctx:read("title")),
			description = str(ctx:read("description")),
			assistant_name = str(ctx:read("assistantName")),
			decided = function(): string?
				return str(decided())
			end,
			decided_note = ctx:read("decidedNote"),
			on_decision = function(decision: string, note: string?)
				ctx:write("decided", decision)
				ctx:write("decidedNote", note or "")
				if fire then
					fire()
				end
			end,
		}
	end)
end)

-- ---- DiffReview ----

-- Unified diff lines ("+added", "-removed", " context") as HzDiffReview's
-- code lines (web `diffLines`; HzDiffReview colours them by the path).
local function diff_lines(lines: { string }): { any }
	local out = {}
	for _, raw in lines do
		local sign = string.sub(raw, 1, 1)
		-- hz-literal: a string offset (the text after the sign).
		local text = if sign == "+" or sign == "-" or sign == " " then string.sub(raw, 2) else raw
		table.insert(out, {
			text = text,
			diff = if sign == "+" then "add" elseif sign == "-" then "remove" else nil,
		})
	end
	return out
end

local function hz_files(files: { any }): { any }
	local out = {}
	for _, f in files do
		local hunks = {}
		for _, h in list(f.hunks) do
			table.insert(hunks, { id = h.id, header = h.header or "", lines = diff_lines(list(h.lines)), status = h.status })
		end
		table.insert(out, { path = f.path or "", added = f.added, removed = f.removed, hunks = hunks })
	end
	return out
end

-- The files' shape without the hunks' statuses (HzDiffReview lays the files
-- out once; statuses follow its state).
local function diff_shape(ctx): () -> string
	return function()
		local node = ctx.node:get()
		if node == nil then
			return ""
		end
		local files = {}
		for _, f in list(node.props.files) do
			local hunks = {}
			for _, h in list(f.hunks) do
				table.insert(hunks, { id = h.id, header = h.header, lines = h.lines })
			end
			table.insert(files, { path = f.path, added = f.added, removed = f.removed, hunks = hunks })
		end
		return canon({ files = files, view = node.props.view })
	end
end

register("DiffReview", function(ctx): Node
	return ctx:rebuild(diff_shape(ctx), function(): Node
		local state = ui.use_state(hz_files(list(ctx:read("files"))))
		-- The data's statuses into the view.
		ui.effect(function()
			local node = ctx.node:get()
			local next = hz_files(list(node and node.props.files))
			if canon(next) ~= canon(state:peek()) then
				state:set(next)
			end
		end)
		-- The files as the agent sent them, with the view's statuses.
		local function written(): { any }
			local view = state:peek()
			local out = {}
			for fi, f in list(ctx:read("files")) do
				local copy = table.clone(f)
				local hunks = {}
				for hi, h in list(f.hunks) do
					local hc = table.clone(h)
					local seen = view[fi] and view[fi].hunks[hi]
					if seen and seen.id == h.id and seen.status ~= nil then
						hc.status = seen.status
					end
					table.insert(hunks, hc)
				end
				copy.hunks = hunks
				table.insert(out, copy)
			end
			return out
		end
		local decision = ctx:action("onHunkDecision", function(file: number, hunk: string, d: string)
			return { fileIndex = file - 1, hunkId = hunk, decision = d }
		end)
		local function all(name: string, status: string): (() -> ())?
			local fire = ctx:action(name)
			if fire == nil then
				return nil
			end
			return function()
				local view = state:peek()
				local next = {}
				for _, f in view do
					local copy = table.clone(f)
					local hunks = {}
					for _, h in f.hunks do
						local hc = table.clone(h)
						if hc.status == nil or hc.status == "pending" then
							hc.status = status
						end
						table.insert(hunks, hc)
					end
					copy.hunks = hunks
					table.insert(next, copy)
				end
				state:set(next)
				ctx:write("files", written())
				fire()
			end
		end
		return HzDiffReview {
			files = state,
			default_view = if ctx:read("view") == "split" then "split" else "unified",
			on_hunk_decision = function(file: number, hunk: string, d: string)
				ctx:write("files", written())
				if decision then
					decision(file, hunk, d)
				end
			end,
			on_accept_all = all("onAcceptAll", "accepted"),
			on_reject_all = all("onRejectAll", "rejected"),
		}
	end)
end)

-- ---- DecisionCard ----

register("DecisionCard", function(ctx): Node
	local confirm = ctx:action("onConfirm")
	return ctx:rebuild(shape(ctx, { "options", "title" }), function(): Node
		local value = ctx:bind("value", { default = "" })
		return HzDecisionCard {
			title = ctx:read("title", ""),
			options = list(ctx:read("options")),
			value = value,
			on_confirm = function(id: string)
				ctx:write("value", id)
				value:set(id)
				if confirm then
					confirm()
				end
			end,
		}
	end)
end)

-- ---- AgentStatus, TokenUsage ----

local AGENT_STATES = { idle = true, thinking = true, acting = true, waiting = true, error = true, done = true }

register("AgentStatus", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "state", "name", "detail", "model", "elapsedMs", "compact" }), function(): Node
		local state = ctx:read("state", "idle")
		return HzAgentStatus {
			state = if AGENT_STATES[state] then state else "idle",
			name = ctx:read("name", ""),
			detail = str(ctx:read("detail")),
			model = str(ctx:read("model")),
			elapsed_milliseconds = num(ctx:read("elapsedMs")),
			compact = ctx:read("compact") == true,
		}
	end)
end)

register("TokenUsage", function(ctx): Node
	return ctx:rebuild(
		shape(ctx, { "input", "output", "cached", "cost", "currency", "budget", "period", "history" }),
		function(): Node
			return HzTokenUsage {
				input = num(ctx:read("input")),
				output = num(ctx:read("output")),
				cached = num(ctx:read("cached")),
				cost = num(ctx:read("cost")),
				currency = str(ctx:read("currency")),
				budget = num(ctx:read("budget")),
				period = str(ctx:read("period")),
				history = list(ctx:read("history")),
			}
		end
	)
end)

-- ---- WorkflowGraph, InsightCarousel ----

register("WorkflowGraph", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "nodes", "edges", "direction" }), function(): Node
		return HzWorkflowGraph {
			nodes = list(ctx:read("nodes")),
			edges = list(ctx:read("edges")),
			direction = if ctx:read("direction") == "horizontal" then "horizontal" else "vertical",
			on_node_click = ctx:action("onNodeClick", function(id: string)
				return { nodeId = id }
			end),
		}
	end)
end)

register("InsightCarousel", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "insights", "pageSize" }), function(): Node
		return HzInsightCarousel {
			insights = list(ctx:read("insights")),
			page_size = num(ctx:read("pageSize")),
		}
	end)
end)

-- ---- Blueprint ----

register("Blueprint", function(ctx): Node
	return ctx:rebuild(shape(ctx, { "title", "nodes", "groups", "edges", "flows", "height" }), function(): Node
		local flows = list(ctx:read("flows"))
		local first = if flows[1] then flows[1].id else ""
		return HzBlueprint {
			title = str(ctx:read("title")),
			nodes = list(ctx:read("nodes")),
			groups = list(ctx:read("groups")),
			edges = list(ctx:read("edges")),
			flows = flows,
			height = num(ctx:read("height")),
			-- The web's `flow || flows[0].id`: an empty flow shows the first.
			flow = ctx:bind("flow", {
				default = "",
				to_view = function(v)
					return if type(v) == "string" and v ~= "" then v else first
				end,
			}),
			step = ctx:bind("step", {
				default = 0,
				to_view = function(v)
					return (if type(v) == "number" then v else 0) + 1
				end,
				from_view = function(v)
					return v - 1
				end,
			}),
			level = ctx:bind("level", {
				default = "",
				to_view = function(v)
					return if type(v) == "string" then v else ""
				end,
			}),
			on_node_click = ctx:action("onNodeClick", function(id: string)
				return { nodeId = id }
			end),
		}
	end)
end)

-- ---- Question ----

local QUESTION_STATUS = { open = true, sending = true, answered = true }

register("Question", function(ctx): Node
	local thread = ctx:prop("thread")
	local more_placeholder = ctx:prop("morePlaceholder")
	local submit_label = ctx:prop("submitLabel")
	local submit = ctx:action("onSubmit")
	local reply = ctx:action("onReply", function(text: string)
		return { text = text }
	end)
	return ctx:rebuild(
		shape(ctx, { "title", "description", "options", "multiple", "allowOther", "allowMore" }),
		function(): Node
			local value = ctx:bind("value", { default = {} })
			local other = ctx:bind("otherText", { default = "" })
			local more = ctx:bind("moreText", { default = "" })
			local status = ctx:bind("status", {
				default = "open",
				to_view = function(v)
					return if QUESTION_STATUS[v] then v else "open"
				end,
			})
			return HzQuestion {
				title = ctx:read("title", ""),
				description = str(ctx:read("description")),
				options = list(ctx:read("options")),
				multiple = ctx:read("multiple") == true,
				allow_other = ctx:read("allowOther") == true,
				allow_more = ctx:read("allowMore") == true,
				value = value,
				other_text = other,
				more_text = more,
				more_placeholder = function(): string?
					return str(more_placeholder())
				end,
				submit_label = function(): string?
					return str(submit_label())
				end,
				status = status,
				thread = function(): { any }
					return list(thread())
				end,
				disabled = ctx:prop("disabled", false),
				on_submit = function()
					ctx:write("value", value:peek())
					ctx:write("otherText", other:peek())
					ctx:write("moreText", more:peek())
					ctx:write("status", "answered")
					status:set("answered")
					if submit then
						submit()
					end
				end,
				on_reply = if reply
					then function(text: string)
						local next = table.clone(list(thread()))
						table.insert(next, { author = "You", text = text })
						ctx:write("thread", next)
						reply(text)
					end
					else nil,
			}
		end
	)
end)

-- ---- ReviewFinding ----

local function hz_finding(f: any): any
	return {
		id = f.id or "",
		severity = f.severity or "minor",
		title = f.title or "",
		file = f.file or "",
		line = f.line or 1,
		end_line = f.endLine,
		reviewer = f.reviewer,
		category = f.category,
		code = f.code,
		code_start = f.codeStart,
		reasoning = f.reasoning,
		fix = f.fix,
		fix_start = f.fixStart,
		status = f.status,
		resolution = f.resolution,
		replies = f.replies,
	}
end

register("ReviewFinding", function(ctx): Node
	local raw = ctx:prop("findings")
	local findings = ctx:computed(function(node)
		local out = {}
		for _, f in list(node and node.props.findings) do
			table.insert(out, hz_finding(f))
		end
		return out
	end)
	-- Writes one finding changed (`change` gets a copy), as the web's `write`.
	local function write(id: string, change: (any) -> ())
		local next = {}
		for _, f in list(raw()) do
			if f.id == id then
				f = table.clone(f)
				change(f)
			end
			table.insert(next, f)
		end
		ctx:write("findings", next)
	end
	local function item(name: string, status: string): (string) -> ()
		local fire = ctx:action(name, function(id: string)
			return { findingId = id }
		end)
		return function(id: string)
			write(id, function(f)
				f.status = status
			end)
			if fire then
				fire(id)
			end
		end
	end
	local reply = ctx:action("onReply", function(id: string, text: string)
		return { findingId = id, text = text }
	end)
	return HzReviewFinding {
		findings = findings,
		active = ctx:bind("active", { default = "" }),
		apply_hint = str(ctx:read("applyHint")),
		disabled = ctx:prop("disabled", false),
		on_apply_fix = item("onApplyFix", "applying"),
		on_dismiss = item("onDismiss", "dismissed"),
		on_reopen = item("onReopen", "open"),
		on_reply = function(id: string, text: string)
			write(id, function(f)
				local replies = table.clone(list(f.replies))
				table.insert(replies, { author = "You", text = text })
				f.replies = replies
			end)
			if reply then
				reply(id, text)
			end
		end,
	}
end)

return true
