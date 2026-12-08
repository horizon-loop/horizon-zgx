--!nonstrict
-- The cost of a streamed reply, for tests/openui_stream.test.luau: the
-- largest HorizonUI fixture program (by bytes) streamed one token per chunk
-- (each OpenUI Lang token with the space before it; a string literal cut at
-- its words, as a model's tokens cut it), timing for every chunk:
-- - `parse`: the streaming parser's push (the pending tail parsed again,
--   the program materialized);
-- - `update`: what a session does per chunk (parse, evaluate the tree,
--   build the snapshot the views draw).
-- Each run's times (ms) and the program go to the `stream` state.

local horizon = require("@horizon")
local openui = horizon.openui
local Lib = require("@horizon/openui/library")
local P = require("@horizon/openui/parser")
local fixtures = require("@self/openui/horizon")

-- The largest program.
local largest, program = nil, ""
for id, files in fixtures.cases do
	local text = files["input.oui"]
	if text and #text > #program then
		largest, program = id, text
	end
end

-- One token per chunk.
local function tokens(text: string): { string }
	local out = {}
	local i, n = 1, #text
	while i <= n do
		local start = i
		while i <= n and string.find(string.sub(text, i, i), "^[ \t\r\n]") do
			i += 1
		end
		if i > n then
			out[#out] = (out[#out] or "") .. string.sub(text, start)
			break
		end
		local c = string.sub(text, i, i)
		if c == '"' then
			-- The opening quote and each word (with the spaces after it) apart.
			table.insert(out, string.sub(text, start, i))
			i += 1
			while i <= n do
				local word_start = i
				while i <= n do
					local b = string.sub(text, i, i)
					if b == "\\" then
						i += 2
					elseif b == '"' then
						break
					elseif b == " " then
						i += 1
						break
					else
						i += 1
					end
				end
				if i <= n and string.sub(text, i, i) == '"' then
					if i > word_start then
						table.insert(out, string.sub(text, word_start, i - 1))
					end
					table.insert(out, '"')
					i += 1
					break
				end
				table.insert(out, string.sub(text, word_start, i - 1))
			end
		elseif string.find(c, "^[%w_$@]") then
			local j = i
			while j <= n and string.find(string.sub(text, j, j), "^[%w_$@.]") do
				j += 1
			end
			table.insert(out, string.sub(text, start, j - 1))
			i = j
		else
			local two = string.sub(text, i, i + 1)
			local len = if two == "==" or two == "!=" or two == ">=" or two == "<=" or two == "&&" or two == "||"
				then 2
				else 1
			table.insert(out, string.sub(text, start, i + len - 1))
			i += len
		end
	end
	return out
end

local chunks = tokens(program)
assert(table.concat(chunks) == program, "the chunks join to the program")

local library = Lib.horizon()

local function run(): any
	local parse = table.create(#chunks)
	local stream = P.stream(library)
	for k, chunk in chunks do
		local t0 = os.clock()
		stream:push(chunk, false)
		parse[k] = (os.clock() - t0) * 1000
	end
	local update = table.create(#chunks)
	local session = openui.session {}
	local text = ""
	for k, chunk in chunks do
		text ..= chunk
		local t0 = os.clock()
		session:update(text, true)
		update[k] = (os.clock() - t0) * 1000
	end
	local t0 = os.clock()
	session:update(text, false)
	local finish = (os.clock() - t0) * 1000
	return { parse = parse, update = update, finish = finish, nodes = session:snapshot() ~= nil }
end

-- A warm-up run (the library parsed, the code paths taken), then the measured ones.
run()
local runs = {}
for _ = 1, 3 do -- hz-literal: measured runs
	table.insert(runs, run())
end

ui.state("stream", { fixture = largest, bytes = #program, chunks = #chunks, runs = runs })

return ui.text { "OpenUI stream timing", id = "openui-stream" }
