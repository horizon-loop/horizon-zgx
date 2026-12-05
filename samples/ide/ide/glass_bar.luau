-- The glass controls: a small bar over the IDE (the editor's bottom right,
-- clear of the Apollo panel and the Run panel) to tune horizon's glass
-- prototype live. Panels: glass on or off, the popups' and the dialogs'
-- translucency (0% solid, up to 80%: 1 − the fill's alpha) and the blur
-- (kept small). Window: window glass on or off (the window has the
-- platform's glass behind it, zgx.json `"glass": true`), the panes' and the
-- editor's translucency. HzTheme.glass_alpha: open panels follow. Muted
-- text's contrast as tools/generate.py models it, Reset, and Copy values:
-- the GLASS_ALPHA / GLASS_BLUR lines (alphas) for tools/generate.py, to
-- bake a pick in. Picks are kept per scheme (the generator's alphas are),
-- so switching dark and light shows that scheme's. ⌥⌘G, ⌘K or the status
-- bar's Glass item shows and hides it (hidden at first); its chevron folds
-- it to one line.
--
-- Nothing runs while it rests: the sliders and readouts are tracked
-- functions, redrawn only as a value or the scheme changes.

local horizon = require("@horizon")
local S = require("./state")

local hzDepth = horizon.hzDepth
local HzTheme = horizon.HzTheme

-- AppKit's materials behind a popup on macOS (tools/generate.py
-- `APPKIT_MATERIAL`, measured): each sRGB channel (0-255) shows as
-- `lift + pass * behind`.
local MATERIAL = {
	dark = { menu = { 30.1, 0.273 }, popover = { 27.0, 0.367 } },
	light = { menu = { 172.2, 0.232 }, popover = { 143.7, 0.354 } },
}
-- The window's own glass (zgx's `Glass::default()`, AppKit's HUD window
-- material; tools/generate.py `WINDOW_MATERIAL`, measured).
local WINDOW_MATERIAL = { dark = { 19.3, 0.557 }, light = { 114.9, 0.476 } }
local FLOOR = 4.5

type Rgb = { number }

local function scheme(): string
	local kind = ui.theme.kind()
	return if kind == "light" or kind == "high-contrast-light" then "light" else "dark"
end

-- A colour token as `{ r, g, b, a }`, 0 to 1. Tracked.
local function colour(token: string): Rgb
	local hex = tostring(ui.theme.get(token))
	local out = {}
	for i = 0, 3 do
		out[i + 1] = (tonumber(string.sub(hex, 2 + i * 2, 3 + i * 2), 16) or 255) / 255
	end
	return out
end

local function over(top: Rgb, alpha: number, bottom: Rgb): Rgb
	return {
		top[1] * alpha + bottom[1] * (1 - alpha),
		top[2] * alpha + bottom[2] * (1 - alpha),
		top[3] * alpha + bottom[3] * (1 - alpha),
	}
end

local function luminance(c: Rgb): number
	local function lin(v: number): number
		return if v <= 0.04045 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * lin(c[1]) + 0.7152 * lin(c[2]) + 0.0722 * lin(c[3])
end

local function contrast(a: Rgb, b: Rgb): number
	local la, lb = luminance(a), luminance(b)
	return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05)
end

-- The busy backdrop: the scheme's ink half over its canvas.
local function busy(): Rgb
	return over(colour("horizon.color.fg"), 0.5, colour("horizon.color.canvas"))
end

-- Muted text's least contrast on the popups (the tray and the overlay,
-- each over both materials over the busy backdrop) at their alpha now.
local function popup_contrast(): number
	local alpha = hzDepth.glass_alpha("popup")
	local muted = colour("horizon.color.fg_muted")
	local behind = busy()
	local least = math.huge
	for _, fill in { "horizon.gradient.tray.bottom", "horizon.color.overlay" } do
		for _, m in MATERIAL[scheme()] do
			local material = {}
			for i = 1, 3 do
				material[i] = math.min(1, m[1] / 255 + m[2] * behind[i])
			end
			least = math.min(least, contrast(muted, over(colour(fill), alpha, material)))
		end
	end
	return least
end

-- `m` (`{ lift, pass }`) over `behind`, as it shows.
local function through(m: { number }, behind: Rgb): Rgb
	local out = {}
	for i = 1, 3 do
		out[i] = math.min(1, m[1] / 255 + m[2] * behind[i])
	end
	return out
end

-- Muted text's contrast on a dialog (over the busy backdrop, blurred).
local function dialog_contrast(): number
	local alpha = hzDepth.glass_alpha("window")
	return contrast(colour("horizon.color.fg_muted"), over(colour("horizon.color.dialog"), alpha, busy()))
end

