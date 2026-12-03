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
	}, Session)
	return self
end

-- ---- Input ----

-- Applies agent messages: JSON text (one envelope, an array, `{"messages": […]}`
-- or JSON Lines), a J value, or a plain Luau table of the same shapes (from
-- `ui.json.decode`). Returns the errors (also sent to the agent as `error`
-- messages); messages before a failing one stay applied.
function Session:process(input: any): { any }
	local errors
	if type(input) == "string" then
		errors = self.processor:process_str(input)
	else
		local value = J.from_plain(input, self.null)
		local err = self.processor:process(value)
		errors = if err then { err } else {}
	end
	self:changed()
	return errors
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
	local err = self.processor:write(surface_id, path, { path = "/", indices = {} }, J.from_plain(value, self.null))
	self:changed()
	return err
end

-- Runs the action held at property `key` of the instance `node` (a snapshot
-- node) as a user gesture, with `metadata` (`{extensions = {…}}`, plain or J)
-- as `action.metadata`. Returns the event sent (nil for a local function call)
-- and an error.
function Session:dispatch(surface_id: string, node, key: string, metadata: any?)
	local event, err = self.processor:dispatch_action(
		surface_id,
		node.id,
		key,
		scope_of(node),
		if metadata ~= nil then J.from_plain(metadata, self.null) else nil
	)
	self:changed()
	return event, err
end

-- Runs an action value (a J value or plain table) on behalf of `node`.
function Session:run_action(surface_id: string, node, action: any, metadata: any?)
	local event, err = self.processor:run_action(
		surface_id,
		node.id,
		J.from_plain(action, self.null),
		scope_of(node),
		if metadata ~= nil then J.from_plain(metadata, self.null) else nil
	)
	self:changed()
	return event, err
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
