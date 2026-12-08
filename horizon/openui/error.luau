--!nonstrict
-- Errors for the model (lang-core `OpenUIError`, horizon-gpui lang/error.rs):
-- structured so a correction loop can send them back.
--
--   { source = "parser" | "runtime" | "query" | "mutation", code, message,
--     statement_id?, component?, path?, tool_name?, hint?, warning? }
--
-- Codes: missing-required, null-required, unknown-component, inline-reserved,
-- excess-args, type-mismatch, unknown-function, query-cycle, no-root,
-- runtime-error, render-error, parse-exception, parse-failed, tool-not-found,
-- tool-error, mcp-error.

local J = require("../a2ui/json")

local E = {}

function E.new(source: string, code: string, message: string): any
	return { source = source, code = code, message = message }
end

-- The error as lang-core's JSON object (an `a2ui.json` value).
function E.to_json(e: any): any
	local o = J.obj("source", e.source, "code", e.code, "message", e.message)
	for _, pair in { { "statementId", "statement_id" }, { "component", "component" }, { "path", "path" }, {
		"toolName",
		"tool_name",
	}, { "hint", "hint" } } do
		local v = e[pair[2]]
		if v ~= nil then
			J.set(o, pair[1], v)
		end
	end
	if e.warning then
		J.set(o, "severity", "warning")
	end
	return o
end

function E.to_string(e: any): string
	return `{e.source}/{e.code}: {e.message}`
end

return table.freeze(E)
