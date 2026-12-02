-- Status tones: a soft tint and the ink on it, by horizon-native's HzTone
-- names (`neutral ok risk warn accent ai`) and the desktop's (`success
-- warning danger info`). HzTag paints its capsule with them; any component
-- with a `tone` prop reads the same pair (native `HzTheme.tone(_:)`).
--
--   local tone = require("@self/tone")
--   ui.row { bg = tone.of("risk").tint, color = tone.of("risk").fg, … }

export type Tone =
	"neutral"
	| "ok"
	| "risk"
	| "warn"
	| "accent"
	| "ai"
	| "success"
	| "warning"
	| "danger"
	| "info"

export type Pair = { tint: string, fg: string }

local function pair(tint: string, fg: string): Pair
	return { tint = tint, fg = fg }
end

local OK = pair("$horizon.color.success_tint", "$horizon.color.success_fg")
local RISK = pair("$horizon.color.danger_tint", "$horizon.color.danger_fg")
local WARN = pair("$horizon.color.warning_tint", "$horizon.color.warning_fg")

local TONES: { [Tone]: Pair } = {
	neutral = pair("$horizon.color.hover", "$horizon.color.fg"),
	ok = OK,
	risk = RISK,
	warn = WARN,
	accent = pair("$horizon.color.accent_tint", "$horizon.color.accent_fg"),
	-- The web has no ai tint token: its Badge's `bg-hz-ai-2/10`, declared in
	-- theme.luau; the ink is ai_text_2 (the native's ai ink).
	ai = pair("$horizon.depth.ai_tint", "$horizon.color.ai_text_2"),
	success = OK,
	warning = WARN,
	danger = RISK,
	info = pair("$horizon.color.info_tint", "$horizon.color.info_fg"),
}

local M = {}

-- The tint and ink of `name` (token strings).
function M.of(name: Tone): Pair
	local found = TONES[name]
	assert(found, `tone: no tone "{name}"`)
	return found
end

return M
