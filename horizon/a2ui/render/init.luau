--!nonstrict
-- The A2UI render layer for zgx: `HzA2uiSurface` draws one surface of a
-- session, one zgx component per A2UI component instance, and the renderer
-- registry the catalogs' components plug into (horizon/a2ui/API.md, "Writing
-- a component renderer").
--
-- How it updates: the session keeps a snapshot of each surface (every
-- instance resolved, plain data); the surface holds it in a state and
-- replaces it on each change. Each instance reads its own node from it
-- through a computed, so an instance whose resolved props didn't change is
-- not told; children are keyed `ui.each` rows (an instance key is the
-- component id plus `_<index>` per enclosing template, so a template's rows
-- keep their state as data changes); a component whose type changes is
-- rebuilt (keyed by kind). Two-way props hold a mirror state written back to
-- the data model at the bound path.

-- (In an init.luau, `./` is the folder beside it: horizon/a2ui/.)
local F = require("./functions")
local J = require("./json")
local control = require("../control")
local HzTheme = require("../theme")

local M = {}

-- type name → render(ctx) → Node
local registry: { [string]: (ctx: any) -> Node } = {}

-- Registers the renderer of a component type (`"Button"`); a later
-- registration of the same name replaces it.
function M.register(name: string, render: (ctx: any) -> Node)
	registry[name] = render
end

function M.renderer(name: string): ((ctx: any) -> Node)?
	return registry[name]
end

local function equal(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for k, v in a do
		if not equal(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end
M.equal = equal

local function sorted(map: { [string]: any }): { string }
	local keys = {}
	for k in map do
		table.insert(keys, k)
	end
	table.sort(keys)
	return keys
end

-- The first text an instance shows (a button's label from its Text child):
-- a Text's text, else its `label` prop, else the first label in its
-- references, depth first (horizon-gpui `Node::label`).
local function label_of(nodes: { [string]: any }, key: string, depth: number): string?
	local node = nodes[key]
	if node == nil or depth > 64 then -- hz-literal: the tree depth limit (STRICT max_depth), a count
		return nil
	end
	local function text(v: any): string?
		if v == nil then
			return nil
		end
		local s = F.to_text(v)
		return if s ~= "" then s else nil
	end
	if node.type == "Text" then
		return text(node.props.text)
	end
	local own = text(node.props.label)
	if own then
		return own
	end
	for _, name in sorted(node.lists) do
		for _, child in node.lists[name] do
			local found = label_of(nodes, child, depth + 1)
			if found then
				return found
			end
		end
	end
	return nil
end

-- The first icon name an instance's subtree shows.
local function icon_of(nodes: { [string]: any }, key: string, depth: number): string?
	local node = nodes[key]
	if node == nil or depth > 64 then -- hz-literal: the tree depth limit, a count
		return nil
	end
	if node.type == "Icon" and type(node.props.name) == "string" then
		return node.props.name
	end
	for _, name in sorted(node.lists) do
		for _, child in node.lists[name] do
			local found = icon_of(nodes, child, depth + 1)
			if found then
				return found
			end
		end
	end
	return nil
end

-- ---- The context a renderer gets ----

local Context = {}
Context.__index = Context

local Instance

-- The node now, without following it.
function Context:peek(): any
	return self.node:peek()
end

-- A property now (resolved, plain), without following it; `default` when
-- absent. For builds inside `ctx:rebuild` keyed on the props they read.
function Context:read(name: string, default: any?): any
	local node = self.node:peek()
	local v = node and node.props[name]
	if v == nil then
		return default
	end
	return v
end

-- A property now as an A2UI JSON value (`a2ui.json`: objects in the key order
-- the agent sent, which the plain props lose; null as `J.NULL`), or nil when
-- absent. For what lists an object's keys as sent (ToolRun's `args`).
function Context:json(name: string): any
	local node = self.node:peek()
	local v = node and node.props[name]
	if v == nil then
		return nil
	end
	return J.from_plain(v, self.session.null, node.orders, "/" .. J.pointer_key(name))
end

-- A function reading a property, following it (for Hz props that take a
-- function or a state).
function Context:prop(name: string, default: any?): () -> any
	return function()
		local node = self.node:get()
		local v = node and node.props[name]
		if v == nil then
			return default
		end
		return v
	end
end

-- A function reading a property as display text ("" when absent).
function Context:text(name: string, default: string?): () -> string
	return function()
		local node = self.node:get()
		local v = node and node.props[name]
		if v == nil then
			return default or ""
		end
		return F.to_text(v)
	end
end

-- A computed state of `f(node)` (`nil` while the node is gone).
function Context:computed(f: (node: any) -> any): any
	return ui.computed(function()
		local node = self.node:get()
		if node == nil then
			return nil
		end
		return f(node)
	end)
end

-- The instance a component id referenced from this instance stands for (same scope).
function Context:key_of(id: string): string
	local node = self.node:peek()
	return id .. (if node then node.suffix else "")
end

-- Draws the instance of the component `id` in this instance's scope (a
-- reference nested in a property, as `tabs[i].child`).
function Context:child(id: string?): Node?
	if type(id) ~= "string" then
		return nil
	end
	return Instance { surface = self.surface, instance = self:key_of(id) }
end

-- The instance keys a reference property (`children`, `child`, `trigger`…)
-- expands to: a state following templates as the data changes.
function Context:list(name: string): any
	return ui.computed(function()
		local node = self.node:get()
		return (node and node.lists[name]) or {}
	end)
end

-- The first instance of a single reference property (`child`, `content`), or nil.
function Context:slot(name: string): Node?
	local node = self.node:peek()
	local keys = node and node.lists[name]
	if keys == nil or keys[1] == nil then
		return nil
	end
	return Instance { surface = self.surface, instance = keys[1] }
end

-- A reference property's instances as keyed rows (`ui.each`, one per child
-- instance, kept by key). `box` styles the rows' box; by default it is
-- `display = "contents"`, so the rows lay out as the parent's own children.
function Context:children(name: string, box: { [string]: any }?): Node
	local opts = if box then table.clone(box) else { display = "contents" }
	opts.key = function(key: string): string
		return key
	end
	local surface = self.surface
	return ui.each(self:list(name), function(key: string): Node
		return Instance { surface = surface, instance = key }
	end, opts)
