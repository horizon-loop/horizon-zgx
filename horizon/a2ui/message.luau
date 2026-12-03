--!nonstrict
-- Wire messages (horizon-a2ui `message.rs`). Agent → renderer envelopes are
-- parsed by hand so errors name the offending field; renderer → agent
-- messages are built as JSON values in the `renderer_to_agent.json` shape.
--
-- An agent message is a table `{ type = "<message key>", … }`:
--   createSurface         surface_id, catalog_id?, send_data_model, components (array), data_model?, metadata?
--   updateComponents      surface_id, components (array)
--   updateDataModel       surface_id, path, value (J.NULL deletes)
--   deleteSurface         surface_id
--   callRendererFunction  surface_id?, function_call_id, call ({"@call", catalogId, args})
--   agentFunctionResponse function_call_id, ok (boolean), value | error ({code, message})
-- A renderer message is `{ type = "action" | "callAgentFunction" | "rendererFunctionResponse" | "error", … }`,
-- written out by `M.to_json`.

local J = require("@self/json")
local E = require("@self/error")
local xid = require("@self/xid")
local F = require("@self/functions")

local M = {}

M.VERSION = "1.0"

local MESSAGE_KEYS = {
	"createSurface",
	"updateComponents",
	"updateDataModel",
	"deleteSurface",
	"callRendererFunction",
	"agentFunctionResponse",
}
local LEGACY_KEYS = { "beginRendering", "surfaceUpdate", "dataModelUpdate", "deleteSurface" }

local function invalid(field: string, message: string)
	return E.with_path(E.validation(message), "/" .. field)
end

local function allow_keys(body: any, kind: string, allowed: { string })
	if kind == "createSurface" and J.has(body, "theme") then
		E.raise(E.validation("createSurface.theme was removed in protocol version 1.0"))
	end
	for _, key in J.keys(body) do
		if not table.find(allowed, key) then
			E.raise(E.validation(`Unknown field '{key}' in {kind}`))
		end
	end
end

local function optional_string(body: any, key: string): string?
	local value = body[key]
	if value == nil then
		return nil
	end
	if type(value) ~= "string" then
		E.raise(E.with_path(E.validation(`{key} must be a string`), "/" .. key))
	end
	return value
end

local function required_string(body: any, key: string): string
	local value = optional_string(body, key)
	if value == nil then
		E.raise(E.with_path(E.validation(`{key} is required`), "/" .. key))
	end
	return value :: string
end

local function surface_id(body: any): string
	local value = body.surfaceId
	if type(value) == "string" then
		return value
	elseif value ~= nil then
		E.raise(E.with_path(E.validation("surfaceId must be a string"), "/surfaceId"))
	end
	E.raise(E.with_path(E.validation("surfaceId is required"), "/surfaceId"))
	error("unreachable")
end

-- `metadata` holds only `extensions`, whose keys are UAX #31 identifiers.
function M.check_metadata(metadata: any, at: string)
	if not J.is_object(metadata) then
		E.raise(E.validation(`{at} must be an object`))
	end
	for _, key in J.keys(metadata) do
		if key ~= "extensions" then
			E.raise(E.validation(`{at} may only hold 'extensions', found '{key}'`))
		end
	end
	local extensions = metadata.extensions
	if extensions ~= nil then
		if not J.is_object(extensions) then
			E.raise(E.validation(`{at}.extensions must be an object`))
		end
		for _, key in J.keys(extensions) do
			if not xid.is_identifier(key) then
				E.raise(E.validation(`Extension key '{key}' in {at} is not a valid UAX #31 identifier`))
			end
		end
	end
end

