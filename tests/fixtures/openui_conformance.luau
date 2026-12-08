--!nonstrict
-- HorizonUI's shared OpenUI suite (horizon-ui `openui/`, converted to Luau by
-- tools/openui_suites.py), run as OpenUI's Appendix B runner runs it
-- (spec-1.0/README.md): a port of horizon-gpui's
-- `crates/horizon-openui/tests/conformance.rs`, itself ported from lang-core's
-- reference runner (`packages/lang-core/src/__tests__/conformance.test.ts`
-- at `@openuidev/lang-core@1.3.0`):
-- 1. OpenUI's own spec 1.0 cases at program level, and their
--    `interactions.json` through the runtime;
-- 2. HorizonUI's fixtures, whole and streamed, give lang-core's
--    `expected.json` with `library.json`.
-- A case listed in `KNOWN_FAILURES` must still fail; one that passes fails
-- the run. Results go to the `results` state, which tests/openui.test.luau reads.

local J = require("@horizon/a2ui/json")
local Ev = require("@horizon/openui/evaluator")
local Lib = require("@horizon/openui/library")
local Merge = require("@horizon/openui/merge")
local P = require("@horizon/openui/parser")
local R = require("@horizon/openui/rules")
local Runtime = require("@horizon/openui/runtime")
local S = require("@horizon/openui/serialize")
local Store = require("@horizon/openui/store")
local V = require("@horizon/openui/value")
local library_spec = require("@horizon/openui/library_spec")
local spec = require("@self/openui/spec")
local horizon = require("@self/openui/horizon")

-- Cases this port fails (`<suite> <case id>`) and why. None: every case passes.
local KNOWN_FAILURES: { [string]: string } = {}

local function spec_library(): any
	return Lib.from_spec_text(spec.library):with_function("Upper", function(args)
		local text = args.map.text
		return string.upper(if text == nil or V.is_nullish(text) then "" else V.js_string(text))
	end)
end

-- ---- Comparison: JSON where key order does not count and `5` equals `5.0` ----

local same = J.equal

local function get(o: any, k: string): any
	local v = J.get(o, k)
	return if v == nil then J.NULL else v
end

-- Each expected entry claims its own actual entry that agrees on the keys it
-- lists (missing reads as null); entries listing more keys go first.
local function claims(expected: any, actual: any): boolean
	local pool = table.clone(actual)
	local wanted = table.clone(expected)
	table.sort(wanted, function(a, b)
		return J.len(a) > J.len(b)
	end)
	for _, e in wanted do
		if not J.is_object(e) then
			return false
		end
		local found = nil
		for i, a in pool do
			local ok = true
			for _, k in J.keys(e) do
				if not same(e[k], get(a, k)) then
					ok = false
					break
				end
			end
			if ok then
				found = i
				break
			end
		end
		if found == nil then
			return false
		end
		table.remove(pool, found)
	end
	return true
end

local function as_set(v: any): { string }
	local items = {}
	local seen = {}
	if J.is_array(v) then
		for _, item in v do
			local text = J.encode(item)
			if not seen[text] then
				seen[text] = true
				table.insert(items, text)
			end
		end
	end
	table.sort(items)
	return items
end

local function strings(list: { string }): any
	return J.array(table.clone(list))
end

-- ---- Summary (README, "How the tree is summarized") ----

local Runner = {}
Runner.__index = Runner

local function runner(library: any): any
	return setmetatable({ library = library }, Runner)
end

