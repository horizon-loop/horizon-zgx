--!nonstrict
-- A surface's data model (horizon-a2ui `data_model.rs`): one JSON value
-- addressed by JSON Pointers (RFC 6901), with upsert writes that create
-- missing containers, and watchers told when the value at or around their
-- path changes. List indices in pointers count from 0, as JSON Pointer's do.

local J = require("@self/json")
local E = require("@self/error")

local M = {}

-- The largest list index a write may create; past it a write fails instead of
-- allocating a huge padded list.
M.MAX_LIST_INDEX = 10000

local FORBIDDEN = { __proto__ = true, constructor = true, prototype = true }

local function split(path: string): { string }
	return string.split(path, "/")
end
M.split = split

-- `//a///b/` → `/a/b`, `` → `/`: empty segments are dropped.
function M.normalize(path: string): string
	local out = {}
	for _, segment in split(path) do
		if segment ~= "" then
			table.insert(out, "/" .. segment)
		end
	end
	if #out == 0 then
		return "/"
	end
	return table.concat(out)
end

-- Resolves `path` against the data context `context` (an absolute pointer).
-- Absolute paths ignore the context; `""` and `"."` are the context itself;
-- `.` and `..` segments of relative paths step in place and up.
function M.resolve(context: string, path: string): string
	if string.sub(path, 1, 1) == "/" then
		return M.normalize(path)
	end
	local segments = {}
	for _, segment in split(context) do
		if segment ~= "" then
			table.insert(segments, segment)
		end
	end
	for _, segment in split(path) do
		if segment == "" or segment == "." then
			-- stays
		elseif segment == ".." then
			table.remove(segments)
		else
			table.insert(segments, segment)
		end
	end
	if #segments == 0 then
		return "/"
	end
	return "/" .. table.concat(segments, "/")
end

-- The unescaped segments of a pointer (`~1` → `/`, then `~0` → `~`). Rejects
-- forbidden segments and bad escapes.
function M.segments(path: string): { string }
	local out = {}
	for _, raw in split(path) do
		if raw ~= "" then
			local parts = {}
			local i = 1
			while i <= #raw do
				local c = string.sub(raw, i, i)
				if c ~= "~" then
					table.insert(parts, c)
					i += 1
				else
					local n = string.sub(raw, i + 1, i + 1)
					if n == "0" then
						table.insert(parts, "~")
					elseif n == "1" then
						table.insert(parts, "/")
					else
						E.raise(E.data(`Invalid escape in JSON Pointer '{path}'`))
					end
					i += 2
				end
			end
			local segment = table.concat(parts)
			if FORBIDDEN[segment] then
				E.raise(E.data(`Forbidden path segment '{segment}' in '{path}'`))
			end
			table.insert(out, segment)
		end
	end
	return out
end