end

-- The text a child instance shows (a Button's label from its Text child),
-- following it; nil when there's none. `key_or_id` is an instance key, or a
-- component id in this instance's scope.
function Context:label(key_or_id: string?): () -> string?
	return function()
		if key_or_id == nil then
			return nil
		end
		local snap = self.surface.snap:get()
		if snap == nil then
			return nil
		end
		local key = if snap.nodes[key_or_id] then key_or_id else self:key_of(key_or_id)
		return label_of(snap.nodes, key, 0)
	end
end

-- The label of the first instance of a reference property (`child`).
function Context:slot_label(name: string): () -> string?
	return function()
		local node = self.node:get()
		local keys = node and node.lists[name]
		if keys == nil or keys[1] == nil then
			return nil
		end
		local snap = self.surface.snap:get()
		return snap and label_of(snap.nodes, keys[1], 0)
	end
end

-- The first icon name in a reference property's subtree.
function Context:slot_icon(name: string): string?
	local node = self.node:peek()
	local keys = node and node.lists[name]
	local snap = self.surface.snap:peek()
	if keys == nil or keys[1] == nil or snap == nil then
		return nil
	end
	return icon_of(snap.nodes, keys[1], 0)
end

-- A two-way property: a state the control reads and writes. The data's value
-- flows into it as it changes; what the user sets is written to the data
-- model at the property's bound path (`{"@path"}`), or kept locally when the
-- property is a literal. `opts`: `default` (when absent), `to_view(v)` and
-- `from_view(v)` to convert (a boolean to "checked", a list to an index).
function Context:bind(name: string, opts: { default: any?, to_view: ((any) -> any)?, from_view: ((any) -> any)? }?): any
	local o = opts or {}
	local to_view = o.to_view or function(v)
		return v
	end
	local from_view = o.from_view or function(v)
		return v
	end
	local function model(node): any
		local v = node and node.props[name]
		if v == nil then
			v = o.default
		end
		return v
	end
	local state = ui.use_state(to_view(model(self.node:peek())))
	-- The data into the control.
	ui.effect(function()
		local v = to_view(model(self.node:get()))
		if not equal(v, state:peek()) then
			state:set(v)
		end
	end)
	-- The control into the data.
	ui.effect(function()
		local view = state:get()
		local node = self.node:peek()
		local path = node and node.paths[name]
		if path == nil or equal(view, to_view(model(node))) then
			return
		end
		self.surface.session:write(self.surface.id, path, from_view(view))
	end)
	return state
end

-- Writes `value` to a property's bound path now (nothing when it is a literal).
function Context:write(name: string, value: any)
	local node = self.node:peek()
	local path = node and node.paths[name]
	if path then
		self.surface.session:write(self.surface.id, path, value)
	end
end

-- Whether the component holds an action at `name`.
function Context:has_action(name: string): boolean
	local node = self.node:peek()
	return node ~= nil and type(node.props[name]) == "table"
end

-- A handler running the action at property `name` as a user gesture.
-- `item` (a table, or a function returning one) goes to the agent in
-- `action.metadata.extensions.horizonui` (an item action's data: itemId,
-- nodeId…). Nil when the component has no such action.
function Context:action(name: string, item: any?): ((...any) -> ())?
	if not self:has_action(name) then
		return nil
	end
	return function(...)
		local node = self.node:peek()
		if node == nil then
			return
		end
		local data = if type(item) == "function" then item(...) else item
		local metadata = if data ~= nil then { extensions = { horizonui = data } } else nil
		self.surface.session:dispatch(self.surface.id, node, name, metadata)
	end
end

-- The checks' state: `{ valid, messages, notices }` (messages of failed
-- `error` checks, notices of `warning`/`info` ones).
function Context:checks(): any
	return ui.computed(function()
		local node = self.node:get()
		if node == nil then
			return { valid = true, messages = {}, notices = {} }
		end
		return { valid = node.valid, messages = node.messages, notices = node.notices }
	end)