function Runner:summarize(v: any, ev: (any) -> any): any
	local k = V.kind(v)
	if v == nil or v == V.UNDEF or v == V.NULL then
		return J.NULL
	elseif k == "el" then
		local props = J.object()
		for _, key in v.props.keys do
			local s = self:summarize(v.props.map[key], ev)
			if s ~= J.NULL then
				J.set(props, key, s)
			end
		end
		return J.obj("type", v.type_name, "props", props)
	elseif k == "plan" then
		local actions = {}
		for _, s in v.steps do
			table.insert(actions, self:summarize_step(s, ev))
		end
		return J.obj("actions", J.array(actions))
	elseif k == "assign" then
		return J.obj("$binding", v.target)
	elseif k == "arr" then
		local items = table.create(#v)
		for i = 1, #v do
			items[i] = self:summarize(v[i], ev)
		end
		return J.array(items)
	elseif k == "obj" then
		local steps = v.map.steps
		if V.is_arr(steps) then
			local actions = {}
			for i = 1, #steps do
				table.insert(actions, self:summarize_data_step(steps[i], ev))
			end
			return J.obj("actions", J.array(actions))
		end
		local o = J.object()
		for _, key in v.keys do
			J.set(o, key, self:summarize(v.map[key], ev))
		end
		return o
	elseif k == "ast" then
		return self:summarize(V.from_json(V.ast_json(v)), ev)
	end
	return V.to_json(v)
end

function Runner:summarize_step(s: any, ev: (any) -> any): any
	local kind = s.s
	if kind == "to_assistant" then
		if s.context ~= nil and not V.is_nullish(s.context) then
			return J.obj("action", "ToAssistant", "args", J.array({ s.message, V.to_json(s.context) }))
		end
		return J.obj("action", "ToAssistant", "args", J.array({ s.message }))
	elseif kind == "open_url" then
		return J.obj("action", "OpenUrl", "args", J.array({ s.url }))
	elseif kind == "set" then
		return J.obj("action", "Set", "args", J.array({ s.target, V.to_json(ev(s.value)) }))
	elseif kind == "reset" then
		return J.obj("action", "Reset", "args", strings(s.targets))
	elseif kind == "run" then
		return J.obj("action", "Run", "args", J.array({ s.statement_id }))
	elseif kind == "custom" then
		local keys = self.library:action_params(s.name) or s.params.keys
		local args = {}
		for _, key in keys do
			local v = s.params.map[key]
			table.insert(args, self:summarize(if v == nil then V.UNDEF else v, ev))
		end
		return J.obj("action", s.name, "args", J.array(args))
	end
	return self:summarize_data_step(s.value, ev)
end

-- lang-core's `summarizeAction` on a step read as data (a data object's `steps` item).
function Runner:summarize_data_step(s: any, ev: (any) -> any): any
	local function field(k: string): any
		return V.get(s, k)
	end
	local kind = field("type")
	if kind == "continue_conversation" then
		if V.is_nullish(field("context")) then
			return J.obj("action", "ToAssistant", "args", J.array({ V.to_json(field("message")) }))
		end
		return J.obj("action", "ToAssistant", "args", J.array({ V.to_json(field("message")), V.to_json(field("context")) }))
	elseif kind == "open_url" then
		return J.obj("action", "OpenUrl", "args", J.array({ V.to_json(field("url")) }))
	elseif kind == "set" then
		local value_ast = field("valueAST")
		local value = if V.is_ast(value_ast) then V.to_json(ev(value_ast)) else J.NULL
		return J.obj("action", "Set", "args", J.array({ V.to_json(field("target")), value }))
	elseif kind == "reset" then
		return J.obj("action", "Reset", "args", V.to_json(field("targets")))
	elseif kind == "run" then
		return J.obj("action", "Run", "args", J.array({ V.to_json(field("statementId")) }))
	end
	local params = field("params")
	local name = field("name")
	local keys = type(name) == "string" and self.library:action_params(name) or nil
	if keys == nil then
		keys = if V.is_obj(params) then params.keys else {}
	end
	local args = {}
	for _, key in keys do
		table.insert(args, self:summarize(V.get(params, key), ev))
	end
	local out = J.obj("args", J.array(args))
	if name ~= V.UNDEF then
		J.set(out, "action", V.to_json(name))
	end
	return out
end

