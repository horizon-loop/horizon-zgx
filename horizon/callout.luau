-- The look of Horizon's callouts, HzBanner and HzInlineAlert, by tone: the
-- desktop palette's soft tint and its text (tone.luau `desktop`, web
-- lib/tone.ts TONE_TINT), the hairline ring (TONE_RING), the default glyph
-- (toneIcon) and its colour (the text's, but ai's blue, TONE_TEXT.ai). Not
-- exported: the components' `tone` prop reads it.
--
-- Tones are the desktop's (`neutral accent success warning danger info
-- ai`), with horizon-native's `ok risk warn` as aliases.

local tone = require("@self/tone")

export type Tone = tone.DesktopTone | "ok" | "risk" | "warn"

export type Look = { bg: string, fg: string, ring: string, icon: string, glyph: string }

local ALIAS: { [string]: tone.DesktopTone } = { ok = "success", risk = "danger", warn = "warning" }

-- TONE_RING (`ring-hz-<tone>/25`, declared in theme.luau; neutral the line).
local RING: { [string]: string } = {
	neutral = "$horizon.color.line",
	accent = "$horizon.depth.ring_accent",
	success = "$horizon.depth.ring_success",
	warning = "$horizon.depth.ring_warning",
	danger = "$horizon.depth.ring_danger",
	info = "$horizon.depth.ring_info",
	ai = "$horizon.depth.ring_ai",
}

-- toneIcon.
local GLYPH: { [string]: string } = { success = "success", warning = "warning", danger = "error", ai = "sparkles" }

local M = {}

-- The desktop name of `name`.
function M.name(name: Tone): tone.DesktopTone
	return ALIAS[name] or name :: tone.DesktopTone
end

function M.of(name: Tone): Look
	local n = M.name(name)
	local p = tone.desktop(n)
	return {
		bg = p.tint,
		fg = p.fg,
		ring = RING[n],
		icon = if n == "ai" then p.glyph else p.fg,
		glyph = GLYPH[n] or "info",
	}
end

-- Danger is announced as an alert, the other tones as a status.
function M.role(name: Tone): string
	return if M.name(name) == "danger" then "alert" else "status"
end

return M