local function function_response(body: any)
	allow_keys(body, "agentFunctionResponse", { "functionCallId", "value", "error" })
	local function_call_id = required_string(body, "functionCallId")
	local value, err = body.value, body.error
	if value ~= nil and err == nil then
		return { type = "agentFunctionResponse", function_call_id = function_call_id, ok = true, value = value }
	elseif value == nil and err ~= nil then
		local code = J.get(err, "code")
		local message = J.get(err, "message")
		return {
			type = "agentFunctionResponse",
			function_call_id = function_call_id,
			ok = false,
			error = {
				code = if type(code) == "string" then code else "EXECUTION_ERROR",
				message = if type(message) == "string" then message else "",
			},
		}
	end
	E.raise(E.with_call(E.validation("agentFunctionResponse needs exactly one of value and error"), function_call_id))
	error("unreachable")
end

local function parse_body(kind: string, body: any)
	if kind == "createSurface" then
		allow_keys(body, kind, { "surfaceId", "catalogId", "sendDataModel", "components", "dataModel", "metadata" })
		local metadata = body.metadata
		if metadata ~= nil then
			local ok, err = E.try(M.check_metadata, metadata, "metadata")
			if not ok then
				E.raise(E.with_path(err, "/metadata"))
			end
		end
		local message = {
			type = kind,
			surface_id = surface_id(body),
			catalog_id = optional_string(body, "catalogId"),
			metadata = metadata,
		}
		local send = body.sendDataModel
		if send == nil then
			message.send_data_model = false
		elseif type(send) == "boolean" then
			message.send_data_model = send
		else
			E.raise(invalid("sendDataModel", "sendDataModel must be a boolean"))
		end
		local components = body.components
		if components == nil then
			message.components = J.array()
		elseif J.is_array(components) then
			message.components = components
		else
			E.raise(invalid("components", "components must be an array"))
		end
		local model = body.dataModel
		if model == nil then
			message.data_model = nil
		elseif J.is_object(model) then
			message.data_model = model
		else
			E.raise(invalid("dataModel", "dataModel must be an object"))
		end
		return message
	elseif kind == "updateComponents" then
		allow_keys(body, kind, { "surfaceId", "components" })
		local components = body.components
		if not J.is_array(components) then
			E.raise(invalid("components", "updateComponents.components must be an array"))
		end
		return { type = kind, surface_id = surface_id(body), components = components }
	elseif kind == "updateDataModel" then
		allow_keys(body, kind, { "surfaceId", "path", "value" })
		local id = surface_id(body)
		local path = optional_string(body, "path") or "/"
		if path ~= "" and string.sub(path, 1, 1) ~= "/" then
			E.raise(invalid("path", `updateDataModel.path must be a JSON Pointer, got '{path}'`))
		end
		local value = body.value
		if value == nil then
			value = J.NULL
		end
		return { type = kind, surface_id = id, path = path, value = value }
	elseif kind == "deleteSurface" then
		allow_keys(body, kind, { "surfaceId" })
		return { type = kind, surface_id = surface_id(body) }
	elseif kind == "callRendererFunction" then
		local function_call_id = required_string(body, "functionCallId")
		local function reject(field: string, message: string)
			E.raise(
				E.with_call(E.with_code(invalid(field, message), E.code.INVALID_FUNCTION_CALL), function_call_id)
			)
		end
		local ok, err = E.try(allow_keys, body, kind, { "surfaceId", "functionCallId", "callFunction" })
		if not ok then
			reject("", err.message)
		end
		local call = body.callFunction
		if not J.is_object(call) then
			reject("callFunction", "callRendererFunction.callFunction must be an object")
		end
		if type(call["@call"]) ~= "string" then
			reject("callFunction/@call", "callFunction.@call must be a string")
		end
		if type(call.catalogId) ~= "string" then
			reject("callFunction/catalogId", "callFunction.catalogId is required")
		end
		if call.args ~= nil and not J.is_object(call.args) then
			reject("callFunction/args", "callFunction.args must be an object")
		end
		local ok2, id = E.try(optional_string, body, "surfaceId")
		if not ok2 then
			E.raise(E.with_call(id, function_call_id))
		end
		return { type = kind, surface_id = id, function_call_id = function_call_id, call = call }
	end
	return function_response(body)