-- The canonical result at stream end: no query has returned, a query reads
-- its defaults, a mutation is idle. Returns the tree and the canonical JSON
-- (a Luau table of `a2ui.json` values by key).
function Runner:evaluate(result: any): (any, { [string]: any })
	local library = self.library
	local store = Store.new()
	store:initialize(result.state, V.obj())
	local function get_state(name: string)
		local v = store:get(name)
		if v == nil or V.is_nullish(v) then
			return V.NULL
		end
		return v
	end
	-- A query default is evaluated with references reading null.
	local defaults_cx = {
		get_state = get_state,
		resolve_ref = function(_)
			return V.NULL
		end,
		functions = library.functions,
		actions = library:actions(),
	}
	local cx = {
		get_state = get_state,
		resolve_ref = function(name: string)
			for _, q in result.queries do
				if q.statement_id == name then
					return if q.defaults then Ev.evaluate(q.defaults, defaults_cx, nil) else V.NULL
				end
			end
			for _, m in result.mutations do
				if m.statement_id == name then
					return V.obj_of("status", "idle", "data", V.NULL, "error", V.NULL)
				end
			end
			return V.NULL
		end,
		functions = library.functions,
		actions = library:actions(),
	}
	local errors = {}
	local tree = Ev.evaluate_root(result.root, result.root_expression, Ev.tree(cx, library, errors))
	local function ev(ast)
		return Ev.evaluate(ast, cx, nil)
	end
	local all = table.clone(result.meta.errors)
	for _, e in errors do
		table.insert(all, e)
	end
	local function text(s: string?): any
		return if s == nil then J.NULL else s
	end
	local error_list, objects = {}, {}
	for _, e in all do
		table.insert(error_list, J.obj("code", e.code, "statementId", text(e.statement_id)))
		table.insert(
			objects,
			J.obj(
				"source",
				e.source,
				"code",
				e.code,
				"statementId",
				text(e.statement_id),
				"component",
				text(e.component),
				"path",
				text(if e.path == "" then nil else e.path)
			)
		)
	end
	local canon = {
		root = if tree then self:summarize(tree, ev) else J.NULL,
		errors = J.array(error_list),
		errorObjects = J.array(objects),
		unresolved = strings(result.meta.unresolved),
		orphans = strings(result.meta.orphaned),
		incomplete = result.meta.incomplete,
		state = V.to_json(result.state),
	}
	return tree, canon
end

local KEYS = { "root", "errors", "unresolved", "orphans", "incomplete", "state", "statements", "errorObjects" }
local OPTIONAL = { state = true, statements = true, errorObjects = true }

function Runner:check(id: string, expected: any, result: any, statements: { string }?): { string }
	local tree, actual = self:evaluate(result)
	if statements then
		actual.statements = strings(statements)
	end
	local diffs = {}
	for _, key in KEYS do
		local want = J.get(expected, key)
		if want == nil and OPTIONAL[key] then
			continue
		end
		if want == nil then
			want = J.NULL
		end
		local got = actual[key]
		if got == nil then
			got = J.NULL
		end
		local ok
		if key == "errors" then
			ok = J.is_array(want) and J.is_array(got) and #want == #got and claims(want, got)
		elseif key == "errorObjects" then
			ok = claims(if J.is_array(want) then want else {}, if J.is_array(got) then got else {})
		elseif key == "unresolved" or key == "orphans" then
			ok = table.concat(as_set(want), "\n") == table.concat(as_set(got), "\n")
		else
			ok = same(want, got)
		end
		if not ok then
			table.insert(diffs, `{key}: expected {J.encode(want)}, got {J.encode(got)}`)
		end
	end
	if string.find(id, "-roundtrip-", 1, true) and tree then
		local text = S.to_openui(tree, self.library.catalog)
		local _, again = self:evaluate(P.parse(text, self.library))
		if not same(again.root, get(expected, "root")) then
			table.insert(diffs, `roundtrip: {text} parses to {J.encode(again.root)}`)
		end
	end
	return diffs
end

