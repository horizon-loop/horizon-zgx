--!nonstrict
-- `Query` and `Mutation` tool calls (lang-core `runtime/queryManager.ts`,
-- horizon-gpui lang/queries.rs), without an async runtime: a fetch is a tool
-- call `{ id, tool, args }` the host runs, and its answer comes back through
-- `complete(id, ok, data_or_failure)`.
--
-- A failure is `{ kind = "not_found", available = { … } }`,
-- `{ kind = "mcp", text }` or `{ kind = "failed", text }`.

local E = require("./error")
local Ev = require("./evaluator")
local V = require("./value")

local NULL = V.NULL

local Q = {}
Q.__index = Q

-- `JSON.stringify` with sorted keys at every level; undefined, NaN and the infinities kept apart.
local function stable(v: any): string
	local t = type(v)
	if v == V.UNDEF or v == nil then
		return '"__undefined__"'
	elseif v == NULL then
		return "null"
	elseif t == "number" then
		if v ~= v then
			return '"__NaN__"'
		elseif v == math.huge then
			return '"__Inf__"'
		elseif v == -math.huge then
			return '"__-Inf__"'
		end
		return V.js_number_string(v)
	elseif t == "boolean" then
		return if v then "true" else "false"
	elseif t == "string" then
		return V.json_string(v)
	end
	local k = v.k
	if k == "arr" then
		local parts = table.create(#v)
		for i = 1, #v do
			parts[i] = stable(v[i])
		end
		return "[" .. table.concat(parts, ",") .. "]"
	elseif k == "obj" then
		local keys = table.clone(v.keys)
		table.sort(keys)
		local parts = table.create(#keys)
		for i, key in keys do
			parts[i] = V.json_string(key) .. ":" .. stable(v.map[key])
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return stable(V.from_json(V.to_json(v)))
end

local function cache_key(tool: string, args: any, deps: any): string
	local tail = if deps ~= nil then "::" .. stable(deps) else ""
	return `{tool}::{stable(args)}{tail}`
end

local function status(s: string): any
	return V.obj_of("status", s)
end

-- `{status: "idle"}`; after a tool change `{status: "idle", data: null, error: null}`.
local function idle(full: boolean): any
	if full then
		return V.obj_of("status", "idle", "data", NULL, "error", NULL)
	end
	return status("idle")
end

-- One message's queries and mutations; `has_tools`: a host runs them.
function Q.new(has_tools: boolean): any
	return setmetatable({
		has_tools = has_tools,
		queries = {}, -- { { id, entry } } in order
		mutations = {}, -- { { id, entry } } in order
		cache = {},
		statements = {},
		nodes = {},
		seen = {},
		outbox = {},
		pending = {},
		next_id = 0,
		disposed = false,
		generation = 0,
		changed = false,
	}, Q)
end

-- Drops every cached result and pending call (a new tool provider).
function Q:reset(has_tools: boolean)
	local fresh = Q.new(has_tools)
	for k in self do
		self[k] = nil
	end
	for k, v in fresh do
		self[k] = v
	end
end

local function find(list: { any }, id: string): any
	for _, pair in list do
		if pair[1] == id then
			return pair[2]
		end
	end
	return nil
end

function Q:query(id: string): any
	return find(self.queries, id)
end

function Q:mutation(id: string): any
	return find(self.mutations, id)
end

-- The answer, or the previous one while refetching; nil before the first.
function Q:data(id: string): any
	local q = self:query(id)
	if q == nil then
		return nil
	end
	local entry = self.cache[q.key]
	local data = entry and entry.data
	if data ~= nil or q.prev_key == nil then
		return data
	end
	local prev = self.cache[q.prev_key]
	return prev and prev.data
end

-- A query's value: its answer, else its defaults; null for an unknown query.
function Q:result(id: string): any
	local q = self:query(id)
	if q == nil then
		return NULL
	end
	local data = self:data(id)
	if data ~= nil then
		return data
	end
	return q.defaults
end

-- A mutation's `{status, data, error}`, or nil for an unknown one.
function Q:mutation_result(id: string): any
	local m = self:mutation(id)
	return m and m.result
end

-- What a reference reads: a mutation's result, else a query's.
function Q:resolve(id: string): any
	local m = self:mutation_result(id)
	if m ~= nil then
		return m
	end
	return self:result(id)
end

function Q:_snapshot(): { [string]: any }
	local out = {}
	for _, pair in self.queries do
		out[pair[1]] = self:result(pair[1])
	end
	for _, pair in self.mutations do
		out[pair[1]] = pair[2].result
	end
	return out
end

function Q:_pending_query(id: string, seen: { [string]: boolean }): boolean
	local q = self:query(id)
	if q == nil or seen[id] then
		return false
	end
	seen[id] = true
	if q.loading then
		return true
	end
	if q.waiting then
		for _, d in q.wait_for do
			if self:_pending_query(d, seen) then
				return true
			end
		end
	end
	return false
end

-- A query is loading or waiting on one that is.
function Q:is_loading(): boolean
	for _, pair in self.queries do
		if self:_pending_query(pair[1], {}) then
			return true
		end
	end
	return false
end

-- Query errors, then mutation errors.
function Q:errors(): { any }
	local out = {}
	for _, pair in self.queries do
		if pair[2].error then
			table.insert(out, pair[2].error)
		end
	end
	for _, pair in self.mutations do
		if pair[2].error then
			table.insert(out, pair[2].error)
		end
	end
	return out
end

-- The failed queries.
function Q:failed(): { string }
	local out = {}
	for _, pair in self.queries do
		if pair[2].error then
			table.insert(out, pair[1])
		end
	end
	return out
end

-- The tool calls to run.
function Q:take_calls(): { any }
	local out = self.outbox
	self.outbox = {}
	return out
end

-- Whether a result a reader sees changed since the last call.
function Q:take_changed(): boolean
	local c = self.changed
	self.changed = false
	return c
end

-- The queries that poll: `{ { id, seconds } }`.
function Q:polling(): { any }
	local out = {}
	for _, pair in self.queries do
		if pair[2].refresh > 0 then
			table.insert(out, { pair[1], pair[2].refresh })
		end
	end
	return out
end

-- `env`: `{ get_state, functions, actions }`.
function Q:_node(stmt: any, env: any): any
	local snapshot = self:_snapshot()
	local cx = {
		get_state = env.get_state,
		resolve_ref = function(name: string)
			local v = snapshot[name]
			return if v == nil then NULL else v
		end,
		functions = env.functions,
		actions = env.actions,
	}
	local tool = ""
	if stmt.tool then
		local v = Ev.evaluate(stmt.tool, cx, nil)
		tool = if type(v) == "string" then v else V.js_string(v)
	end
	local deps = V.obj()
	for _, d in stmt.deps do
		V.set(deps, d, env.get_state(d))
	end
	return {
		statement_id = stmt.statement_id,
		tool = tool,
		args = if stmt.args then Ev.evaluate(stmt.args, cx, nil) else NULL,
		defaults = if stmt.defaults then Ev.evaluate(stmt.defaults, cx, nil) else NULL,
		deps = if #deps.keys > 0 then deps else nil,
		refresh = if stmt.refresh then V.to_number(Ev.evaluate(stmt.refresh, cx, nil)) else 0,
		wait_for = stmt.wait_for,
	}
end

function Q:_build(stmt: any, env: any): any
	local reads = {}
	for _, id in stmt.wait_for do
		table.insert(reads, { id, self:data(id) })
	end
	local node = self:_node(stmt, env)
	self.seen[stmt.statement_id] = reads
	self.nodes[stmt.statement_id] = node
	return node
end

-- Runs the program's queries: each with its current args, a reader of
-- another query once that one has a result (lang-core `evaluateStatements`).
function Q:evaluate_statements(statements: { any }, env: any)
	if self.disposed then
		return
	end
	self.statements = statements
	self.nodes = {}
	self.seen = {}
	local nodes = {}
	for _, s in statements do
		table.insert(nodes, self:_build(s, env))
	end
	self:_apply(nodes)
	self:_reevaluate_readers(env)
end

function Q:_reevaluate_readers(env: any)
	for _ = 0, #self.statements do
		if self.disposed then
			return
		end
		local stale = {}
		local any = false
		for i, s in self.statements do
			local reads = self.seen[s.statement_id]
			local is_stale = false
			for _, id in s.wait_for do
				local before = nil
				if reads then
					for _, r in reads do
						if r[1] == id then
							before = r[2]
							break
						end
					end
				end
				local now = self:data(id)
				if (now == nil) ~= (before == nil) or (now ~= nil and not V.same(now, before)) then
					is_stale = true
					break
				end
			end
			stale[i] = is_stale
			any = any or is_stale
		end
		if not any then
			return
		end
		local nodes = {}
		for i, s in self.statements do
			table.insert(nodes, if stale[i] then self:_build(s, env) else self.nodes[s.statement_id])
		end
		self:_apply(nodes)
	end
end

function Q:_apply(nodes: { any })
	if self.disposed then
		return
	end
	local active = {}
	for _, n in nodes do
		active[n.statement_id] = true
	end
	local removed = {}
	local kept = {}
	for _, pair in self.queries do
		if active[pair[1]] then
			table.insert(kept, pair)
		else
			table.insert(removed, pair[2])
		end
	end
	if #removed > 0 then
		self.queries = kept
		self.changed = true
		for _, q in removed do
			self:_cleanup(q.key)
			if q.prev_key then
				self:_cleanup(q.prev_key)
			end
		end
	end
	for _, node in nodes do
		local key = cache_key(node.tool, node.args, node.deps)
		local existing = self:query(node.statement_id)
		if existing then
			if existing.key ~= key then
				existing.prev_key = existing.key
			end
			existing.tool = node.tool
			existing.args = node.args
			if not V.equal(existing.defaults, node.defaults) then
				existing.defaults = node.defaults
			end
			existing.key = key
		else
			table.insert(self.queries, {
				node.statement_id,
				{
					tool = node.tool,
					args = node.args,
					defaults = node.defaults,
					key = key,
					prev_key = nil,
					loading = false,
					refresh = 0,
					needs_refetch = false,
					waiting = false,
					wait_for = {},
					error = nil,
				},
			})
			self.changed = true
		end
		local waiting = false
		for _, d in node.wait_for do
			if self:data(d) == nil then
				waiting = true
				break
			end
		end
		local q = self:query(node.statement_id)
		q.wait_for = node.wait_for
		q.waiting = waiting
		local r = node.refresh
		q.refresh = if r == r and r ~= math.huge and r > 0 then r else 0
		if waiting then
			continue
		end
		local entry = self.cache[key]
		local settled = entry ~= nil and (entry.data ~= nil or entry.failed)
		if self.has_tools and not settled and not (entry and entry.in_flight) then
			self:_fetch(key, node.statement_id)
		end
	end
end

function Q:_cleanup(key: string)
	for _, pair in self.queries do
		if pair[2].key == key or pair[2].prev_key == key then
			return
		end
	end
	self.cache[key] = nil
end

function Q:_next_call_id(): number
	self.next_id += 1
	return self.next_id
end

function Q:_fetch(key: string, statement_id: string)
	if not self.has_tools then
		return
	end
	local q = self:query(statement_id)
	if q == nil then
		return
	end
	local entry = self.cache[key]
	if entry == nil then
		entry = { data = nil, in_flight = false, failed = false }
		self.cache[key] = entry
	end
	entry.in_flight = true
	q.loading = true
	self.changed = true
	local id = self:_next_call_id()
	local args = if V.is_nullish(q.args) then V.obj() else q.args
	table.insert(self.outbox, { id = id, tool = q.tool, args = args })
	self.pending[id] = { kind = "query", key = key, statement_id = statement_id, tool = q.tool }
end

-- Refetches `ids`, or every query (a `@Run` of a query, a retry). A query
-- in flight refetches after it lands.
function Q:invalidate(ids: { string })
	if self.disposed or not self.has_tools then
		return
	end
	local targets = {}
	if #ids == 0 then
		for _, pair in self.queries do
			table.insert(targets, pair[1])
		end
	else
		for _, id in ids do
			if self:query(id) then
				table.insert(targets, id)
			end
		end
	end
	for _, id in targets do
		local q = self:query(id)
		if q == nil or q.waiting then
			continue
		end
		local entry = self.cache[q.key]
		if entry and entry.in_flight then
			q.needs_refetch = true
		else
			self:_fetch(q.key, id)
		end
	end
end

-- A polling tick of query `id`.
function Q:poll(id: string)
	if self.disposed or not self.has_tools then
		return
	end
	local q = self:query(id)
	if q == nil or q.waiting then
		return
	end
	local entry = self.cache[q.key]
	if not (entry and entry.in_flight) then
		self:_fetch(q.key, id)
	end
end

-- The program's mutations: `{ { statement_id, tool } }`.
function Q:register_mutations(nodes: { any })
	local wanted = {}
	for _, n in nodes do
		wanted[n[1]] = true
	end
	local kept = {}
	for _, pair in self.mutations do
		if wanted[pair[1]] then
			table.insert(kept, pair)
		end
	end
	if #kept ~= #self.mutations then
		self.changed = true
	end
	self.mutations = kept
	for _, n in nodes do
		local id, tool = n[1], n[2]
		local m = self:mutation(id)
		if m then
			if m.tool ~= tool then
				m.tool = tool
				m.result = idle(true)
				m.error = nil
				self.changed = true
			end
		else
			table.insert(self.mutations, { id, { tool = tool, result = idle(false), error = nil } })
			self.changed = true
		end
	end
end

-- Starts mutation `id` with `args`: the call to wait for, or nil when it
-- cannot run (no tools, unknown, or already running).
function Q:fire_mutation(id: string, args: any): number?
	if self.disposed or not self.has_tools then
		return nil
	end
	local m = self:mutation(id)
	if m == nil or V.get(m.result, "status") == "loading" then
		return nil
	end
	m.result = status("loading")
	self.changed = true
	local call = self:_next_call_id()
	table.insert(self.outbox, { id = call, tool = m.tool, args = args })
	self.pending[call] = { kind = "mutation", statement_id = id, generation = self.generation, tool = m.tool }
	return call
end

local function failure_text(failure: any): string
	return failure.text or ""
end

-- The answer to call `id`: `ok` with `data`, or not with `failure`. Readers
-- of a query that changed are evaluated again with `env`. Returns what
-- finished: `{ kind = "query" }` or `{ kind = "mutation", statement_id, ok? }`
-- (`ok` nil when stale), or nil for an unknown call.
function Q:complete(id: number, ok: boolean, outcome: any, env: any): any
	local pending = self.pending[id]
	if pending == nil then
		return nil
	end
	self.pending[id] = nil
	if pending.kind == "query" then
		if self.disposed then
			return { kind = "query" }
		end
		local key, statement_id, tool = pending.key, pending.statement_id, pending.tool
		local q = self:query(statement_id)
		local current = q ~= nil and q.key == key
		if current then
			if ok then
				local entry = self.cache[key]
				if entry == nil then
					entry = { data = nil, in_flight = false, failed = false }
					self.cache[key] = entry
				end
				entry.data = if V.is_nullish(outcome) then NULL else outcome
				entry.failed = false
				for _, pair in self.queries do
					if pair[2].key == key then
						pair[2].error = nil
					end
				end
				local prev = q.prev_key
				q.prev_key = nil
				if prev and prev ~= key then
					self:_cleanup(prev)
				end
			else
				local code, message, hint
				if outcome.kind == "not_found" then
					code = "tool-not-found"
					message = `Query tool "{tool}" not found`
					hint = if #outcome.available > 0
						then "Available tools: " .. table.concat(outcome.available, ", ")
						else nil
				elseif outcome.kind == "mcp" then
					code, message = "mcp-error", `Query "{tool}" returned an error: {failure_text(outcome)}`
				else
					code, message = "tool-error", `Query "{tool}" failed: {failure_text(outcome)}`
				end
				local any = false
				for _, pair in self.queries do
					if pair[2].key == key then
						local e = E.new("query", code, message)
						e.statement_id = pair[1]
						e.component = "Query"
						e.tool_name = tool
						e.hint = hint
						pair[2].error = e
						any = true
					end
				end
				if any and self.cache[key] then
					self.cache[key].failed = true
				end
			end
		end
		if self.cache[key] then
			self.cache[key].in_flight = false
		end
		self.changed = true
		if current then
			q.loading = false
			if q.needs_refetch then
				q.needs_refetch = false
				self:_fetch(q.key, statement_id)
			end
		end
		self:_reevaluate_readers(env)
		return { kind = "query" }
	end
	local statement_id, tool = pending.statement_id, pending.tool
	if self.disposed or pending.generation ~= self.generation then
		return { kind = "mutation", statement_id = statement_id, ok = nil }
	end
	local m = self:mutation(statement_id)
	if m == nil then
		return nil
	end
	local succeeded
	if ok then
		m.result = V.obj_of("status", "success", "data", outcome)
		m.error = nil
		succeeded = true
	else
		local code, message, text, hint
		if outcome.kind == "not_found" then
			code = "tool-not-found"
			message = `Mutation tool "{tool}" not found`
			local available = if #outcome.available > 0 then table.concat(outcome.available, ", ") else "(none)"
			text = `[openui] No handler for tool "{tool}". Available: {available}`
			hint = if #outcome.available > 0 then "Available tools: " .. table.concat(outcome.available, ", ") else nil
		elseif outcome.kind == "mcp" then
			code, message, text = "mcp-error", `Mutation "{tool}" returned an error: {failure_text(outcome)}`, failure_text(outcome)
		else
			code, message, text = "tool-error", `Mutation "{tool}" failed: {failure_text(outcome)}`, failure_text(outcome)
		end
		m.result = V.obj_of("status", "error", "error", text)
		local e = E.new("mutation", code, message)
		e.statement_id = statement_id
		e.component = "Mutation"
		e.tool_name = tool
		e.hint = hint
		m.error = e
		succeeded = false
	end
	self.changed = true
	return { kind = "mutation", statement_id = statement_id, ok = succeeded }
end

-- Stops fetches and timers and drops mutations (the message left the
-- screen); results stay cached.
function Q:dispose()
	self.disposed = true
	self.generation += 1
	for _, pair in self.queries do
		pair[2].refresh = 0
		pair[2].loading = false
		pair[2].needs_refetch = false
	end
	self.mutations = {}
	self.pending = {}
	self.outbox = {}
end

function Q:activate()
	self.disposed = false
end

return Q
