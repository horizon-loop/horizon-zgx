--!nonstrict
-- The state store: `$variables` and form fields by name (lang-core
-- `runtime/store.ts`, horizon-gpui lang/store.rs). Insertion-ordered, with
-- declared defaults that a later parse may still replace.

local V = require("./value")

local Store = {}
Store.__index = Store

function Store.new(): any
	return setmetatable({ state = V.obj(), pristine = {} }, Store)
end

function Store:get(name: string): any
	return self.state.map[name]
end

-- The current state (an object).
function Store:snapshot(): any
	return self.state
end

-- Sets `name`; `pristine` restores a declared default a later parse may
-- replace. Returns whether the state changed (an equal value, or an object
-- with the same members, is no change).
function Store:set(name: string, value: any, pristine: boolean): boolean
	self.pristine[name] = if pristine then true else nil
	local existing = self.state.map[name]
	if existing ~= nil then
		if V.same(existing, value) then
			return false
		end
		if V.is_obj(existing) and V.is_obj(value) and #existing.keys == #value.keys then
			local all = true
			for _, k in value.keys do
				local e = existing.map[k]
				if e == nil or not V.same(e, value.map[k]) then
					all = false
					break
				end
			end
			if all then
				return false
			end
		end
	end
	V.set(self.state, name, value)
	return true
end

-- Adopts declared defaults and restored state: restored values win and
-- stay, a default replaces only a value still pristine, and no key is ever
-- removed (declarations can briefly disappear while streaming). Returns
-- whether the state changed.
function Store:initialize(defaults: any, persisted: any): boolean
	local changed = false
	local state = self.state
	for _, key in persisted.keys do
		local value = persisted.map[key]
		self.pristine[key] = nil
		local current = state.map[key]
		if current == nil or not V.same(current, value) then
			V.set(state, key, value)
			changed = true
		end
	end
	for _, key in defaults.keys do
		local value = defaults.map[key]
		local current = state.map[key]
		if current == nil then
			V.set(state, key, value)
			self.pristine[key] = true
			changed = true
		elseif self.pristine[key] and not V.same(current, value) and not V.equal(current, value) then
			-- Defaults from a new parse are new values; an equal one keeps the stored value.
			V.set(state, key, value)
			changed = true
		end
	end
	return changed
end

return Store