end

-- Rebuilds `build(value)` whenever `value()` changes (for Hz props read
-- once at build: a title, options). Equal values keep what was built.
function Context:rebuild(value: () -> any, build: (any) -> Node): Node
	return ui.presence(function()
		local v = value()
		if v == nil then
			return ""
		end
		return v
	end, build)
end

local function make_context(surface, key: string, node)
	local now = node:peek()
	return setmetatable({
		surface = surface,
		session = surface.session,
		surface_id = surface.id,
		key = key,
		id = now and now.id,
		type = now and now.type,
		node = node,
	}, Context)
end

-- ---- Instances ----

-- hz-literal: horizon-gpui's placeholder line (render/mod.rs `placeholder`, 120 wide).
local PLACEHOLDER_W = 120

local function placeholder(): Node
	-- A referenced component that hasn't arrived (progressive rendering): a
	-- still skeleton line (HzSkeleton's sweep would keep frames coming).
	return ui.div {
		w = PLACEHOLDER_W,
		h = "$horizon.skeleton.line",
		rounded = "$horizon.radius.chip",
		bg = "$horizon.color.hover_2",
		aria_hidden = true,
	}
end

local function unsupported(kind: string): Node
	return control.text {
		`Unsupported component {kind}`,
		literal = true,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.sm.size",
		line_height = "$horizon.text.sm.line",
		color = "$horizon.color.fg_subtle",
	}
end

local function with_weight(ctx, built: Node): Node
	-- Inside a Row or Column a component may carry a flex weight (web:
	-- `flex: w 1 0%; min-width: 0`).
	return ui.column {
		grow = ctx:prop("weight", 0),
		basis = 0,
		min_w = 0,
		min_h = 0,
		built,
	}
end

Instance = ui.component(function(props): Node
	local surface = props.surface
	local key: string = props.instance
	local node = ui.computed(function()
		local snap = surface.snap:get()
		return snap and snap.nodes[key]
	end)
	-- Keyed by kind: a component whose type changes is built again.
	return ui.presence(function()
		local n = node:get()
		if n == nil then
			return "?"
		end
		return n.type .. (if type(n.props.weight) == "number" then "|weighted" else "")
	end, function(kind: string): Node
		if kind == "?" then
			return placeholder()
		end
		local ctx = make_context(surface, key, node)
		local render = registry[ctx.type]
		local built = if render then render(ctx) else unsupported(ctx.type)
		if string.find(kind, "|weighted", 1, true) then
			return with_weight(ctx, built)
		end
		return built
	end)
end)
M.Instance = Instance

export type SurfaceProps = {
	session: any,
	-- The surface id.
	surface: string,
	-- The UI size it is drawn at (HzTheme `scale`); left out, the enclosing
	-- one.
	scale: ("small" | "regular" | "large")?,
	[string]: any,
}

-- One surface of a session, drawn from its `root` (nothing until the root
-- arrives), at `scale` if given, else at the enclosing UI size. Other props
-- style the box it sits in (`w_full`, `p`…).
M.HzA2uiSurface = ui.component(function(props: SurfaceProps): Node
	local session = props.session
	local id = props.surface
	local snap = ui.use_state(session:snapshot(id))
	local unsubscribe = session:subscribe(function(changed: string)
		if changed == id then
			snap:set(session:snapshot(id))
		end
	end)
	ui.on_cleanup(unsubscribe)
	local surface = { session = session, id = id, snap = snap }
	local box = {}
	for k, v in props do
		if type(k) == "string" and k ~= "session" and k ~= "surface" and k ~= "children" then
			box[k] = v
		end
	end
	table.insert(
		box,
		ui.show(function(): boolean
			local s = snap:get()
			return s ~= nil and s.nodes.root ~= nil
		end, function(): Node
			return Instance { surface = surface, instance = "root" }
		end)
	)
	return if props.scale ~= nil then HzTheme(box) else ui.column(box)
end)

-- A session record store backed by `ui.state` (kept across reloads, private
-- to this library's render module): what `a2ui.session { id = … }` uses.
function M.state_store()
	return {
		get = function(key: string): any
			return ui.state(key, nil :: any):peek()
		end,
		set = function(key: string, record: any)
			ui.state(key, nil :: any):set(record)
		end,
	}
end

M.label_of = label_of
M.icon_of = icon_of

return M
