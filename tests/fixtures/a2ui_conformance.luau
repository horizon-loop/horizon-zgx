--!nonstrict
-- Replays the A2UI project's shared conformance suites (vendored in
-- tests/a2ui/spec, see its ATTRIBUTION; converted to Luau by
-- tools/a2ui_suites.py) against horizon/a2ui's core: a port of horizon-gpui's
-- `tests/conformance.rs`, `tests/examples.rs` and `tests/horizon_catalog.rs`.
-- Each suite runs every case of protocol version 1.0 (and the
-- version-agnostic ones); a case the renderer does not support is in `SKIP`
-- with the reason, and a `SKIP` entry that matches no case fails the run, so
-- the list cannot go stale. Results go to the `results` state, which
-- tests/a2ui.test.luau reads.

local J = require("@horizon/a2ui/json")
local E = require("@horizon/a2ui/error")
local C = require("@horizon/a2ui/catalog")
local DM = require("@horizon/a2ui/data_model")
local Ev = require("@horizon/a2ui/eval")
local X = require("@horizon/a2ui/expression")
local F = require("@horizon/a2ui/functions")
local Msg = require("@horizon/a2ui/message")
local P = require("@horizon/a2ui/processor")
local R = require("@horizon/a2ui/resolve")
local RX = require("@horizon/a2ui/regex_subset")
local suites = require("@self/a2ui/suites")
local files = require("@self/a2ui/files")
local examples = require("@self/a2ui/examples")
local fixtures = require("@self/a2ui/fixtures")

