--!nonstrict
-- Editing: a patch merged into a program, unreachable statements collected
-- (lang-core `parser/merge.ts`, horizon-gpui lang/merge.rs).

local A = require("./ast")
local L = require("./lexer")
local P = require("./parser")
local V = require("./value")
local X = require("./expressions")

local M = {}

local function statements(input: string): { any }
	local out = {}
	for _, stmt in L.split(L.tokenize(input)) do
		local n = #input
		local start = math.min(stmt.start or 1, n + 1)
		local stop = math.max(math.min(stmt.stop or (n + 1), n + 1), start)
		table.insert(out, {
			id = stmt.id,
			ast = X.parse(stmt.tokens),
			raw = V.trim_end(string.sub(input, start, stop - 1)),
		})
	end
	return out
end

local function refs(node: any, out: { [string]: boolean })
	A.walk(node, function(n)
		if n.t == "Ref" or n.t == "RuntimeRef" then
			out[n.n] = true
		end
	end)
end

-- `patch` merged into `existing` (lang-core `mergeStatements`): a patch
-- statement replaces the one of the same name or is appended, `name = null`
-- deletes one, and statements `root` no longer reaches are dropped
-- (`$variables` are kept).
function M.merge_statements(existing: string, patch: string): string
	local old = statements(existing)
	local new = statements(P.strip_fences(patch))
	if #old == 0 then
		local raws = {}
		for _, s in new do
			table.insert(raws, s.raw)
		end
		return table.concat(raws, "\n")
	end
	if #new == 0 then
		return existing
	end
	local merged, asts, order = {}, {}, {}
	for _, stmt in old do
		if merged[stmt.id] == nil then
			table.insert(order, stmt.id)
		end
		merged[stmt.id] = stmt.raw
		asts[stmt.id] = stmt.ast
	end
	for _, stmt in new do
		if stmt.ast.t == "Null" then
			merged[stmt.id] = nil
			asts[stmt.id] = nil
			local at = table.find(order, stmt.id)
			if at then
				table.remove(order, at)
			end
			continue
		end
		if merged[stmt.id] == nil then
			table.insert(order, stmt.id)
		end
		merged[stmt.id] = stmt.raw
		asts[stmt.id] = stmt.ast
	end
	if asts.root ~= nil then
		local reachable = { root = true }
		local queue = { "root" }
		while #queue > 0 do
			local id = table.remove(queue) :: string
			local ast = asts[id]
			if ast == nil then
				continue
			end
			local found = {}
			refs(ast, found)
			for r in found do
				if not reachable[r] and asts[r] ~= nil then
					reachable[r] = true
					table.insert(queue, r)
				end
			end
		end
		for _, id in order do
			if string.sub(id, 1, 1) == "$" then
				reachable[id] = true
			end
		end
		local kept = {}
		for _, id in order do
			if reachable[id] then
				table.insert(kept, id)
			else
				merged[id] = nil
			end
		end
		order = kept
	end
	local out = {}
	for _, id in order do
		if merged[id] ~= nil then
			table.insert(out, merged[id])
		end
	end
	return table.concat(out, "\n")
end

return table.freeze(M)