-- `0`, `1`, `42` (as a 0-based index); not `01`, `-1` or `+1`.
local function list_index(segment: string): number?
	if string.find(segment, "^%d+$") and (string.sub(segment, 1, 1) ~= "0" or #segment == 1) then
		return tonumber(segment)
	end
	return nil
end
M.list_index = list_index

local function child(value: any, segment: string): any
	if J.is_object(value) then
		return rawget(value, segment)
	elseif J.is_array(value) then
		local index = list_index(segment)
		if index == nil then
			return nil
		end
		return value[index + 1]
	end
	return nil
end

-- Reads `segments` from `root`; `null` counts as absent (nil).
function M.lookup(root: any, segments: { string }): any
	local current = root
	for _, segment in segments do
		current = child(current, segment)
		if current == nil then
			return nil
		end
	end
	if current == J.NULL then
		return nil
	end
	return current
end

local function starts_with(list: { string }, prefix: { string }): boolean
	if #prefix > #list then
		return false
	end
	for i, segment in prefix do
		if list[i] ~= segment then
			return false
		end
	end
	return true
end

local function check_write(root: any, segments: { string }, path: string)
	local current = root
	for _, segment in segments do
		-- A missing or null value becomes a list when the segment is an index, else an object.
		local as_list
		if current == nil or current == J.NULL then
			as_list = list_index(segment) ~= nil
		elseif J.is_array(current) then
			as_list = true
		elseif J.is_object(current) then
			as_list = false
		else
			E.raise(E.data(`Cannot set path '{path}': a value on the way is not a container`))
		end
		if not as_list then
			current = if current ~= nil and current ~= J.NULL then rawget(current, segment) else nil
		else
			local position = list_index(segment)
			if position == nil then
				E.raise(E.data(`Cannot set path '{path}': non-numeric segment '{segment}' in a list`))
			end
			if position > M.MAX_LIST_INDEX then
				E.raise(E.data(`Cannot set path '{path}': list index {position} exceeds {M.MAX_LIST_INDEX}`))
			end
			current = if current ~= nil and current ~= J.NULL then current[position + 1] else nil
		end
	end
end

local function container_for(segment: string): any
	return if list_index(segment) ~= nil then J.array() else J.object()
end

local function put(container: any, segment: string, value: any)
	if J.is_object(container) then
		J.set(container, segment, value)
	else
		local position = (list_index(segment) :: number) + 1
		for i = #container + 1, position - 1 do
			container[i] = J.NULL
		end
		container[position] = value
	end
end

local DataModel = {}
DataModel.__index = DataModel

function M.new(root: any): any
	return setmetatable({ root = root or J.object(), watchers = {}, next_watch = 0 }, DataModel)
end

-- The value at `path` (nil when absent or null).
function DataModel:get(path: string): any
	return M.lookup(self.root, M.segments(path))
end

function DataModel:_snapshot(segments: { string }): { [number]: any }
	local before = {}
	for _, watcher in self.watchers do
		if #watcher.segments > #segments and starts_with(watcher.segments, segments) then
			before[watcher.id] = { value = J.clone(M.lookup(self.root, watcher.segments)) }
		end
	end
	return before
end

function DataModel:_changed(segments: { string }, before: { [number]: any }): { number }
	local out = {}
	for _, watcher in self.watchers do
		if starts_with(segments, watcher.segments) then
			table.insert(out, watcher.id)
		else
			local old = before[watcher.id]
			if old then
				local now = M.lookup(self.root, watcher.segments)
				local same = if old.value == nil then now == nil else (now ~= nil and J.equal(old.value, now))
				if not same then
					table.insert(out, watcher.id)
				end
			end
		end
	end
	return out
end

-- Writes `value` at `path`, creating missing objects and lists on the way (a
-- list when the next segment is an index). Returns the ids of the watchers
-- whose value changed, in registration order.
function DataModel:set(path: string, value: any): { number }
	local segments = M.segments(path)
	local current = M.lookup(self.root, segments)
	if (current ~= nil and J.equal(current, value)) or (value == J.NULL and current == nil) then
		return {}
	end
	check_write(self.root, segments, path)
	local before = self:_snapshot(segments)
	value = J.clone(value)
	if #segments == 0 then
		self.root = value
		return self:_changed(segments, before)
	end
	if self.root == J.NULL then
		self.root = container_for(segments[1])
	end
	local container = self.root
	for i = 1, #segments - 1 do
		local segment = segments[i]
		local next_value = child(container, segment)
		if next_value == nil or next_value == J.NULL then
			next_value = container_for(segments[i + 1])
			put(container, segment, next_value)
		end
		container = next_value
	end
	put(container, segments[#segments], value)
	return self:_changed(segments, before)
end

-- Removes the value at `path`: an object key is removed, a list item becomes
-- null so later indices keep their meaning. Absent paths are a no-op.
function DataModel:delete(path: string): { number }
	local segments = M.segments(path)
	if #segments == 0 then
		local changed = not (J.is_object(self.root) and J.len(self.root) == 0)
		local before = self:_snapshot(segments)
		self.root = J.object()
		return if changed then self:_changed(segments, before) else {}
	end
	if M.lookup(self.root, segments) == nil then
		return {}
	end
	local before = self:_snapshot(segments)
	local parent = self.root
	for i = 1, #segments - 1 do
		parent = child(parent, segments[i])
	end
	local last = segments[#segments]
	if J.is_object(parent) then
		J.remove(parent, last)
	else
		parent[(list_index(last) :: number) + 1] = J.NULL
	end
	return self:_changed(segments, before)
end

-- Watches `path`: `set` and `delete` report the id when the value there changes.
function DataModel:watch(path: string): number
	local segments = M.segments(path)
	self.next_watch += 1
	table.insert(self.watchers, { id = self.next_watch, segments = segments })
	return self.next_watch
end

function DataModel:unwatch(id: number)
	for i, watcher in self.watchers do
		if watcher.id == id then
			table.remove(self.watchers, i)
			return
		end
	end
end

-- Detaches every watcher.
function DataModel:dispose()
	table.clear(self.watchers)
end

return table.freeze(M)
