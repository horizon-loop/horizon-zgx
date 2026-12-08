--!nonstrict
-- The parser: text to a parse result, whole or streamed chunk by chunk
-- (lang-core `parser/parser.ts`, horizon-gpui lang/parser.rs).
--
-- A parse result is `{ root?, root_expression?, meta, state, queries,
-- mutations }`:
--   root             the entry's element
--   root_expression  set when the entry picks a component at run time (`root = $t ? A : B`)
--   meta             `{ incomplete, unresolved, orphaned, statement_count, errors }`
--   state            `$variable` defaults (an object, `$name` → value)
--   queries          `{ statement_id, tool?, args?, defaults?, refresh?, deps, wait_for }`
--   mutations        `{ statement_id, tool?, args? }`

local A = require("./ast")
local B = require("./builtins")
local Ev = require("./evaluator")
local L = require("./lexer")
local M = require("./materialize")
local V = require("./value")
local VA = require("./validation")
local X = require("./expressions")

local P = {}

local byte, sub, find = string.byte, string.sub, string.find

local function empty_result(incomplete: boolean): any
	return {
		root = nil,
		root_expression = nil,
		meta = { incomplete = incomplete, unresolved = {}, orphaned = {}, statement_count = 0, errors = {} },
		state = V.obj(),
		queries = {},
		mutations = {},
	}
end

-- The program has an entry to draw.
function P.has_root(result: any): boolean
	return result.root ~= nil or result.root_expression ~= nil
end

-- ---- Statements ----

-- Statements by name in first-seen order; a later one of the same name replaces it in place.
local function stmt_map(): any
	return { order = {}, index = {} }
end

local function map_set(m: any, stmt: any)
	local at = m.index[stmt.id]
	if at then
		m.order[at] = stmt
	else
		table.insert(m.order, stmt)
		m.index[stmt.id] = #m.order
	end
end

local function map_get(m: any, id: string): any
	local at = m.index[id]
	return at and m.order[at]
end

local function map_clone(m: any): any
	return { order = table.clone(m.order), index = table.clone(m.index) }
end

-- Every component call gets an id: the statement's own call its name, an
-- inline one `name.n` in walk order.
local function stamp(node: any, id: string, counter: { number }, root: boolean)
	if M.is_component_call(node) then
		if root then
			node.component_id = id
		else
			node.component_id = `{id}.{counter[1]}`
			counter[1] += 1
		end
	end
	local t = node.t
	if t == "Comp" then
		for _, a in node.args do
			stamp(a, id, counter, false)
		end
	elseif t == "Arr" then
		for _, e in node.els do
			stamp(e, id, counter, false)
		end
	elseif t == "Obj" then
		for _, pair in node.entries do
			stamp(pair[2], id, counter, false)
		end
	elseif t == "BinOp" then
		stamp(node.left, id, counter, false)
		stamp(node.right, id, counter, false)
	elseif t == "Unary" then
		stamp(node.operand, id, counter, false)
	elseif t == "Ternary" then
		stamp(node.cond, id, counter, false)
		stamp(node["then"], id, counter, false)
		stamp(node["else"], id, counter, false)
	elseif t == "Member" then
		stamp(node.obj, id, counter, false)
	elseif t == "Index" then
		stamp(node.obj, id, counter, false)
		stamp(node.index, id, counter, false)
	elseif t == "Assign" then
		stamp(node.value, id, counter, false)
	end
end

-- A statement: `{ kind = "value" | "state" | "query" | "mutation", id, expr, args? }`.
local function classify(raw: any): any
	local expr = X.parse(raw.tokens)
	stamp(expr, raw.id, { 0 }, true)
	if expr.t == "Comp" and expr.name == "Query" then
		return { kind = "query", id = raw.id, args = expr.args, expr = expr }
	elseif expr.t == "Comp" and expr.name == "Mutation" then
		return { kind = "mutation", id = raw.id, args = expr.args, expr = expr }
	elseif raw.state then
		return { kind = "state", id = raw.id, expr = expr }
	end
	return { kind = "value", id = raw.id, expr = expr }
end

-- The `$variables` an expression reads.
local function state_refs(node: any): { string }
	local refs = {}
	A.walk(node, function(n)
		if n.t == "StateRef" and table.find(refs, n.n) == nil then
			table.insert(refs, n.n)
		end
	end)
	return refs
end

