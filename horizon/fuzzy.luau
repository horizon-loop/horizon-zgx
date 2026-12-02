-- HzFuzzy: the library's fuzzy matcher (web: horizon-ui lib/fuzzy.ts, used
-- by CommandPalette; desktop HzFuzzy, Foundation/HzFuzzy.swift), line for
-- line with the native port.
--
--   HzFuzzy.match("rate", "RateTable.kt")   -- { score = …, ranges = { { 1, 4 } } } or nil
--
-- A case-insensitive subsequence match: consecutive runs and word-start hits
-- score up, gaps and late starts lightly down, the best alignment wins.
-- After the first character a match may move into another word only on that
-- word's first character ("rate" matches RateTable, not "Reformat Code").
-- `ranges` are the matched spans, 1-based and inclusive, in characters
-- (UTF-8 code points). An empty query matches everything with score 0.

export type Match = { score: number, ranges: { { number } } }

-- hz-literal: the web matcher's weights (lib/fuzzy.ts), literals there too.
local WORD_START_BONUS = 5
local CONSECUTIVE_BONUS = 4
local GAP_PENALTY = 0.05
local LEAD_PENALTY = 0.01

local function chars(text: string): { string }
	local out = {}
	for _, code in utf8.codes(text) do
		table.insert(out, utf8.char(code))
	end
	return out
end

local function is_upper(c: string): boolean
	return string.lower(c) ~= c
end
local function is_digit(c: string): boolean
	return string.match(c, "^%d$") ~= nil
end
local function is_letter(c: string): boolean
	return string.match(c, "^%a$") ~= nil
end
local function is_alnum(c: string): boolean
	return string.match(c, "^%w$") ~= nil
end

-- A word start: the first character, one after a separator, a lower-to-upper
-- camel hump, a letter after a digit, or the last capital of an acronym run
-- before a lowercase letter (the P in HTMLParser).
local function is_word_start(text: { string }, i: number): boolean
	if i == 1 then
		return true
	end
	local prev, c = text[i - 1], text[i]
	if not is_alnum(prev) then
		return true
	end
	if is_upper(c) and not is_upper(prev) then
		return true
	end
	if
		is_upper(c)
		and is_upper(prev)
	-- hz-literal: places in the text (an acronym run, as the web's), no size.
		and i >= 3
		and is_upper(text[i - 2])
		and i + 1 <= #text
		and string.upper(text[i + 1]) ~= text[i + 1]
	then
		return true
	end
	return is_digit(prev) and is_letter(c)
end

local M = {}

function M.match(query: string, text: string): Match?
	local q = chars(string.lower(query))
	local original = chars(text)
	local t = {}
	for i, c in original do
		t[i] = string.lower(c)
	end
	local m, n = #q, #t
	if m == 0 then
		return { score = 0, ranges = {} }
	end
	if m > n then
		return nil
	end
	local starts, word = {}, {}
	for j = 1, n do
		starts[j] = is_word_start(original, j)
		word[j] = (if j > 1 then word[j - 1] else 0) + (if starts[j] then 1 else 0)
	end
	local NONE = -math.huge
	local best, from = {}, {}
	for i = 1, m do
		best[i], from[i] = {}, {}
		for j = 1, n do
			best[i][j], from[i][j] = NONE, 0
		end
	end
	for i = 1, m do
		for j = i, n do
			if t[j] == q[i] then
				local own = 1 + (if starts[j] then WORD_START_BONUS else 0)
				if i == 1 then
					best[i][j] = own - LEAD_PENALTY * (j - 1)
				else
					for k = i - 1, j - 1 do
						local prev = best[i - 1][k]
						if prev ~= NONE and (word[k] == word[j] or starts[j]) then
							local s = prev
								+ own
								+ (if k == j - 1 then CONSECUTIVE_BONUS else -GAP_PENALTY * (j - k - 1))
							if s > best[i][j] then
								best[i][j], from[i][j] = s, k
							end
						end
					end
				end
			end
		end
	end
	local finish, score = 0, NONE
	for j = 1, n do
		if best[m][j] > score then
			score, finish = best[m][j], j
		end
	end
	if finish == 0 then
		return nil
	end
	local idx = {}
	local j = finish
	for i = m, 1, -1 do
		table.insert(idx, 1, j)
		j = from[i][j]
	end
	local ranges: { { number } } = {}
	for _, at in idx do
		local last = ranges[#ranges]
		-- hz-literal: a range's two ends, no size.
		if last and last[2] == at - 1 then
			last[2] = at
		else
			table.insert(ranges, { at, at })
		end
	end
	return { score = score, ranges = ranges }
end

return M
