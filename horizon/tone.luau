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

-- Display step (ZgxDisplay). HorizonDesktop's `HzTone` (web lib/tone.ts),
-- what HzBadge, HzDeltaPill, HzProgressBar, HzSparkline and HzStat colour
-- by: `neutral accent success warning danger info ai`. Unlike the native
-- pairs above, neutral is muted ink on hover_2 and ai keeps body text (its
-- hue goes on icons and strokes only).
export type DesktopTone = "neutral" | "accent" | "success" | "warning" | "danger" | "info" | "ai"

export type Palette = {
	-- The soft tint (web TONE_TINT) and the text on it, and on a plain surface (TONE_FG).
	tint: string,
	fg: string,
	-- The saturated hue as a glyph or stroke colour (TONE_TEXT).
	glyph: string,
	-- The solid fill (TONE_FILL; neutral is ink; ai's is the gradient, its middle here) and text on it (FILL_TEXT).
	fill: string,
	on_fill: string,
	-- A 1-point outline's colour (Badge OUTLINE_BORDER).
	line: string,
}

local function palette(name: string, tint: string, fg: string): Palette
	local hue = `$horizon.color.{name}`
	return { tint = tint, fg = fg, glyph = hue, fill = hue, on_fill = "$horizon.color.on_fill", line = hue }
end

local DESKTOP: { [DesktopTone]: Palette } = {
	neutral = {
		tint = "$horizon.color.hover_2",
		fg = "$horizon.color.fg_muted",
		glyph = "$horizon.color.fg_subtle",
		fill = "$horizon.color.ink",
		on_fill = "$horizon.color.on_ink",
		line = "$horizon.color.line_strong",
	},
	accent = palette("accent", "$horizon.color.accent_tint", "$horizon.color.accent_fg"),
	success = palette("success", "$horizon.color.success_tint", "$horizon.color.success_fg"),
	warning = palette("warning", "$horizon.color.warning_tint", "$horizon.color.warning_fg"),
	danger = palette("danger", "$horizon.color.danger_tint", "$horizon.color.danger_fg"),
	info = palette("info", "$horizon.color.info_tint", "$horizon.color.info_fg"),
	ai = {
		tint = "$horizon.depth.ai_tint",
		fg = "$horizon.color.fg",
		glyph = "$horizon.color.ai_2",
		fill = "$horizon.color.ai_2",
		on_fill = "$horizon.color.on_fill",
		line = "$horizon.color.ai_2",
	},
}

-- The desktop palette of `name` (token strings).
function M.desktop(name: DesktopTone): Palette
	local found = DESKTOP[name]
	assert(found, `tone: no desktop tone "{name}"`)
	return found
end
-- end Display step

return M