-- Cases this renderer does not run, with the reason (horizon-gpui's list).
local SKIP = {
	-- functions.yaml
	test_function_invalid_argument_schema_error = "argument values are not validated against full JSON Schema",
	test_evaluate_function_v10_catalog_of_other_protocol_version_errors = "needs a v0.9 catalog build path",
	-- message_processor_v1_0.yaml
	test_v091_version_string_compatibility = "this renderer speaks protocol 1.0 only",
	test_v10_get_renderer_data_model_excludes_surface_without_default_from_v09 = "this renderer speaks 1.0 only",
	test_v10_get_renderer_data_model_filters_by_surface_protocol_version = "this renderer speaks 1.0 only",
	test_v10_update_components_mismatched_catalog_protocol_version_error = "v0.9 catalogs are not loaded",
	test_v10_inline_catalog_id_and_metadata_standard_only_beside_inline_id = "inline catalogs declaring `id`",
	test_v10_component_catalog_override = "stub catalogs that declare no components",
	test_v10_at_prefixed_envelope_coexists_with_custom_component_properties = "legacy envelope routing",
	test_v10_legacy_catalog_id_routes_by_default_catalog_schema = "legacy unprefixed catalogId routing",
	test_v10_legacy_catalog_id_routes_when_target_declares_non_string_catalog_id = "legacy catalogId routing",
	test_v10_custom_envelope_properties_declared_in_combiner_branches = "catalog combiner branches are not merged",
}

local function enc(v: any): string
	if v == nil then
		return "nil"
	end
	return J.encode(v)
end

local function fail(message: string): never
	error({ fail = message }, 0)
end

-- ---- Reports ----

local Report = {}
Report.__index = Report

local function report(): any
	return setmetatable({ passed = 0, skipped = {}, failed = {} }, Report)
end

function Report:run(case: any, run: (any) -> ())
	local name = J.get(case, "name") or "?"
	local reason = SKIP[name]
	if reason then
		table.insert(self.skipped, `{name}: {reason}`)
		return
	end
	local ok, err = pcall(run, case)
	if ok then
		self.passed += 1
	elseif type(err) == "table" and err.fail then
		table.insert(self.failed, `{name}: {err.fail}`)
	else
		table.insert(self.failed, `{name}: panicked: {tostring(err)}`)
	end
end

function Report:skip(case: any, reason: string)
	table.insert(self.skipped, `{J.get(case, "name") or "?"}: {reason}`)
end

local function load_suite(name: string): any
	local cases = J.decode(suites[name])
	assert(J.is_array(cases) and #cases > 0, `{name} has no cases`)
	return cases
end

local function load_json(relative: string): any
	local text = files[relative]
	if text == nil then
		error(`missing fixture {relative}`)
	end
	return J.decode(text)
end

local function version(case: any): string?
	local v = J.get(case, "protocolVersion")
	if v == nil then
		v = J.get(J.get(case, "catalog"), "protocolVersion")
	end
	return if type(v) == "string" then v else nil
end

-- `expected` holds a subset of `actual`'s keys (recursively for objects); null matches an absent key.
local function subset(expected: any, actual: any): boolean
	if J.is_object(expected) and J.is_object(actual) then
		for _, k in J.keys(expected) do
			local a = actual[k]
			if a == nil then
				if expected[k] ~= J.NULL then
					return false
				end
			elseif not subset(expected[k], a) then
				return false
			end
		end
		return true
	end
	return J.equal(expected, actual)
end

local function message_matches(pattern: string, message: string): boolean
	if string.find(message, pattern, 1, true) then
		return true
	end
	local regex = RX.new(pattern)
	return regex ~= nil and regex:is_match(message)
end

local function category_matches(category: string, kind: string): boolean
	if category == "ValidationError" then
		return kind == "Validation" or kind == "Integrity" or kind == "Recursion"
	elseif category == "IntegrityError" then
		return kind == "Integrity" or kind == "Recursion"
	elseif category == "RecursionError" then
		return kind == "Recursion"
	elseif category == "CatalogError" then
		return kind == "Catalog"
	elseif category == "DataError" then
		return kind == "Data"
	elseif category == "ExpressionError" then
		return kind == "Expression"
	elseif category == "ParseError" then
		return kind == "Parse"
	end
	return false
end

local function describe(err): string
	return `{tostring(err)} (path {err.path}, surface {err.surface_id}, call {err.function_call_id})`
end

-- Checks an `expectError` block against an error and the error messages the processor queued.
local function check_error(expected: any, err: any, outbound: { any })
	local function nope(what: string)
		fail(`{what}: expected {enc(expected)}, got {describe(err)}`)
	end
	local category = J.get(expected, "category")
	if type(category) == "string" and not category_matches(category, err.kind) then
		nope("category")
	end
	local message = J.get(expected, "message")
	if type(message) == "string" and not message_matches(message, err.message) then
		nope("message")
	end
	local code = J.get(expected, "code")
	if type(code) == "string" and code ~= err.code then
		nope("code")
	end
	for key, field in { surfaceId = "surface_id", path = "path", functionCallId = "function_call_id" } do
		local value = J.get(expected, key)
		if type(value) == "string" and err[field] ~= value then
			nope(key)
		end
	end
	local renderer_error = J.get(expected, "rendererError")
	if renderer_error ~= nil then
		local sent
		for i = #outbound, 1, -1 do
			if outbound[i].type == "error" then
				sent = Msg.to_json(outbound[i])
				break
			end
		end
		if sent == nil then
			nope("no renderer error sent")
		end
		local wanted = J.get(renderer_error, "error")
		local got = sent.error
		for _, key in { "code", "surfaceId", "functionCallId", "path" } do
			local value = J.get(wanted, key)
			if value ~= nil and not J.equal(got[key], value) then
				fail(`rendererError.{key}: expected {enc(renderer_error)}, got {enc(sent)}`)
			end
		end
		local wanted_message = J.get(wanted, "message")
		if type(wanted_message) == "string" and not message_matches(wanted_message, got.message or "") then
			fail(`rendererError.message: expected {enc(renderer_error)}, got {enc(sent)}`)
		end
	end
end

local function expect_error_of(value: any): any
	local e = J.get(value, "expectError")
	if e == nil then
		e = J.get(value, "expect_error")
	end
	return e
end

-- ---- Catalogs and processors ----

-- A catalog from a case. Inline documents without a version take the case's
-- (1.0); files keep the A2UI default.
local function load_catalog(document: any, inline: boolean): any
	if not J.is_object(document) then
		return nil
	end
	if document.catalogId ~= nil and J.len(document) == 2 and document.protocolVersion ~= nil then
		local v = document.protocolVersion
		if type(document.catalogId) ~= "string" then
			return nil
		end
		return C.stub(document.catalogId, if type(v) == "string" then v else "1.0")
	end
	local copy = J.clone(document)
	if inline and copy.protocolVersion == nil then
		J.set(copy, "protocolVersion", "1.0")
	end
	local ok, catalog = E.try(C.from_json, copy)
	return if ok then catalog else nil
end

local function case_catalogs(case: any): { any }
	local catalogs = {}
	local paths = {}
	for _, path in J.get(case, "catalogPaths") or {} do
		table.insert(paths, path)
	end
	if J.get(case, "catalogPath") ~= nil then
		table.insert(paths, case.catalogPath)
	end
	for _, path in paths do
		if path == "catalogs/basic/v1/catalog.json" then
			table.insert(catalogs, C.basic())
		else
			local catalog = load_catalog(load_json(path), false)
			if catalog then
				table.insert(catalogs, catalog)
			end
		end
	end
	for _, document in J.get(case, "catalogs") or {} do
		local catalog = load_catalog(document, true)
		if catalog then
			table.insert(catalogs, catalog)
		end
	end
	local catalog = J.get(case, "catalog")
	if catalog ~= nil then
		local schema = J.get(catalog, "catalogSchema")
		local loaded = nil
		if schema ~= nil then
			loaded = load_catalog(schema, true)
		elseif J.get(catalog, "catalogId") ~= nil then
			loaded = load_catalog(catalog, true)
		end
		if loaded then
			table.insert(catalogs, loaded)
		end
	end
	return catalogs
end

-- Every catalog id the messages of a case name.
local function named_catalog_ids(value: any, out: { string })
	if J.is_object(value) then
		for _, key in J.keys(value) do
			local v = value[key]
			if (key == "catalogId" or key == "@catalogId") and type(v) == "string" then
				table.insert(out, v)
			end
			named_catalog_ids(v, out)
		end
	elseif J.is_array(value) then
		for _, item in value do
			named_catalog_ids(item, out)
		end
	end
end

local function expects_catalog_error(case: any): boolean
	local text = J.encode(case)
	return string.find(text, "CatalogError", 1, true) ~= nil or string.find(text, "CATALOG_NOT_FOUND", 1, true) ~= nil
end

-- The Basic Catalog plus the two local test functions `actions.yaml` calls.
local with_test_functions
local function basic_with_test_functions(): any
	if with_test_functions == nil then
		local document = J.clone(C.basic().document)
		for _, name in { "incrementCounter", "failingAction" } do
			J.set(
				document.functions,
				name,
				J.obj(
					"type",
					"object",
					"returnType",
					"void",
					"properties",
					J.obj("@call", J.obj("const", name))
				)
			)
		end
		with_test_functions = C.from_json(document)
	end
	return with_test_functions
end

-- The case's catalogs; ids the messages name that no catalog defines become
-- aliases of the Basic Catalog (the reference harnesses do the same), unless
-- the case is about a missing catalog.
local function processor_for(case: any, config): any
	local catalogs = case_catalogs(case)
	local processor = P.new({}):with_validation(config)
	if #catalogs == 0 then
		processor:add_catalog(basic_with_test_functions())
	end
	for _, catalog in catalogs do
		pcall(processor.add_catalog, processor, catalog)
	end
	if not expects_catalog_error(case) then
		local ids = {}
		named_catalog_ids(J.get(case, "steps"), ids)
		named_catalog_ids(J.get(case, "messages"), ids)
		named_catalog_ids(J.get(case, "payload"), ids)
		for _, id in ids do
			if processor.catalogs[id] == nil then
				processor:add_catalog(C.basic():with_id(id))
			end
		end
	end
	local functions = processor.functions
	functions:register("incrementCounter", function(args, context)
		local path = args.path
		if type(path) ~= "string" then
			path = "/count"
		end
		local current = DM.lookup(context.data, DM.segments(path))
		if type(current) ~= "number" then
			current = 0
		end
		local step = args.step
		context:write(path, current + (if type(step) == "number" then step else 1))
		return J.NULL
	end)
	functions:register("failingAction", function()
		E.raise(E.execution("failingAction always fails"))
		return J.NULL
	end)
	return processor
end

local function config_from(base, overrides: any)
	if overrides == nil or overrides == J.NULL then
		return base
	end
	local function flag(key: string): boolean
		return J.get(overrides, key) == true
	end
	return {
		allow_orphan_components = flag("allowOrphanComponents"),
		allow_dangling_references = flag("allowDanglingReferences"),
		allow_missing_root = flag("allowMissingRoot"),
		allow_unknown_elements = flag("allowUnknownElements"),
		max_depth = P.STRICT.max_depth,
	}
end

local function base_config(case: any)
	local base = if J.get(case, "strictMode") == false then P.RELAXED else P.STRICT
	return config_from(base, J.get(case, "validationConfig"))
end

-- The surface expectations of `process_messages` and `validate` cases.
local function check_surfaces(processor, expected: any)
	local surfaces = J.get(expected, "surfaces")
	if not J.is_object(surfaces) then
		return
	end
	for _, id in J.keys(surfaces) do
		local wanted = surfaces[id]
		local surface = processor:surface(id)
		local exists = J.get(wanted, "exists")
		if type(exists) == "boolean" and exists ~= (surface ~= nil) then
			fail(`surface {id}: exists should be {exists}`)
		end
		if surface == nil then
			if exists ~= false then
				fail(`surface {id} missing`)
			end
			continue
		end
		local send = J.get(wanted, "sendDataModel")
		if send ~= nil and send ~= surface.send_data_model then
			fail(`surface {id}: sendDataModel`)
		end
		local model = J.get(wanted, "dataModel")
		if model ~= nil and not J.equal(model, surface.data.root) then
			fail(`surface {id}: dataModel {enc(surface.data.root)} != expected {enc(model)}`)
		end
		local metadata = J.get(wanted, "metadata")
		if metadata ~= nil and not J.equal(metadata, surface.metadata or J.NULL) then
			fail(`surface {id}: metadata`)
		end
		local instances = {}
		for _, instance in processor:instances(surface) do
			instances[instance.key] = instance
		end
		local function resolved(key: string)
			local instance = instances[key]
			if instance == nil then
				return nil
			end
			local result = processor:resolve(surface, instance.id, instance.scope)
			if result == nil then
				return nil
			end
			J.set(result.props, "component", surface.components[instance.id].component)
			return result
		end
		local components = J.get(wanted, "components")
		if J.is_array(components) then
			if #components ~= J.len(surface.components) then
				fail(`surface {id}: {J.len(surface.components)} components, expected {#components}`)
			end
			for _, component in components do
				local key = J.get(component, "id") or ""
				local stored = surface.components[key]
				stored = if stored ~= nil then R.unescape(stored) else nil
				if stored == nil or not subset(component, stored) then
					fail(`surface {id}: component {key} is {enc(stored)}, expected {enc(component)}`)
				end
			end
		elseif J.is_object(components) then
			for _, key in J.keys(components) do
				local result = resolved(key)
				local actual
				if result then
					actual = result.props
				else
					local stored = surface.components[key]
					actual = if stored ~= nil then R.unescape(stored) else J.NULL
				end
				if not subset(components[key], actual) then
					fail(`surface {id}: instance {key} is {enc(actual)}, expected {enc(components[key])}`)
				end
			end
		end
		for _, field in { "isValid", "validationErrors", "validationResults", "validationResult" } do
			local map = J.get(wanted, field)
			if J.is_object(map) then
				for _, key in J.keys(map) do
					local value = map[key]
					local result = resolved(key)
					if result == nil then
						fail(`surface {id}: no instance {key}`)
					end
					local actual
					if field == "isValid" then
						actual = result:is_valid()
					elseif field == "validationErrors" then
						actual = J.array(result:messages())
					elseif field == "validationResults" then
						local failed = {}
						for _, check in result.checks do
							if check.valid ~= true then
								table.insert(failed, check)
							end
						end
						actual = J.array(failed)
					else
						actual = J.obj("valid", true)
						for _, check in result.checks do
							if check.valid ~= true then
								actual = check
								break
							end
						end
					end
					local matches = if field == "validationResult"
						then subset(value, actual)
						else J.equal(value, actual)
					if not matches then
						fail(`surface {id}: {field}.{key} is {enc(actual)}, expected {enc(value)}`)
					end
				end
			end
		end
	end
end

-- ---- Suites ----

local function data_model_suite(): any
	local r = report()
	for _, case in load_suite("data_model") do
		r:run(case, function(case)
			local initial = J.get(case, "initial")
			local model = DM.new(if initial ~= nil and initial ~= J.NULL then J.clone(initial) else J.object())
			local watched = {}
			for _, path in J.get(case, "watch") or {} do
				watched[model:watch(path)] = path
			end
			for _, step in case.steps do
				local path = J.get(step, "path")
				if type(path) ~= "string" then
					path = "/"
				end
				local op = step.op
				local ok, outcome = pcall(function()
					if op == "get" then
						local value = model:get(path)
						local expected = J.get(step, "expect")
						if expected ~= nil and not J.equal(expected, if value == nil then J.NULL else value) then
							fail(`get {path}: {enc(value)} != {enc(expected)}`)
						end
						if J.get(step, "expect_absent") == true and value ~= nil then
							fail(`get {path}: expected absent, got {enc(value)}`)
						end
						local kind = J.get(step, "expect_type")
						if kind == "list" and not J.is_array(value) then
							fail(`{path} should be a list`)
						elseif kind == "object" and not J.is_object(value) then
							fail(`{path} should be an object`)
						end
						return {}
					elseif op == "set" then
						local value = J.get(step, "value")
						return model:set(path, if value == nil then J.NULL else value)
					elseif op == "delete" then
						return model:delete(path)
					elseif op == "dispose" then
						model:dispose()
						return {}
					elseif op == "mutate_input" then
						-- The model keeps its own copy of what was written: there is nothing to mutate.
						return {}
					end
					fail(`unknown op {op}`)
					return {}
				end)
				if not ok and not E.is(outcome) then
					-- a `fail` (or a bug) raised inside the step
					error(outcome, 0)
				end
				local expected = expect_error_of(step)
				if not ok then
					if expected == nil then
						fail(tostring(outcome))
					end
					check_error(expected, outcome, {})
				elseif expected ~= nil then
					fail(`expected error {enc(expected)}`)
				else
					local expect_notified = J.get(step, "expect_notified")
					if expect_notified ~= nil then
						local names = {}
						for _, watch in outcome do
							if watched[watch] then
								table.insert(names, watched[watch])
							end
						end
						if not J.equal(J.array(names), expect_notified) then
							fail(`notified {enc(J.array(names))}, expected {enc(expect_notified)}`)
						end
					end
					local values = J.get(step, "expect_values")
					if J.is_object(values) then
						for _, watched_path in J.keys(values) do
							local actual = model:get(watched_path)
							if actual == nil then
								actual = J.NULL
							end
							if not J.equal(values[watched_path], actual) then
								fail(`{watched_path} is {enc(actual)}, expected {enc(values[watched_path])}`)
							end
						end
					end
				end
			end
		end)
	end
	return r
end

local function data_context_suite(): any
	local r = report()
	for _, case in load_suite("data_context") do
		r:run(case, function(case)
			local args = case.args
			local context = J.get(args, "contextPath")
			local actual = DM.resolve(if type(context) == "string" then context else "/", args.path)
			if actual ~= case.expect then
				fail(`{actual} != {enc(case.expect)}`)
			end
		end)
	end
	return r
end

local function joined(parts: any): any
	local out = {}
	for _, part in parts do
		local last = out[#out]
		if type(last) == "string" and type(part) == "string" then
			out[#out] = last .. part
		elseif part == "" then
			-- dropped
		else
			table.insert(out, part)
		end
	end
	return J.array(out)
end

local run_validate

local function expressions_suite(): any
	local r = report()
	for _, case in load_suite("expressions") do
		if case.action == "validate" then
			r:run(case, run_validate)
			continue
		end
		r:run(case, function(case)
			local ok, parts = E.try(X.parse_template, case.input)
			local expected = expect_error_of(case)
			if not ok then
				if expected == nil then
					fail(tostring(parts))
				end
				local message = J.get(expected, "message")
				check_error(J.obj("message", message or J.NULL), parts, {})
			elseif expected ~= nil then
				fail(`parsed, expected error {enc(expected)}`)
			else
				local actual = {}
				for _, part in parts do
					table.insert(actual, X.to_json(part))
				end
				local want = joined(case.expect)
				local got = joined(actual)
				if not J.equal(got, want) then
					fail(`{enc(got)} != {enc(want)}`)
				end
			end
		end)
	end
	return r
end

local function run_steps(case: any, processor)
	local base = processor:validation()
	local steps
	if J.is_array(J.get(case, "steps")) then
		steps = J.clone(case.steps)
	else
		local messages = J.get(case, "messages")
		if messages == nil then
			messages = J.get(case, "payload")
		end
		steps = J.array({
			J.obj(
				"messages",
				messages or J.array(),
				"expect",
				J.get(case, "expect") or J.NULL,
				"expectError",
				expect_error_of(case) or J.NULL
			),
		})
	end
	-- A case-level error expectation belongs to the last step.
	if J.get(case, "steps") ~= nil and #steps > 0 then
		local expected = expect_error_of(case)
		local last = steps[#steps]
		local own = expect_error_of(last)
		if expected ~= nil and (own == nil or own == J.NULL) then
			J.set(last, "expectError", expected)
		end
	end
	for i, step in steps do
		local index = i - 1
		for _, path in J.get(step, "addCatalogPaths") or {} do
			local ok, catalog = E.try(C.from_json, load_json(path))
			if not ok then
				fail(tostring(catalog))
			end
			local added, err = E.try(processor.add_catalog, processor, catalog)
			if not added then
				fail(tostring(err))
			end
		end
		processor:set_validation(config_from(base, J.get(step, "validationConfig")))
		processor:drain_outbox()
		local messages = J.get(step, "messages")
		if messages == nil then
			messages = J.get(step, "payload")
		end
		local err = processor:process(messages or J.array())
		local outbound = processor:drain_outbox()
		processor:set_validation(base)
		local expected = expect_error_of(step)
		if expected == J.NULL then
			expected = nil
		end
		if err ~= nil then
			if expected == nil then
				fail(`step {index}: unexpected {describe(err)}`)
			end
			local ok, problem = pcall(check_error, expected, err, outbound)
			if not ok then
				fail(`step {index}: {if type(problem) == "table" then problem.fail else tostring(problem)}`)
			end
		elseif expected ~= nil then
			fail(`step {index}: expected error {enc(expected)}`)
		end
		local expect = J.get(step, "expect")
		if expect ~= nil and expect ~= J.NULL then
			local ok, problem = pcall(check_surfaces, processor, expect)
			if not ok then
				fail(`step {index}: {if type(problem) == "table" then problem.fail else tostring(problem)}`)
			end
		end
	end
	if J.get(case, "steps") ~= nil then
		local expect = J.get(case, "expect")
		if expect ~= nil and expect ~= J.NULL then
			check_surfaces(processor, expect)
		end
	end
end

function run_validate(case: any)
	local processor = processor_for(case, base_config(case))
	run_steps(case, processor)
end

local function run_processor_case(case: any)
	local action = J.get(case, "action") or ""
	if action == "process_messages" or action == "validate" then
		run_validate(case)
	elseif action == "get_renderer_capabilities" then
		local processor = processor_for(case, P.STRICT)
		local include = J.get(J.get(case, "args"), "includeInlineCatalogs") == true
		local actual = processor:capabilities(include)
		if not subset(case.expect, actual) then
			fail(`{enc(actual)} != {enc(case.expect)}`)
		end
	elseif action == "get_renderer_data_model" then
		local processor = processor_for(case, P.RELAXED)
		run_steps(case, processor)
		local actual = processor:data_model_metadata()
		if not subset(case.expect, actual) then
			fail(`{enc(actual)} != {enc(case.expect)}`)
		end
	else
		fail(`unknown action {action}`)
	end
end

local function suite_of_processor_cases(name: string): any
	local r = report()
	for _, case in load_suite(name) do
		local v = version(case)
		if v ~= nil and v ~= "1.0" then
			r:skip(case, "protocol version before 1.0")
			continue
		end
		r:run(case, run_processor_case)
	end
	return r
end

local function functions_suite(): any
	local r = report()
	for _, case in load_suite("functions") do
		if case.action == "validate" then
			r:run(case, run_validate)
			continue
		end
		if version(case) == "v0.9" and J.get(case, "surface") ~= nil then
			r:skip(case, "v0.9 catalog resolution")
			continue
		end
		r:run(case, function(case)
			local functions = F.new()
			local data = J.get(case, "dataModel") or J.object()
			local call = J.obj("@call", case["function"], "args", J.get(case, "args") or J.object())
			local surface = J.get(case, "surface")
			local ok, value
			if surface ~= nil then
				local catalogs = {}
				for _, catalog in case_catalogs(case) do
					catalogs[catalog.id] = catalog
				end
				local id = J.get(case, "catalogId")
				if type(id) == "string" then
					J.set(call, "catalogId", id)
				end
				local default = J.get(surface, "catalogId")
				local env = Ev.detached(data, catalogs, functions, if type(default) == "string" then default else nil)
				ok, value = E.try(env.call, env, call, Ev.root_scope(), "Binding", nil)
			else
				local env = Ev.detached(data, { [C.BASIC_CATALOG_ID] = C.basic() }, functions, C.BASIC_CATALOG_ID)
				ok, value = E.try(env.call, env, call, Ev.root_scope(), "Action", nil)
			end
			local expected = expect_error_of(case)
			if not ok then
				if expected == nil then
					fail(tostring(value))
				end
				check_error(expected, value, {})
			elseif expected ~= nil then
				fail(`got {enc(value)}, expected error {enc(expected)}`)
			else
				local want = J.get(case, "expect")
				if want == nil then
					want = J.NULL
				end
				-- Cases without a version state v0.9 results, where validators return a plain boolean.
				if type(want) == "boolean" and J.is_object(value) and version(case) ~= "1.0" then
					value = value.valid
				end
				if not J.equal(want, value) then
					fail(`got {enc(value)}, expected {enc(want)}`)
				end
			end
		end)
	end
	return r
end

local function actions_suite(): any
	local r = report()
	for _, case in load_suite("actions") do
		if version(case) ~= "1.0" then
			r:skip(case, "v0.9 action shape (`path` bindings)")
			continue
		end
		r:run(case, function(case)
			local surface_id = J.get(case, "surfaceId")
			if type(surface_id) ~= "string" then
				surface_id = "main"
			end
			local processor = processor_for(case, P.RELAXED)
			local create = J.obj(
				"version",
				"1.0",
				"createSurface",
				J.obj(
					"surfaceId",
					surface_id,
					"catalogId",
					C.BASIC_CATALOG_ID,
					"dataModel",
					J.get(case, "dataModel") or J.object()
				)
			)
			local err = processor:process(create)
			if err then
				fail(tostring(err))
			end
			local path = J.get(case, "scope")
			if type(path) ~= "string" then
				path = "/"
			end
			local scope
			local list, index = string.match(path, "^(.*)/([^/]*)$")
			if list and path ~= "/" and string.find(index, "^%d+$") then
				scope = Ev.item_scope(Ev.root_scope(), list, tonumber(index) :: number)
			else
				scope = { path = path, indices = {} }
			end
			local source = J.get(case, "sourceComponentId")
			if type(source) ~= "string" then
				source = "source"
			end
			local action = case.actionPayload
			local event, problem
			local call = J.get(action, "functionCall")
			if J.get(case, "userActivation") == false and J.is_object(call) then
				-- A function call outside a user gesture evaluates like a binding.
				local surface = processor:surface(surface_id)
				local env = processor:env(surface)
				local ok, result = E.try(env.call, env, call, scope, "Binding", nil)
				if not ok then
					problem = E.with_surface(result, surface_id)
				end
			else
				event, problem = processor:run_action(surface_id, source, action, scope, J.get(case, "metadata"))
			end
			local outbound = processor:drain_outbox()
			local expected = expect_error_of(case)
			if problem then
				if expected == nil then
					fail(tostring(problem))
				end
				check_error(expected, problem, outbound)
			elseif expected ~= nil then
				fail(`dispatched {enc(event and event.name)}, expected error {enc(expected)}`)
			else
				local dispatched = J.get(case, "expectDispatched")
				if dispatched == nil then
					dispatched = J.NULL
				end
				if event == nil and dispatched == J.NULL then
					-- nothing sent, as expected
				elseif event ~= nil and J.is_object(dispatched) then
					local sent = Msg.to_json(Msg.action(event)).action
					for _, key in J.keys(dispatched) do
						local actual
						if key == "timestampIso8601" then
							actual = type(sent.timestamp) == "string" and string.sub(sent.timestamp, -1) == "Z"
						else
							actual = sent[key]
							if actual == nil then
								actual = J.NULL
							end
						end
						if not J.equal(dispatched[key], actual) then
							fail(`{key} is {enc(actual)}, expected {enc(dispatched[key])}`)
						end
					end
				else
					fail(`dispatched {enc(event and Msg.to_json(Msg.action(event)))}, expected {enc(dispatched)}`)
				end
			end
			local model = J.get(case, "expectDataModel")
			if model ~= nil then
				local actual = processor:surface(surface_id).data.root
				if not J.equal(model, actual) then
					fail(`data model {enc(actual)}, expected {enc(model)}`)
				end
			end
		end)
	end
	return r
end

-- SKIP entries that match no case.
local function stale_skips(): { string }
	local names = {}
	for _, suite in { "functions", "message_processor_v1_0", "error_responses", "actions" } do
		for _, case in load_suite(suite) do
			names[J.get(case, "name") or ""] = true
		end
	end
	local stale = {}
	for name in SKIP do
		if not names[name] then
			table.insert(stale, name)
		end
	end
	table.sort(stale)
	return stale
end

-- ---- Example streams and fixtures (examples.rs, horizon_catalog.rs) ----

local function replay(name: string, processor, messages: any): (number?, string?)
	local err = processor:process(messages)
	if err then
		return nil, `{name}: {describe(err)}`
	end
	local count = 0
	for _, surface in processor.surfaces do
		for _, instance in processor:instances(surface) do
			local resolved = processor:resolve(surface, instance.id, instance.scope)
			if resolved == nil then
				return nil, `{name}: {instance.key} missing`
			end
			if #resolved.errors > 0 then
				return nil, `{name}: {instance.key}: {tostring(resolved.errors[1])}`
			end
			count += 1
		end
	end
	for _, message in processor:drain_outbox() do
		if message.type == "error" then
			return nil, `{name}: reported {tostring(message.error)}`
		end
	end
	return count, nil
end

local function examples_suite(): any
	local r = report()
	-- The incremental examples stream components before their parents arrive:
	-- completeness is checked at the end.
	local progressive = {
		allow_orphan_components = true,
		allow_dangling_references = true,
		allow_missing_root = true,
		allow_unknown_elements = false,
		max_depth = 64,
	}
	local names = {}
	for name in examples do
		if string.sub(name, -5) == ".json" then
			table.insert(names, name)
		end
	end
	table.sort(names)
	for _, name in names do
		r:run(J.obj("name", name), function()
			local config = if string.find(name, "incremental", 1, true) then progressive else P.STRICT
			local processor = P.new():with_validation(config)
			local example = J.decode(examples[name])
			local count, problem = replay(name, processor, example.messages)
			if problem then
				fail(problem)
			end
			if (count :: number) == 0 then
				fail(`{name} rendered nothing`)
			end
		end)
	end
	r:run(J.obj("name", "contact_form_example.jsonl"), function()
		local processor = P.new():with_validation(P.STRICT)
		local lines = {}
		for _, line in string.split(examples["contact_form_example.jsonl"], "\n") do
			if string.find(line, "%S") then
				table.insert(lines, line)
			end
		end
		for i = 1, #lines - 1 do
			local errors = processor:process_str(lines[i])
			if #errors > 0 then
				fail(`{lines[i]}: {describe(errors[1])}`)
			end
		end
		local surface = processor:surface("contact_form_1")
		if surface == nil then
			fail("surface not created")
		end
		if surface.data:get("/contact/firstName") ~= "John" then
			fail("/contact/firstName is not John")
		end
		local instances = processor:instances(surface)
		local submit = false
		for _, instance in instances do
			submit = submit or instance.key == "submit_button"
			local resolved = processor:resolve(surface, instance.id, instance.scope)
			if #resolved.errors > 0 then
				fail(`{instance.id}: {tostring(resolved.errors[1])}`)
			end
		end
		if not submit then
			fail("no submit_button")
		end
		local errors = processor:process_str(lines[#lines])
		if #errors > 0 or processor:surface("contact_form_1") ~= nil then
			fail("the last line didn't delete the surface")
		end
	end)
	return r
end

local function fixtures_suite(): any
	local r = report()
	local names = {}
	for name in fixtures do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		r:run(J.obj("name", name), function()
			local catalog = if name == "basic-catalog-all.json" then C.basic() else C.horizon()
			local processor = P.new({ catalog }):with_validation(P.STRICT)
			local count, problem = replay(name, processor, J.decode(fixtures[name]))
			if problem then
				fail(problem)
			end
			if (count :: number) <= 1 then
				fail(`{name} renders nothing`)
			end
		end)
	end
	return r
end

-- ---- Run ----

local runs = {
	{ "data_model", data_model_suite },
	{ "data_context", data_context_suite },
	{ "expressions", expressions_suite },
	{ "message_processor_v1_0", function()
		return suite_of_processor_cases("message_processor_v1_0")
	end },
	{ "data_model_pointers", function()
		return suite_of_processor_cases("data_model_pointers")
	end },
	{ "data_deletion", function()
		return suite_of_processor_cases("data_deletion")
	end },
	{ "index_function", function()
		return suite_of_processor_cases("index_function")
	end },
	{ "validation_result", function()
		return suite_of_processor_cases("validation_result")
	end },
	{ "reserved_keys", function()
		return suite_of_processor_cases("reserved_keys")
	end },
	{ "composition_constraints", function()
		return suite_of_processor_cases("composition_constraints")
	end },
	{ "error_responses", function()
		return suite_of_processor_cases("error_responses")
	end },
	{ "functions", functions_suite },
	{ "actions", actions_suite },
	{ "examples", examples_suite },
	{ "fixtures", fixtures_suite },
}

local results = {}
for _, entry in runs do
	local name, run = entry[1], entry[2]
	local ok, r = pcall(run)
	if ok then
		table.insert(results, { suite = name, passed = r.passed, skipped = r.skipped, failed = r.failed })
	else
		table.insert(results, { suite = name, passed = 0, skipped = {}, failed = { `suite crashed: {tostring(r)}` } })
	end
end
table.insert(results, { suite = "skip_list", passed = 0, skipped = {}, failed = stale_skips() })

ui.state("results", results)

return ui.text { "A2UI conformance", id = "a2ui-conformance" }