end

-- Parses one envelope `{"version": "1.0", "<type>": {…}}`.
function M.from_json(envelope: any)
	if not J.is_object(envelope) then
		E.raise(E.parse("A message must be a JSON object"))
	end
	local version = envelope.version
	if version == nil then
		E.raise(E.validation("Missing required version field"))
	elseif version ~= M.VERSION then
		local text = if type(version) == "string" then version else J.encode(version)
		E.raise(E.validation(`Unsupported protocol version '{text}'`))
	end
	local present = {}
	for _, key in MESSAGE_KEYS do
		if envelope[key] ~= nil then
			table.insert(present, key)
		end
	end
	if #present > 1 then
		E.raise(E.validation("Message contains multiple conflicting update actions"))
	end
	local kind = present[1]
	if kind == nil then
		for _, legacy in LEGACY_KEYS do
			if envelope[legacy] ~= nil then
				E.raise(E.validation(`action '{legacy}' is not supported in protocol version {M.VERSION}`))
			end
		end
		E.raise(E.validation("Message has no known message type"))
	end
	for _, key in J.keys(envelope) do
		if key ~= "version" and key ~= kind then
			E.raise(E.validation(`Unknown message field '{key}'`))
		end
	end
	local body = envelope[kind]
	if not J.is_object(body) then
		E.raise(E.validation(`{kind} must be an object`))
	end
	local ok, result = E.try(parse_body, kind, body)
	if ok then
		return result
	end
	local err = result
	if kind == "callRendererFunction" or kind == "agentFunctionResponse" or err.function_call_id ~= nil then
		E.raise(err)
	end
	local id = body.surfaceId
	E.raise(E.with_surface(err, if type(id) == "string" then id else ""))
	error("unreachable")
end

function M.surface_id(message): string?
	if message.type == "agentFunctionResponse" then
		return nil
	end
	return message.surface_id
end

-- ---- Renderer → agent ----

function M.action(event)
	return { type = "action", event = event }
end

function M.call_agent_function(surface: string, function_call_id: string, call: any)
	return { type = "callAgentFunction", surface_id = surface, function_call_id = function_call_id, call = call }
end

function M.function_response(function_call_id: string, ok: boolean, value_or_error: any)
	return { type = "rendererFunctionResponse", function_call_id = function_call_id, ok = ok, outcome = value_or_error }
end

function M.error(err)
	return { type = "error", error = err }
end

-- A renderer message as its JSON envelope.
function M.to_json(message): any
	local body = J.object()
	local key
	if message.type == "action" then
		key = "action"
		local event = message.event
		J.set(body, "name", event.name)
		J.set(body, "surfaceId", event.surface_id)
		J.set(body, "sourceComponentId", event.source_component_id)
		J.set(body, "timestamp", event.timestamp)
		if event.user_message ~= nil then
			J.set(body, "userMessage", event.user_message)
		end
		J.set(body, "context", event.context)
		if event.metadata ~= nil then
			J.set(body, "metadata", event.metadata)
		end
	elseif message.type == "callAgentFunction" then
		key = "callAgentFunction"
		J.set(body, "surfaceId", message.surface_id)
		J.set(body, "functionCallId", message.function_call_id)
		J.set(body, "callFunction", message.call)
	elseif message.type == "rendererFunctionResponse" then
		key = "rendererFunctionResponse"
		J.set(body, "functionCallId", message.function_call_id)
		if message.ok then
			J.set(body, "value", message.outcome)
		else
			J.set(body, "error", J.obj("code", message.outcome.code, "message", message.outcome.message))
		end
	else
		key = "error"
		body = E.to_wire(message.error)
	end
	return J.obj("version", M.VERSION, key, body)
end

M.now_iso8601 = F.now_iso8601

return table.freeze(M)