-- `^(\$?\w+)\s*=(?!=)`.
local function statement_name(line: string): string?
	local name = string.match(line, "^%$?[%w_]+")
	if name == nil then
		return nil
	end
	local rest = V.trim_start(string.sub(line, #name + 1))
	if string.sub(rest, 1, 1) == "=" and string.sub(rest, 2, 2) ~= "=" then
		return name
	end
	return nil
end

function Runner:run(id: string, files: { [string]: string }): { string }
	local expected = J.decode(files["expected.json"])
	local chunks_text = files["chunks.json"]
	if chunks_text then
		local chunks = J.decode(chunks_text)
		local stream = P.stream(self.library)
		local last = nil
		for i, chunk in chunks do
			last = stream:push(chunk, i == #chunks)
		end
		local streamed = last or stream:result(true)
		local diffs = {}
		for _, d in self:check(id, expected, streamed, nil) do
			table.insert(diffs, "streamed " .. d)
		end
		for _, d in self:check(id, expected, P.parse(table.concat(chunks), self.library), nil) do
			table.insert(diffs, "batch " .. d)
		end
		return diffs
	end
	local input = files["input.oui"]
	local patch = files["patch.oui"]
	if patch == nil then
		return self:check(id, expected, P.parse(input, self.library), nil)
	end
	local merged = Merge.merge_statements(input, patch)
	local statements = {}
	for _, line in string.split(merged, "\n") do
		local name = statement_name(line)
		if name then
			table.insert(statements, name)
		end
	end
	return self:check(id, expected, P.parse(merged, self.library), statements)
end

local function run_validation(text: string): { string }
	local cases = J.decode(text)
	local diffs = {}
	for i, case in cases.cases do
		local rules = V.from_json(case.rules)
		local value = V.from_json(case.value)
		local err = R.validate(value, R.parse_structured(rules))
		if (err == nil) ~= case.valid then
			table.insert(
				diffs,
				`case {i - 1} {J.encode(case.rules)} {J.encode(case.value)}: got {err or "no error"}`
			)
		end
	end
	return diffs
end

-- ---- Interactions (README, "Action and form cases"), through the runtime ----

-- The Buttons and Inputs drawn, by statement id, with the enclosing Form's name.
local function drawn(root: any): any
	local out = { buttons = {}, inputs = {} }
	local function walk(value: any, form: string?)
		local k = V.kind(value)
		if k == "el" then
			local id = value.statement_id
			if id then
				if value.type_name == "Button" then
					out.buttons[id] = { value, form }
				elseif value.type_name == "Input" then
					out.inputs[id] = { value, form }
				end
			end
			local inner = form
			if value.type_name == "Form" then
				local name = value.props.map.name
				inner = if name ~= nil then V.js_string(name) else nil
			end
			for _, key in value.props.keys do
				walk(value.props.map[key], inner)
			end
		elseif k == "arr" then
			for i = 1, #value do
				walk(value[i], form)
			end
		elseif k == "obj" then
			for _, key in value.keys do
				walk(value.map[key], form)
			end
		end
	end
	if root then
		walk(root, nil)
	end
	return out
end

-- Runs the tool calls the runtime asks for until none is left; each answers
-- with the tool's last result.
local function settle(runtime: any, tools: { [string]: any }, calls: { any })
	for _ = 1, 20 do
		local pending = runtime:take_calls()
		if #pending == 0 then
			return
		end
		for _, call in pending do
			local result = tools[call.tool]
			if result ~= nil then
				table.insert(calls, J.obj("tool", call.tool, "args", V.to_json(call.args)))
				runtime:complete_call(call.id, true, V.from_json(result))
			else
				local available = {}
				for name in tools do
					table.insert(available, name)
				end
				table.sort(available)
				runtime:complete_call(call.id, false, { kind = "not_found", available = available })
			end
		end
	end
end

local function run_interactions(library: any, program: string, case: any): { string }
	local steps = case.interactions
	local expected = case.expected
	local tools = {}
	local i = 1
	-- Tool steps before the first user step apply before the program mounts.
	while i <= #steps and J.get(steps[i], "tool") ~= nil do
		tools[steps[i].tool] = steps[i].result
		i += 1
	end
	local runtime = Runtime.new(library, true)
	runtime:update(program, false)
	local calls = {}
	settle(runtime, tools, calls)
	local diffs = {}
	for s = i, #steps do
		local step = steps[s]
		local tool = J.get(step, "tool")
		if type(tool) == "string" then
			tools[tool] = step.result
			continue
		end
		local seen = drawn(runtime.root)
		local typed = J.get(step, "type")
		if J.is_array(typed) then
			local target = typed[1]
			local entry = seen.inputs[target]
			if entry == nil then
				table.insert(diffs, `nothing rendered for {target}`)
				break
			end
			local input, form = entry[1], entry[2]
			local text = if type(typed[2]) == "string" then typed[2] else ""
			local value = input.props.map.value
			if V.is_assign(value) then
				runtime:write_binding(value, text)
			else
				local name = input.props.map.name
				runtime:set_field(form, "input", if name ~= nil then V.js_string(name) else "", text)
			end
		else
			local target = step.click
			local entry = seen.buttons[target]
			if entry == nil then
				table.insert(diffs, `nothing rendered for {target}`)
				break
			end
			local button, form = entry[1], entry[2]
			local label = button.props.map.label
			runtime:press(if label ~= nil then V.js_string(label) else "", button.props.map.action, form)
		end
		settle(runtime, tools, calls)
	end
	local want = J.get(expected, "events") or J.array()
	local got = {}
	for _, e in runtime:take_events() do
		table.insert(got, Runtime.event_json(e))
	end
	local events_ok = #want == #got
	if events_ok then
		for n, w in want do
			for _, k in J.keys(w) do
				if not same(w[k], get(got[n], k)) then
					events_ok = false
				end
			end
		end
	end
	if not events_ok then
		table.insert(diffs, `events: expected {J.encode(want)}, got {J.encode(J.array(got))}`)
	end
	local state = J.get(expected, "state")
	if J.is_object(state) then
		for _, key in J.keys(state) do
			local stored = runtime:state().map[key]
			local json = if stored == nil then J.NULL else V.to_json(stored)
			if not same(json, state[key]) then
				table.insert(diffs, `state {key}: expected {J.encode(state[key])}, got {J.encode(json)}`)
			end
		end
	end
	local wanted = J.get(expected, "toolCalls")
	if wanted ~= nil then
		local unique = {}
		for _, call in calls do
			if #unique == 0 or not same(unique[#unique], call) then
				table.insert(unique, call)
			end
		end
		if not same(wanted, J.array(unique)) then
			table.insert(diffs, `toolCalls: expected {J.encode(wanted)}, got {J.encode(J.array(unique))}`)
		end
	end
	return diffs
end

-- ---- Reports ----

local function sorted_ids(cases: { [string]: any }): { string }
	local ids = {}
	for id in cases do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

-- Fails on a case that differs (unless known), on a known failure that passes,
-- and on one that matches no case.
local function report(suite: string, results: { { any } }): any
	local failed = {}
	local passed = 0
	local ids = {}
	for _, r in results do
		local id, diffs = r[1], r[2]
		ids[id] = true
		local known = KNOWN_FAILURES[`{suite} {id}`]
		if #diffs == 0 then
			passed += 1
			if known then
				table.insert(failed, `{id} passes now: drop it from KNOWN_FAILURES ({known})`)
			end
		elseif not known then
			table.insert(failed, `{id}\n    {table.concat(diffs, "\n    ")}`)
		end
	end
	for key in KNOWN_FAILURES do
		local prefix = suite .. " "
		if string.sub(key, 1, #prefix) == prefix and not ids[string.sub(key, #prefix + 1)] then
			table.insert(failed, `known failure {key} matches no case`)
		end
	end
	return { suite = suite, passed = passed, total = #results, failed = failed }
end

local function guarded(f: () -> { string }): { string }
	local ok, diffs = pcall(f)
	if ok then
		return diffs
	end
	return { `crashed: {tostring(diffs)}` }
end

local runs = {}

-- The pin: lang-core 1.3.0, spec 1.0, the library the module ships.
do
	local upstream = J.decode(horizon.upstream)
	local problems = {}
	if upstream.langCore ~= "1.3.0" then
		table.insert(problems, `langCore is {upstream.langCore}`)
	end
	if J.get(upstream.spec, "version") ~= "1.0" then
		table.insert(problems, "spec version is not 1.0")
	end
	if horizon.library ~= library_spec then
		table.insert(problems, "fixtures/library.json differs from horizon/openui/library_spec.luau")
	end
	local library = Lib.from_spec_text(library_spec)
	if #library.components ~= 67 then
		table.insert(problems, `{#library.components} components, not 67`)
	end
	if library.root ~= "Column" then
		table.insert(problems, `root {library.root}, not Column`)
	end
	table.insert(runs, report("pin", { { "upstream", problems } }))
end

-- OpenUI's spec 1.0 cases at program level (59).
do
	local r = runner(spec_library())
	local results = {}
	for _, id in sorted_ids(spec.cases) do
		local files = spec.cases[id]
		table.insert(results, {
			id,
			guarded(function()
				if files["validation.json"] then
					return run_validation(files["validation.json"])
				end
				return r:run(id, files)
			end),
		})
	end
	table.insert(runs, report("spec-1.0", results))
end

-- Their interaction cases (12).
do
	local library = spec_library()
	local results = {}
	for _, id in sorted_ids(spec.cases) do
		local files = spec.cases[id]
		if files["interactions.json"] then
			table.insert(results, {
				id .. "#interactions",
				guarded(function()
					return run_interactions(library, files["input.oui"], J.decode(files["interactions.json"]))
				end),
			})
		end
	end
	table.insert(runs, report("spec-1.0 interactions", results))
end

-- HorizonUI's fixtures, whole (9) and streamed (27).
do
	local r = runner(Lib.from_spec_text(horizon.library))
	local results = {}
	for _, id in sorted_ids(horizon.cases) do
		table.insert(results, {
			id,
			guarded(function()
				return r:run(id, horizon.cases[id])
			end),
		})
	end
	table.insert(runs, report("fixtures", results))
end

ui.state("results", runs)

return ui.text { "OpenUI conformance", id = "openui-conformance" }