-- The queries whose results these expressions read.
local function query_reads(nodes: { any }): { string }
	local reads = {}
	for _, node in nodes do
		A.walk(node, function(n)
			if n.t == "RuntimeRef" and n.ref_type == "query" and table.find(reads, n.n) == nil then
				table.insert(reads, n.n)
			end
		end)
	end
	return reads
end

-- Queries that read each other's results, around a loop: each loop, members in statement order.
local function query_cycles(queries: { any }): { { string } }
	local order, reads = {}, {}
	for i, q in queries do
		order[q.statement_id] = i
		reads[q.statement_id] = q.wait_for
	end
	local done, path, cycles = {}, {}, {}
	local function visit(id: string)
		table.insert(path, id)
		for _, dep in reads[id] do
			local at = table.find(path, dep)
			if at then
				local cycle = table.move(path, at, #path, 1, {})
				table.sort(cycle, function(a, b)
					return order[a] < order[b]
				end)
				table.insert(cycles, cycle)
			elseif reads[dep] ~= nil and not done[dep] then
				visit(dep)
			end
		end
		table.remove(path)
		done[id] = true
	end
	for _, q in queries do
		if not done[q.statement_id] then
			visit(q.statement_id)
		end
	end
	return cycles
end

-- Every call in the expression is a built-in function such as `@Count`.
local function only_builtin_functions(node: any): boolean
	local ok = true
	A.walk(node, function(n)
		if n.t == "Comp" and not B.is_builtin_function(n.name) then
			ok = false
		end
	end)
	return ok
end

-- A state default: evaluated once with the defaults above it; one that calls
-- a library function or action is null.
local function state_default(value: any, declared: any): any
	local k = V.kind(value)
	if k == "ast" then
		if not only_builtin_functions(value) then
			return V.NULL
		end
		local cx = Ev.with(Ev.empty(), {
			get_state = function(name: string)
				local v = declared.map[name]
				if v == nil or V.is_nullish(v) then
					return V.NULL
				end
				return v
			end,
		})
		return Ev.evaluate(value, cx, nil)
	elseif k == "arr" then
		local items = table.create(#value)
		for i = 1, #value do
			items[i] = state_default(value[i], declared)
		end
		return V.arr(items)
	elseif k == "obj" then
		local o = V.obj()
		for _, key in value.keys do
			V.set(o, key, state_default(value.map[key], declared))
		end
		return o
	end
	return value
end

-- Follows references to the entry's value: a component call that did not render was dropped by validation.
local function resolves_to_component_call(node: any, syms: { [string]: any }): boolean
	local seen = {}
	while node ~= nil and node.t == "Ref" do
		if seen[node.n] then
			break
		end
		seen[node.n] = true
		node = syms[node.n]
	end
	return node ~= nil and M.is_component_call(node)
end

local function contains_component(node: any): boolean
	local found = false
	A.walk(node, function(n)
		if M.is_component_call(n) then
			found = true
		end
	end)
	return found
end

local function build_result(stmts: any, incomplete: boolean, count: number, lib: any, partial_ref: any): any
	local cat = lib.catalog
	local root_name = lib.root
	local entry, fallback = nil, false
	if map_get(stmts, "root") then
		entry = "root"
	else
		for _, s in stmts.order do
			if s.kind == "value" and M.is_component_call(s.expr) and s.expr.name == root_name then
				entry, fallback = s.id, true
				break
			end
		end
	end
	local syms = {}
	local unreached, unreached_set = {}, {}
	for _, s in stmts.order do
		syms[s.id] = s.expr
		if s.kind == "value" and s.id ~= entry then
			table.insert(unreached, s.id)
			unreached_set[s.id] = true
		end
	end
	local cx = M.ctx(syms, cat, incomplete)
	cx.unreached, cx.unreached_set = unreached, unreached_set
	cx.checks.statement = entry

	local root, root_expression = nil, nil
	if entry then
		local v = M.materialize_value(syms[entry], cx)
		if V.is_el(v) then
			root = M.with_statement_id(v, entry)
		elseif V.is_ast(v) and contains_component(v) then
			root_expression = v
		end
	end

	-- Statements: state defaults, queries and mutations.
	local state = V.obj()
	local queries, mutations = {}, {}
	for _, s in stmts.order do
		if s.kind == "state" then
			local v = M.materialize_value(s.expr, cx)
			V.set(state, s.id, state_default(v, state))
		elseif s.kind == "query" or s.kind == "mutation" then
			local args = M.with_statement(cx, s.id, function()
				local out = table.create(#s.args)
				for i, a in s.args do
					out[i] = M.materialize_expr(a, cx)
				end
				return out
			end)
			if s.kind == "query" then
				table.insert(queries, {
					statement_id = s.id,
					deps = if args[2] then state_refs(args[2]) else {},
					wait_for = query_reads({ args[1], args[2] }),
					tool = args[1],
					args = args[2],
					defaults = args[3],
					refresh = args[4],
				})
			else
				table.insert(mutations, { statement_id = s.id, tool = args[1], args = args[2] })
			end
		end
	end
	for _, cycle in query_cycles(queries) do
		M.with_statement(cx, cycle[1], function()
			VA.push(cx.checks, "Query", "", { kind = "QueryCycle", cycle = cycle })
			return nil
		end)
	end
	-- A `$variable` used but not declared is declared null.
	for _, s in stmts.order do
		local nodes = if s.kind == "state" or s.kind == "value" then { s.expr } else s.args
		for _, node in nodes do
			for _, dep in state_refs(node) do
				if partial_ref and partial_ref.name == dep and partial_ref.stmts[s] then
					continue
				end
				if state.map[dep] == nil then
					V.set(state, dep, V.NULL)
				end
			end
		end
	end

	cx.checks.statement = entry
	local component = root_name or ""
	if entry == nil then
		VA.push(cx.checks, component, "", { kind = "NoRoot", reason = "missing" })
	elseif root == nil and root_expression == nil and not resolves_to_component_call(syms[entry], syms) then
		VA.push(cx.checks, component, "", { kind = "NoRoot", reason = "not_component" })
	elseif fallback then
		VA.push(cx.checks, component, "", { kind = "NoRoot", reason = if root then "fallback" else "missing" })
	end
	return {
		root = root,
		root_expression = root_expression,
		meta = {
			incomplete = incomplete,
			unresolved = cx.unres,
			orphaned = if entry then M.unreached(cx) else {},
			statement_count = count,
			errors = cx.checks.errors,
		},
		state = state,
		queries = queries,
		mutations = mutations,
	}
end

-- ---- Preprocessing ----

-- `^\s*\$?[A-Za-z_]\w*\s*=(?!=)`: text that starts a statement.
local function statement_start(text: string): boolean
	local rest = V.trim_start(text)
	if byte(rest, 1) == 36 then -- $
		rest = sub(rest, 2)
	end
	if not L.is_ident_start(byte(rest, 1)) then
		return false
	end
	local i = 2
	while L.is_ident(byte(rest, i)) do
		i += 1
	end
	rest = V.trim_start(sub(rest, i))
	return byte(rest, 1) == 61 and byte(rest, 2) ~= 61
end
P.statement_start = statement_start

-- `^[ \t]*```[ \t]*([\w.+-]*)[ \t]*(.*?)[ \t]*\r?$`: a fence line's tag and the rest of the line.
local function fence_line(line: string): (string?, string?)
	local rest = string.match(line, "^[ \t]*```(.*)$")
	if rest == nil then
		return nil, nil
	end
	rest = string.gsub(rest, "^[ \t]+", "")
	local tag = string.match(rest, "^[%w_.+%-]*") :: string
	rest = sub(rest, #tag + 1)
	rest = string.gsub(rest, "^[ \t]+", "")
	rest = string.gsub(rest, "\r$", "")
	rest = string.gsub(rest, "[ \t]+$", "")
	rest = string.gsub(rest, "\r$", "")
	rest = string.gsub(rest, "[ \t]+$", "")
	return tag, rest
end

local function opener_code(tag: string, rest: string): string?
	if statement_start(rest) then
		return rest
	end
	if tag ~= "" and byte(rest, 1) == 61 and byte(rest, 2) ~= 61 then
		return `{tag} {rest}`
	end
	return nil
end

local function scan_code(line: string, state: any)
	local i, n = 1, #line
	while i <= n do
		local c = byte(line, i)
		if state.open then
			if c == 92 then
				i += 1
			elseif c == 34 then
				state.open = false
			end
		elseif c == 34 then
			state.open = true
		elseif c == 40 or c == 91 or c == 123 then
			state.depth += 1
		elseif (c == 41 or c == 93 or c == 125) and state.depth > 0 then
			state.depth -= 1
		end
		i += 1
	end
end

-- A block's first code line (after blank and comment lines) starts a statement.
local function starts_program(block: string): boolean
	local rest = block
	while true do
		local trimmed = V.trim_start(rest)
		if sub(trimmed, 1, 2) == "//" or sub(trimmed, 1, 1) == "#" then
			local nl = find(trimmed, "\n", 1, true)
			if nl then
				rest = sub(trimmed, nl + 1)
				continue
			end
		end
		break
	end
	return statement_start(rest)
end

-- The program from markdown code fences, or the input when no fence holds
-- one (lang-core `stripFences`).
function P.strip_fences(input: string): string
	if find(input, "```", 1, true) == nil then
		return input
	end
	local blocks, outside = {}, {}
	local body = nil
	local script = false
	local scan = { open = false, depth = 0 }
	for _, line in string.split(input, "\n") do
		local tag, rest
		if not scan.open then
			tag, rest = fence_line(line)
		end
		if tag == nil then
			if script then
				continue
			end
			if body then
				table.insert(body, line)
			else
				table.insert(outside, line)
			end
			if scan.open or scan.depth > 0 or body ~= nil or statement_start(line) then
				scan_code(line, scan)
			end
			continue
		end
		scan.depth = 0
		if body then
			if not script then
				table.insert(blocks, table.concat(body, "\n"))
			end
			body = nil
			script = false
			continue
		end
		if find(rest, "```", 1, true) then
			continue
		end
		local code = opener_code(tag, rest)
		script = string.lower(tag) == "openui-js"
		body = if code then { code } else {}
	end
	if body and not script then
		table.insert(blocks, table.concat(body, "\n"))
	end
	for _, b in blocks do
		if starts_program(b) then
			return table.concat(blocks, "\n")
		end
	end
	local unfenced = false
	for _, l in outside do
		if statement_start(l) then
			unfenced = true
			break
		end
	end
	local all_blank = true
	for _, b in blocks do
		if V.trim(b) ~= "" then
			all_blank = false
			break
		end
	end
	if unfenced or all_blank then
		return table.concat(outside, "\n")
	end
	return table.concat(blocks, "\n")
end

-- `//` and `#` line comments outside strings removed (lang-core `stripComments`).
local function strip_comments(input: string): string
	if find(input, "#", 1, true) == nil and find(input, "//", 1, true) == nil then
		return input
	end
	local quote = nil
	local out = {}
	for _, line in string.split(input, "\n") do
		local i, n = 1, #line
		local cut = nil
		while i <= n do
			local c = byte(line, i)
			if quote then
				if c == 92 and i + 1 <= n then
					i += 2
					continue
				end
				if c == quote then
					quote = nil
				end
				i += 1
				continue
			end
			if c == 34 or c == 39 then
				quote = c
				i += 1
				continue
			end
			if (c == 47 and byte(line, i + 1) == 47) or c == 35 then
				cut = i
				break
			end
			i += 1
		end
		table.insert(out, if cut then V.trim_end(sub(line, 1, cut - 1)) else line)
	end
	return table.concat(out, "\n")
end

-- Fences and comments stripped, whitespace trimmed.
local function preprocess(input: string): string
	return V.trim(strip_comments(P.strip_fences(V.trim(input))))
end

-- Parses a whole program with library `lib`.
function P.parse(input: string, lib: any): any
	local trimmed = preprocess(input)
	if trimmed == "" then
		return empty_result(true)
	end
	local text, incomplete = L.auto_close(trimmed)
	local raws = L.split(L.tokenize(text))
	if #raws == 0 then
		return empty_result(incomplete)
	end
	local m = stmt_map()
	for _, raw in raws do
		map_set(m, classify(raw))
	end
	return build_result(m, incomplete, #m.order, lib, nil)
end

-- ---- Streaming ----

-- `/\$\w+$/`: a `$name` at the very end.
local function trailing_state_var(text: string): string?
	return string.match(text, "(%$[%w_]+)$")
end

-- `tail` occurs in `text` not followed by a word character.
local function appears_whole(text: string, tail: string): boolean
	local from = 1
	while true do
		local at = find(text, tail, from, true)
		if at == nil then
			return false
		end
		if not L.is_ident(byte(text, at + #tail)) then
			return true
		end
		from = at + 1
	end
end

local StreamParser = {}
StreamParser.__index = StreamParser

-- A parser fed one chunk at a time: completed statements are parsed once
-- and kept, the pending tail is parsed again with each chunk (lang-core
-- `createStreamParser`).
function P.stream(lib: any): any
	return setmetatable({
		lib = lib,
		buf = "",
		cleaned = "",
		completed_end = 1,
		completed = stmt_map(),
		completed_count = 0,
	}, StreamParser)
end

-- The text so far.
function StreamParser:text(): string
	return self.buf
end

-- Appends a chunk; `complete` once the stream has ended.
function StreamParser:push(chunk: string, complete: boolean): any
	self.buf ..= chunk
	return self:result(complete)
end

-- The whole text so far: appended when it extends the last text, otherwise
-- the parser starts over.
function StreamParser:set(full: string, complete: boolean): any
	if #full < #self.buf or sub(full, 1, #self.buf) ~= self.buf then
		self:reset()
	end
	self.buf = full
	return self:result(complete)
end

function StreamParser:reset()
	self.buf = ""
	self.cleaned = ""
	self.completed_end = 1
	self.completed = stmt_map()
	self.completed_count = 0
end

function StreamParser:_add(text: string)
	local t = V.trim(text)
	if t == "" then
		return
	end
	for _, raw in L.split(L.tokenize(t)) do
		map_set(self.completed, classify(raw))
		self.completed_count += 1
	end
end

function StreamParser:_refresh_cleaned()
	local nxt = preprocess(self.buf)
	local prefix_end = math.min(self.completed_end - 1, #self.cleaned)
	if sub(nxt, 1, prefix_end) ~= sub(self.cleaned, 1, prefix_end) then
		self.completed_end = 1
		self.completed = stmt_map()
		self.completed_count = 0
	end
	self.cleaned = nxt
end

-- Completes the statements that end in the new text; returns where the pending one starts.
function StreamParser:_scan(): number
	local depth, ternary = 0, 0
	local quote = nil
	local esc = false
	local stmt_start = self.completed_end
	local cleaned = self.cleaned
	local n = #cleaned
	local i = self.completed_end
	while i <= n do
		local c = byte(cleaned, i)
		if esc then
			esc = false
		elseif c == 92 and quote then
			esc = true
		elseif quote then
			if c == quote then
				quote = nil
			end
		elseif c == 34 or c == 39 then
			quote = c
		elseif c == 40 or c == 91 or c == 123 then
			depth += 1
		elseif c == 41 or c == 93 or c == 125 then
			if depth > 0 then
				depth -= 1
			end
		elseif c == 63 and depth == 0 then -- ?
			ternary += 1
		elseif c == 58 and depth == 0 and ternary > 0 then -- :
			ternary -= 1
		elseif c == 10 and depth == 0 and ternary == 0 then
			local peek = i + 1
			while true do
				local b = byte(cleaned, peek)
				if b == 32 or b == 9 or b == 13 or b == 10 then
					peek += 1
				else
					break
				end
			end
			local b = byte(cleaned, peek)
			if b == 63 or (b == 58 and ternary > 0) then
				i += 1
				continue
			end
			local t = V.trim(sub(cleaned, stmt_start, i - 1))
			if t ~= "" then
				self:_add(t)
			end
			stmt_start = i + 1
			self.completed_end = i + 1
		end
		i += 1
	end
	return stmt_start
end

-- The result so far; `complete` once the stream has ended.
function StreamParser:result(complete: boolean): any
	self:_refresh_cleaned()
	local pending_start = self:_scan()
	local pending = V.trim(sub(self.cleaned, pending_start))
	if pending == "" then
		if self.completed_count == 0 then
			return empty_result(true)
		end
		return build_result(self.completed, false, self.completed_count, self.lib, nil)
	end
	local closed, incomplete = L.auto_close(pending)
	local raws = L.split(L.tokenize(closed))
	if #raws == 0 then
		if self.completed_count == 0 then
			return empty_result(incomplete)
		end
		return build_result(self.completed, incomplete, self.completed_count, self.lib, nil)
	end
	local all = map_clone(self.completed)
	local pending_stmts = {}
	for _, raw in raws do
		if map_get(self.completed, raw.id) and incomplete then
			continue
		end
		local stmt = classify(raw)
		map_set(all, stmt)
		pending_stmts[stmt] = true
	end
	-- A `$name` ending the raw text may still be growing: skipped unless the
	-- stream is complete or the name already appears whole in the pending text.
	local partial_ref = nil
	if not complete then
		local tail = trailing_state_var(self.buf)
		if
			tail
			and sub(pending, -#tail) == tail
			and not appears_whole(sub(pending, 1, #pending - #tail), tail)
		then
			partial_ref = { name = tail, stmts = pending_stmts }
		end
	end
	return build_result(all, incomplete, self.completed_count + #raws, self.lib, partial_ref)
end

P.StreamParser = StreamParser

return table.freeze(P)