-- The window's glass canvas over the window material over a busy desktop.
local function window_canvas(): Rgb
	local behind = through(WINDOW_MATERIAL[scheme()], busy())
	return over(colour("horizon.color.canvas"), hzDepth.glass_alpha("pane"), behind)
end

-- Muted text's least contrast on the panes: the canvas (title and status
-- bars) and a panel on it.
local function pane_contrast(): number
	local alpha = hzDepth.glass_alpha("pane")
	local muted = colour("horizon.color.fg_muted")
	local behind = through(WINDOW_MATERIAL[scheme()], busy())
	local canvas = over(colour("horizon.color.canvas"), alpha, behind)
	local panel = over(colour("horizon.color.panel"), alpha, canvas)
	return math.min(contrast(muted, canvas), contrast(muted, panel))
end

-- Muted text's contrast in the editor area (on the canvas).
local function editor_contrast(): number
	local alpha = hzDepth.glass_alpha("editor")
	return contrast(colour("horizon.color.fg_muted"), over(colour("horizon.color.surface"), alpha, window_canvas()))
end

-- Picks per scheme (`popup`, `window`, fractions) and the blur; what is
-- not picked is the generated value.
local picks = ui.state("glass_bar.picks", { dark = {}, light = {} } :: any)
-- What Copy values last put on the clipboard (shown until the picks change).
local copied = ui.state("glass_bar.copied", "")

local function apply()
	local mine = picks:peek()[scheme()]
	HzTheme.glass_alpha {
		popup = mine.popup or false,
		window = mine.window or false,
		pane = mine.pane or false,
		editor = mine.editor or false,
		blur = picks:peek().blur or false,
	}
end

local function pick(key: string, value: number)
	local all = table.clone(picks:peek())
	if key == "blur" then
		all.blur = value
	else
		local mine = table.clone(all[scheme()])
		mine[key] = value
		all[scheme()] = mine
	end
	picks:set(all)
	copied:set("")
	apply()
end

