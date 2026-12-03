--!nonstrict
-- An A2UI session (horizon-a2ui's `A2uiSession`): owns a message processor,
-- takes the agent's messages in (`session:process`), keeps a snapshot of each
-- surface for the views (every instance resolved, as plain Luau data zgx
-- state can hold), and hands the renderer's outbound messages to the app's
-- `on_send`. Pure Luau: no network and no host calls; the app owns the
-- transport (see horizon/a2ui/API.md).
--
--   local session = a2ui.session {
--   	on_send = function(message, text) … end, -- each renderer → agent message
--   	open_url = function(url) … end,           -- openUrl calls (user activated)
--   }
--   session:process(jsonl_text)                 -- or a table
--   HzA2uiSurface { session = session, surface = "main" }

local J = require("@self/json")
local E = require("@self/error")
local C = require("@self/catalog")
local DM = require("@self/data_model")
local F = require("@self/functions")
local Msg = require("@self/message")
local P = require("@self/processor")
local R = require("@self/resolve")

local M = {}

local Session = {}
Session.__index = Session

export type Options = {
	-- Catalogs the session knows (default the Basic Catalog and HorizonUI's).
	catalogs: { any }?,
	-- "relaxed" (progressive rendering, the default), "strict", or a config table.
	validation: (string | { [string]: any })?,
	-- Each renderer → agent message: `message` as plain Luau data (null keys
	-- dropped), `text` its exact JSON, `data_model` the `a2uiRendererDataModel`
	-- transport metadata when a surface asked for `sendDataModel`.
	on_send: ((message: { [string]: any }, text: string, data_model: { [string]: any }?) -> ())?,
	-- `openUrl` (a user gesture): the app opens it (zgx's ui.open_url, or the host).
	open_url: ((url: string) -> ())?,
	-- Host capabilities: renderer functions by name (`fn(args, ctx)` over J values);
	-- a call runs here only when the surface's catalog declares the name.
	functions: { [string]: (args: any, ctx: any) -> any }?,
	-- The value lists hold for JSON null in snapshots (default false; pass ui.null).
	null: any?,
	-- Keeping the user's edits across reloads (see "Reloads" in API.md): a stable
	-- id the app gives this session, and where its record lives (`get(key)`,
	-- `set(key, record?)`; `a2ui.session` gives one backed by `ui.state` when only
	-- `id` is set). Without an id nothing is kept: a reload starts from the
	-- replayed messages alone.
	id: string?,
	store: { get: (key: string) -> any, set: (key: string, record: any) -> () }?,
	-- The most distinct edits the journal keeps (default 2000); past it the
	-- journal is dropped and this session keeps nothing more.
	journal_cap: number?,
}

function M.new(options: Options?)
	local o = options or {}
	local config = o.validation
	if config == nil or config == "relaxed" then
		config = P.RELAXED
	elseif config == "strict" then
		config = P.STRICT
	end
	local processor = P.new(o.catalogs or { C.basic(), C.horizon() }):with_validation(config)
	for name, fn in o.functions or {} do
		processor.functions:register(name, fn)
	end
	local self = setmetatable({
		processor = processor,
		on_send = o.on_send,
		open_url = o.open_url,
		null = o.null,
		snapshots = {},
		listeners = {},
		next_listener = 0,
		-- Reloads: messages applied and their rolling hash, the journal of user
		-- writes, and the replay state while a reload catches up.
		seq = 0,
		hash = { 0, 0 },
		journal = {},
		journal_cap = o.journal_cap or 2000,
		recording = false,
		replaying = false,
		muted = false,
		hooked = setmetatable({}, { __mode = "k" }),
	}, Session)
	if o.id ~= nil and o.store ~= nil then
		self.store = o.store
		self.key = `a2ui:{o.id}`
		self:_load()
	end
	return self
end

-- ---- Input ----

-- Applies agent messages: JSON text (one envelope, an array, `{"messages": […]}`
-- or JSON Lines), a J value, or a plain Luau table of the same shapes (from
-- `ui.json.decode`). Returns the errors (also sent to the agent as `error`
-- messages); messages before a failing one stay applied.
function Session:process(input: any): { any }
	local errors = {}
	if type(input) == "string" then
		local value = J.try_decode(input)
		if value ~= nil then
			local err = self:_process_value(value)
			if err then
				table.insert(errors, err)
			end
		else
			-- JSON Lines: a failing line doesn't stop the lines after it.
			for _, line in string.split(input, "\n") do
				line = string.gsub(string.gsub(line, "^%s+", ""), "%s+$", "")
				if line ~= "" then
					local parsed, problem = J.try_decode(line)
					local err
					if parsed == nil then
						self:_count(line)
						err = self.processor:report(E.parse(`Invalid JSON: {problem}`))
						self:_replay_step()
					else
						err = self:_process_value(parsed)
					end
					if err then
						table.insert(errors, err)
					end
				end
			end
		end
	else
		local err = self:_process_value(J.from_plain(input, self.null))
		if err then
			table.insert(errors, err)
		end
	end
	self:changed()
	self:_save()
	return errors
end

-- One envelope, an array of them or a `{"messages": […]}` wrapper (the
-- processor's `process`, one envelope at a time so each is counted, hashed
-- and followed by the journal's writes on a replay). Stops at the first failure.
function Session:_process_value(value: any): any?
	local list = if J.is_array(value) then value else nil
	if list == nil and J.is_object(value) and J.is_array(value.messages) then
		list = value.messages
	end
	if list then
		for _, item in list do
			local err = self:_process_value(item)
			if err then
				return err
			end
		end
		return nil
	end
	self:_count(J.encode(value))
	local err = self.processor:process(value)
	self:_replay_step()
	return err
end

-- ---- Reloads: the journal of user writes ----
--
-- A reload runs the app again, which replays its messages into a new
-- session. With an id and a store, the session keeps a record: how many
-- messages it applied (`seq`) and their rolling hash, the user's writes, each
-- after the message it followed (coalesced: the last value per path between
-- two messages), and each surface's agent calls. A new session with that
-- record replays: it applies each recorded write after the same message, sends
-- nothing and redraws nothing until it reaches the recorded `seq`, then takes
-- the agent calls back (so nothing is asked twice) and draws. A replay whose
-- messages differ (another hash) drops the record.

-- Two polynomial hashes over the messages' bytes (primes under 2^31, so
-- every step stays exact in a double).
local P1, P2 = 2147483629, 2147483587

function Session:_count(text: string)
	self.seq += 1
	local h1, h2 = self.hash[1], self.hash[2]
	local n = #text
	local i = 1
	while i <= n do
		local j = math.min(i + 255, n)
		for _, b in { string.byte(text, i, j) } do
			h1 = (h1 * 131 + b) % P1
			h2 = (h2 * 137 + b) % P2
		end
		i = j + 1
	end
	-- A separator, so message boundaries count.
	self.hash = { (h1 * 131 + 10) % P1, (h2 * 137 + 10) % P2 }
end

function Session:_hash_text(): string
	return string.format("%08x%08x", self.hash[1], self.hash[2])
end

function Session:_load()
	local record = self.store.get(self.key)
	if type(record) ~= "table" or type(record.seq) ~= "number" or record.seq <= 0 then
		return
	end
	self.replaying = true
	self.muted = true
	self.target = record.seq
	self.target_hash = record.hash
	self.recorded_calls = record.calls or {}
	self.pending_writes = {}
	for _, entry in record.writes or {} do
		table.insert(self.pending_writes, table.clone(entry))
	end
	self.next_write = 1
end

-- After each message on a replay: the writes recorded after it, then the end
-- of the replay when the recorded count is reached.
function Session:_replay_step()
	if not self.replaying then
		return
	end
	local now = self:_hash_text()
	while self.replaying do
		local entry = self.pending_writes[self.next_write]
		if entry == nil or entry.after > self.seq then
			break
		end
		self.next_write += 1
		if entry.after < self.seq or entry.hash ~= now then
			-- Not the messages that were recorded.
			self:_finish_replay(false)
			return
		end
		local surface = self.processor:surface(entry.surface)
		if surface then
			local ok, value = pcall(J.decode, entry.value)
			if ok and pcall(surface.data.set, surface.data, entry.path, value) then
				surface.version += 1
				table.clear(surface.reported)
				self:_journal(entry.surface, entry.path, value)
			end
		end
	end
	if self.replaying and self.seq >= self.target then
		self:_finish_replay(now == self.target_hash)
	end
end

-- Ends a replay: with the record's agent calls back when it matched, else
-- with the record dropped. Draws once, still muted (what the replay would
-- send again was sent before the reload), then lets messages out.
function Session:_finish_replay(matched: boolean)
	self.replaying = false
	if matched then
		for _, surface in self.processor.surfaces do
			local calls = self.recorded_calls[surface.id]
			if calls then
				local agent = surface.agent
				agent.next_id = math.max(agent.next_id, calls.next_id or 0)
				table.clear(agent.in_flight)
				table.clear(agent.pending)
				table.clear(agent.settled)
				for key, id in calls.in_flight or {} do
					agent.in_flight[key] = id
				end
				for id, key in calls.pending or {} do
					agent.pending[id] = key
				end
				for key, settled in calls.settled or {} do
					agent.settled[key] = { ok = settled.ok, outcome = J.decode(settled.outcome), call_id = settled.call_id }
				end
			end
		end
	else
		-- Other messages than the recorded ones: a fresh session from here, which
		-- sends what it needs (a call the agent had may be asked again).
		table.clear(self.journal)
		self.muted = false
	end
	self.pending_writes = nil
	self.recorded_calls = nil
	self:changed()
	self.muted = false
	self:_save()
end

-- The app has replayed everything it had: a replay still short of the
-- recorded count had other messages, so its record is dropped.
function Session:caught_up()
	if self.replaying then
		self:_finish_replay(false)
	end
end

-- Records a user write after the current message (coalesced per path).
function Session:_journal(surface_id: string, path: string, value: any)
	if self.store == nil or self.disabled then
		return
	end
	for i, entry in self.journal do
		if entry.after == self.seq and entry.surface == surface_id and entry.path == path then
			table.remove(self.journal, i)
			break
		end
	end
	table.insert(self.journal, {
		after = self.seq,
		hash = self:_hash_text(),
		surface = surface_id,
		path = path,
		value = J.encode(value),
	})
	if #self.journal > self.journal_cap then
		-- Too many edits to keep: nothing is kept for this session.
		self.disabled = true
		table.clear(self.journal)
		self.store.set(self.key, nil)
	end
end

-- Writes the record (nothing while replaying: the old one stands until the
-- replay has caught up).
function Session:_save()
	if self.store == nil or self.disabled or self.replaying then
		return
	end
	local calls = {}
	for _, surface in self.processor.surfaces do
		local agent = surface.agent
		local settled = {}
		for key, s in agent.settled do
			settled[key] = { ok = s.ok, outcome = J.encode(J.from_plain(s.outcome)), call_id = s.call_id }
		end
		calls[surface.id] = {
			next_id = agent.next_id,
			in_flight = table.clone(agent.in_flight),
			pending = table.clone(agent.pending),
			settled = settled,
		}
	end
	local writes = {}
	for i, entry in self.journal do
		writes[i] = table.clone(entry)
	end
	self.store.set(self.key, { seq = self.seq, hash = self:_hash_text(), writes = writes, calls = calls })
end

-- Data model writes the user makes (bindings, local function calls in
-- actions) go to the journal: each surface's model records its writes while
-- the session runs one.
function Session:_hook_writes()
	for _, surface in self.processor.surfaces do
		local data = surface.data
		if not self.hooked[data] then
			self.hooked[data] = true
			local base = getmetatable(data).__index.set
			local id = surface.id
			data.set = function(model, path: string, value: any)
				local changed = base(model, path, value)
				if self.recording then
					self:_journal(id, path, value)
				end
				return changed
			end
		end
	end
end

-- Runs `f` as the user's: its data model writes are journaled. A user acting
-- before a replay caught up means the replay had other messages.
function Session:_as_user(f: () -> ...any): ...any
	self:caught_up()
	self:_hook_writes()
	self.recording = true
	local result = table.pack(pcall(f))
	self.recording = false
	self:changed()
	self:_save()
	if not result[1] then
		error(result[2], 0)
	end
	return table.unpack(result, 2, result.n)
end

-- ---- Snapshots ----

-- The scope suffix of an instance key (`_0_2`), so a renderer can name the
-- instance of a component id referenced from inside its scope.
local function suffix(scope): string
	local out = ""
	for _, index in scope.indices do
		out ..= `_{index}`
	end
	return out
end

local function plain_scope(scope)
	return { path = scope.path, indices = table.clone(scope.indices) }
end

-- What a snapshot holds for one instance: plain data.
function Session:node(surface, instance)
	local processor = self.processor
	local resolved = processor:resolve(surface, instance.id, instance.scope)
	local component = surface.components[instance.id]
	local def = processor:component_def(surface, component)
	local props = J.to_plain(resolved.props, self.null) or {}
	-- Where each bound property writes back (absolute pointers).
	local paths = {}
	for _, key in J.keys(component) do
		local value = component[key]
		if J.is_object(value) and type(value["@path"]) == "string" and J.len(value) == 1 then
			paths[key] = DM.resolve(instance.scope.path, value["@path"])
		end
	end
	-- The instances each reference property expands to (`children`, `child`,
	-- `trigger`…), as instance keys.
	local lists = {}
	if def then
		for _, ref in def.refs do
			if #ref.steps == 1 then
				local key = ref.steps[1]
				local value = component[key]
				if value ~= nil then
					local keys = {}
					for _, child in R.expand_children(processor:env(surface), value, instance.scope) do
						table.insert(keys, R.instance_key(child.id, child.scope))
					end
					lists[key] = keys
				end
			end
		end
	end
	local checks = J.to_plain(J.array(resolved.checks), self.null)
	local name = component.component
	return {
		key = instance.key,
		id = instance.id,
		type = if type(name) == "string" then name else "",
		props = props,
		-- The key order of the objects in `props` (`J.orders`), which plain tables lose.
		orders = J.orders(resolved.props),
		paths = paths,
		lists = lists,
		suffix = suffix(instance.scope),
		scope = plain_scope(instance.scope),
		checks = checks,
		valid = resolved:is_valid(),
		messages = resolved:messages(),
		notices = resolved:notices(),
		a11y = {
			label = resolved.a11y.label,
			description = resolved.a11y.description,
			live = resolved.a11y.live,
			hidden = resolved.a11y.hidden,
		},
		errors = #resolved.errors,
	}
end

-- Every instance of a surface resolved: `{ version, nodes = { [key] = node } }`
-- (`nodes.root` absent until the root arrives).
function Session:build_snapshot(surface)
	local nodes = {}
	for _, instance in self.processor:instances(surface) do
		nodes[instance.key] = self:node(surface, instance)
	end
	-- Components referenced but not (yet) sent: views draw a placeholder.
	return { version = surface.version, nodes = nodes }
end

-- The current snapshot of `surface_id` (nil when there's no such surface).
function Session:snapshot(surface_id: string)
	return self.snapshots[surface_id]
end

-- The surfaces, in creation order.
function Session:surface_ids(): { string }
	local ids = {}
	for _, surface in self.processor.surfaces do
		table.insert(ids, surface.id)
	end
	return ids
end

-- Calls `listener(surface_id)` after each change to a surface's snapshot;
-- returns a function that removes it.
function Session:subscribe(listener: (surface_id: string) -> ()): () -> ()
	self.next_listener += 1
	local id = self.next_listener
	self.listeners[id] = listener
	return function()
		self.listeners[id] = nil
	end
end

-- After anything that may have changed a surface: snapshots rebuilt where
-- the surface's version moved, listeners told, outbound messages sent.
function Session:changed()
	if self.replaying then
		-- Batched: one draw when the replay catches up; nothing goes out.
		self:flush()
		return
	end
	local seen = {}
	for _, surface in self.processor.surfaces do
		seen[surface.id] = true
		local old = self.snapshots[surface.id]
		if old == nil or old.version ~= surface.version then
			self.snapshots[surface.id] = self:build_snapshot(surface)
			for _, listener in self.listeners do
				listener(surface.id)
			end
		end
	end
	for id in self.snapshots do
		if not seen[id] then
			self.snapshots[id] = nil
			for _, listener in self.listeners do
				listener(id)
			end
		end
	end
	self:flush()
end

-- Sends the queued renderer → agent messages and opens queued URLs.
function Session:flush()
	local processor = self.processor
	if not processor:has_outbound() then
		return
	end
	if self.muted then
		-- A replay: what it would send was sent before the reload.
		processor:drain_outbox()
		processor:drain_effects()
		return
	end
	local outbox = processor:drain_outbox()
	local effects = processor:drain_effects()
	for _, effect in effects do
		if effect.type == "open_url" and self.open_url then
			self.open_url(effect.url)
		end
	end
	if self.on_send then
		local sends_model = false
		for _, surface in processor.surfaces do
			sends_model = sends_model or surface.send_data_model
		end
		for _, message in outbox do
			local wire = Msg.to_json(message)
			local model = if sends_model then J.to_plain(processor:data_model_metadata(), self.null) else nil
			self.on_send(J.to_plain(wire, self.null), J.encode(wire), model)
		end
	end
end

-- ---- From the views ----

local function scope_of(node)
	return { path = node.scope.path, indices = table.clone(node.scope.indices) }
end

-- Two-way binding: writes `value` (plain Luau, or a J value) at the absolute
-- pointer `path` of `surface_id`'s data model.
function Session:write(surface_id: string, path: string, value: any): any?
	return self:_as_user(function()
		return self.processor:write(surface_id, path, { path = "/", indices = {} }, J.from_plain(value, self.null))
	end)
end

-- Runs the action held at property `key` of the instance `node` (a snapshot
-- node) as a user gesture, with `metadata` (`{extensions = {…}}`, plain or J)
-- as `action.metadata`. Returns the event sent (nil for a local function call)
-- and an error.
function Session:dispatch(surface_id: string, node, key: string, metadata: any?)
	return self:_as_user(function()
		return self.processor:dispatch_action(
			surface_id,
			node.id,
			key,
			scope_of(node),
			if metadata ~= nil then J.from_plain(metadata, self.null) else nil
		)
	end)
end

-- Runs an action value (a J value or plain table) on behalf of `node`.
function Session:run_action(surface_id: string, node, action: any, metadata: any?)
	return self:_as_user(function()
		return self.processor:run_action(
			surface_id,
			node.id,
			J.from_plain(action, self.null),
			scope_of(node),
			if metadata ~= nil then J.from_plain(metadata, self.null) else nil
		)
	end)
end

-- `a2uiRendererCapabilities` (a J value) for the transport's metadata.
function Session:capabilities(include_inline: boolean?): any
	return self.processor:capabilities(include_inline)
end

M.Session = Session

-- The helpers a renderer may want, re-exported.
M.to_text = F.to_text
M.to_bool = F.to_bool
M.to_number = F.to_number

return table.freeze(M)
