--!nonstrict
-- A2UI errors (horizon-gpui's horizon-a2ui `error.rs`): a category (`kind`,
-- for the app and tests) and the wire `code` sent to the agent in an `error`
-- message. The core raises them with `E.raise(err)` and catches them with
-- `E.try(f, …)`; a Luau error that isn't one (a bug) becomes an
-- `Execution` error carrying its message.

local J = require("@self/json")

local E = {}

export type Kind = "Parse" | "Validation" | "Integrity" | "Recursion" | "Catalog" | "Data" | "Expression" | "Execution"

export type A2uiError = {
	kind: Kind,
	code: string,
	message: string,
	surface_id: string?,
	path: string?,
	function_call_id: string?,
}

E.code = table.freeze({
	VALIDATION_FAILED = "VALIDATION_FAILED",
	INTEGRITY_ERROR = "INTEGRITY_ERROR",
	CATALOG_NOT_FOUND = "CATALOG_NOT_FOUND",
	EXPRESSION_ERROR = "EXPRESSION_ERROR",
	EXECUTION_ERROR = "EXECUTION_ERROR",
	INVALID_FUNCTION_CALL = "INVALID_FUNCTION_CALL",
	UNALLOWED_PARENT = "UNALLOWED_PARENT",
	UNALLOWED_CHILD = "UNALLOWED_CHILD",
	INVALID_ACTION = "INVALID_ACTION",
	DATA_ERROR = "DATA_ERROR",
	RECURSION_LIMIT_EXCEEDED = "RECURSION_LIMIT_EXCEEDED",
})

local CODES: { [string]: string } = {
	Integrity = E.code.INTEGRITY_ERROR,
	Recursion = E.code.RECURSION_LIMIT_EXCEEDED,
	Catalog = E.code.CATALOG_NOT_FOUND,
	Data = E.code.DATA_ERROR,
	Expression = E.code.EXPRESSION_ERROR,
	Execution = E.code.EXECUTION_ERROR,
	Parse = E.code.VALIDATION_FAILED,
	Validation = E.code.VALIDATION_FAILED,
}

local ErrorMT = {}
ErrorMT.__index = ErrorMT
ErrorMT.__tostring = function(self)
	return `{self.kind} ({self.code}): {self.message}`
end

function E.new(kind: Kind, message: string): A2uiError
	return setmetatable({ kind = kind, code = CODES[kind], message = message }, ErrorMT) :: any
end

function E.parse(message: string): A2uiError
	return E.new("Parse", message)
end
function E.validation(message: string): A2uiError
	return E.new("Validation", message)
end
function E.integrity(message: string): A2uiError
	return E.new("Integrity", message)
end
function E.recursion(message: string): A2uiError
	return E.new("Recursion", message)
end
function E.catalog(message: string): A2uiError
	return E.new("Catalog", message)
end
function E.data(message: string): A2uiError
	return E.new("Data", message)
end
function E.expression(message: string): A2uiError
	return E.new("Expression", message)
end
function E.execution(message: string): A2uiError
	return E.new("Execution", message)
end

function E.is(value: any): boolean
	return type(value) == "table" and getmetatable(value) == ErrorMT
end

function E.clone(err: A2uiError): A2uiError
	return setmetatable(table.clone(err :: any), ErrorMT) :: any
end

-- The `with_*` builders change `err` and return it, as Rust's consume and
-- return theirs: `surface` and `path` only fill what is unset.
function E.with_code(err: A2uiError, code: string): A2uiError
	err.code = code
	return err
end
function E.with_surface(err: A2uiError, surface_id: string): A2uiError
	if err.surface_id == nil then
		err.surface_id = surface_id
	end
	return err
end
function E.with_path(err: A2uiError, path: string): A2uiError
	if err.path == nil then
		err.path = path
	end
	return err
end
function E.with_call(err: A2uiError, function_call_id: string): A2uiError
	err.function_call_id = function_call_id
	return err
end

function E.raise(err: A2uiError): never
	error(err, 0)
end

-- Any caught Luau error as an A2uiError.
function E.from(caught: any): A2uiError
	if E.is(caught) then
		return caught
	end
	return E.execution(tostring(caught))
end

-- Runs `f(…)`: `true, results…` or `false, err` (an A2uiError).
function E.try(f: (...any) -> ...any, ...: any): (boolean, ...any)
	local result = table.pack(pcall(f, ...))
	if result[1] then
		return table.unpack(result, 1, result.n)
	end
	return false, E.from(result[2])
end

-- The `error` payload of a renderer → agent message:
-- `{code, functionCallId | surfaceId, path?, message}` (the call id wins).
function E.to_wire(err: A2uiError): any
	local wire = J.object()
	J.set(wire, "code", err.code)
	if err.function_call_id then
		J.set(wire, "functionCallId", err.function_call_id)
	elseif err.surface_id then
		J.set(wire, "surfaceId", err.surface_id)
	end
	if err.path then
		J.set(wire, "path", err.path)
	end
	J.set(wire, "message", err.message)
	return wire
end

return table.freeze(E)