-- The tuning follows the scheme (a pick is that scheme's).
ui.effect(function()
	scheme()
	apply()
end)

-- A state HzSlider binds to: `get` reads the value in force, `set` picks.
local function binding(get: () -> number, set: (number) -> ()): any
	local methods = {
		get = function(_)
			return get()
		end,
		peek = function(_)
			return get()
		end,
		set = function(_, v: number)
			set(v)
		end,
	}
	return setmetatable({}, { __index = methods })
end

-- The sliders read translucency: 1 − the fill's alpha, in percent.
local popups = binding(function(): number
	return math.round((1 - hzDepth.glass_alpha("popup")) * 100)
end, function(v: number)
	pick("popup", 1 - v / 100)
end)
local dialogs = binding(function(): number
	return math.round((1 - hzDepth.glass_alpha("window")) * 100)
end, function(v: number)
	pick("window", 1 - v / 100)
end)
local panes = binding(function(): number
	return math.round((1 - hzDepth.glass_alpha("pane")) * 100)
end, function(v: number)
	pick("pane", 1 - v / 100)
end)
local editor = binding(function(): number
	return math.round((1 - hzDepth.glass_alpha("editor")) * 100)
end, function(v: number)
	pick("editor", 1 - v / 100)
end)
local blur = binding(function(): number
	return math.round(hzDepth.glass_blur())
end, function(v: number)
	pick("blur", v)
end)

local function reset()
	picks:set({ dark = {}, light = {} })
	copied:set("")
	apply()
end

-- tools/generate.py's lines with the picks (the generated values where none).
local function values(): string
	local p = picks:peek()
	local function alpha(group: string, kind: string): string
		local mine = p[kind][group]
		local v = mine or (ui.theme.get(`horizon.glass_alpha.{group}.{kind}`) :: number)
		return string.format("%.2f", v)
	end
	local b = p.blur or (ui.theme.get("horizon.blur.panel") :: number)
	return table.concat({
		"GLASS_ALPHA = {",
		`    "popup": \{"dark": {alpha("popup", "dark")}, "light": {alpha("popup", "light")}},`,
		`    "window": \{"dark": {alpha("window", "dark")}, "light": {alpha("window", "light")}},`,
		`    "pane": \{"dark": {alpha("pane", "dark")}, "light": {alpha("pane", "light")}},`,
		`    "editor": \{"dark": {alpha("editor", "dark")}, "light": {alpha("editor", "light")}},`,
		"}",
		`GLASS_BLUR = {math.round(b)}`,
		"",
	}, "\n")
end

local function label(text: any, props: { [string]: any }?): Node
	local out: { [any]: any } = {
		text,
		literal = true,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.sm.size",
		line_height = "$horizon.text.sm.line",
		color = "$horizon.color.fg_muted",
	}
	for k, v in props or {} do
		out[k] = v
	end
	return ui.text(out)
end

local function slider(name: string, value: any, min: number, max: number, unit: string): Node
	return ui.row {
		w_full = true,
		gap = "$horizon.space.8",
		items = "center",
		label(name, { w = 124, shrink = 0 }),
		ui.column {
			grow = 1,
			min_w = 0,
			horizon.HzSlider {
				value = value,
				min = min,
				max = max,
				step = 1,
				show_value = true,
				label = name,
				format = function(v: number): string
					return `{math.round(v)}{unit}`
				end,
			},
		},
	}
end

local function ratio(name: string, get: () -> number): Node
	return label(function(): string
		return string.format("%s %.1f:1", name, get())
	end, {
		font = "$horizon.font.mono",
		color = function(): string
			return if get() < FLOOR then "$horizon.color.warning" else "$horizon.color.fg_muted"
		end,
	})
end

-- Where the bar sits: the editor's bottom right, clear of the Apollo panel
-- (and the dock stripe beside it) and of the Run panel (with its resize
-- handle) and the status bar, as each is open.
-- (The sample's own frame: the stripe is 56 wide, the status bar 30 tall,
-- the bottom panel's handle 6; the bar 12 in from them.)
local STRIPE, STATUS, HANDLE, GAP = 56, 30, 6, 12

local function right(): number
	local tools = S.tool_windows:get()
	return STRIPE + (if tools.right_open then S.right_width:get() else 0) + GAP
end

local function bottom(): number
	local tools = S.tool_windows:get()
	return STATUS + (if tools.bottom_open then S.bottom_height:get() + HANDLE else 0) + GAP
end

return ui.component(function(): Node
	local function body_hidden(): boolean
		return S.glass_bar_folded:get()
	end
	return ui.column(hzDepth("tray", {
		id = "glass-bar",
		role = "group",
		label = "Glass controls",
		absolute = true,
		right = right,
		bottom = bottom,
		w = 380,
		p = "$horizon.space.12",
		gap = "$horizon.space.10",
		hidden = function(): boolean
			return not S.glass_bar:get()
		end,
		ui.row {
			w_full = true,
			gap = "$horizon.space.8",
			items = "center",
			ui.presence(function(): boolean
				return S.glass_bar_folded:get()
			end, function(folded: boolean): Node
				return horizon.HzIconButton {
					icon = if folded then "chevronUp" else "chevronDown",
					label = if folded then "Unfold the glass controls" else "Fold the glass controls",
					size = "sm",
					tooltip = false,
					action = function()
						S.glass_bar_folded:set(not folded)
					end,
				}
			end),
			horizon.HzSwitch { is_on = S.glass, title = "Glass" },
			ui.row { grow = 1 },
			label(function(): string
				return string.format(
					"%d%% · %d%% · %d | %d%% · %d%%",
					popups:get(),
					dialogs:get(),
					blur:get(),
					panes:get(),
					editor:get()
				)
			end, { font = "$horizon.font.mono" }),
			horizon.HzIconButton {
				icon = "x",
				label = "Hide the glass controls",
				size = "sm",
				tooltip = false,
				action = function()
					S.glass_bar:set(false)
				end,
			},
		},
		ui.column {
			w_full = true,
			gap = "$horizon.space.8",
			hidden = body_hidden,
			slider("Popup translucency", popups, 0, 80, "%"),
			slider("Dialog translucency", dialogs, 0, 80, "%"),
			-- (Kept small: a wide blur of a light window averages it to white.)
			slider("Blur", blur, 0, 16, ""),
			ui.row {
				w_full = true,
				gap = "$horizon.space.12",
				items = "center",
				label("Muted text"),
				ratio("popups", popup_contrast),
				ratio("dialogs", dialog_contrast),
			},
			horizon.HzDivider {},
			horizon.HzSwitch { is_on = S.window_glass, title = "Window glass" },
			slider("Pane translucency", panes, 0, 90, "%"),
			slider("Editor translucency", editor, 0, 90, "%"),
			ui.row {
				w_full = true,
				gap = "$horizon.space.12",
				items = "center",
				label("Muted text"),
				ratio("panes", pane_contrast),
				ratio("editor", editor_contrast),
			},
			ui.row {
				w_full = true,
				gap = "$horizon.space.8",
				items = "center",
				justify = "end",
				label(function(): string
					return if copied:get() ~= "" then "Copied for tools/generate.py" else ""
				end, { color = "$horizon.color.success" }),
				horizon.HzButton { title = "Reset", variant = "ghost", size = "sm", action = reset },
				horizon.HzButton {
					title = "Copy values",
					variant = "secondary",
					size = "sm",
					icon = "copy",
					action = function()
						local text = values()
						ui.clipboard.write(text)
						copied:set(text)
					end,
				},
			},
		},
	}))
end)
