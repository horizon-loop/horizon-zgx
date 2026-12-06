-- HzTheme: Horizon's tokens and its two themes.
--
--   HzTheme.setup()                      -- once, before mounting what uses them
--   HzTheme { theme = "light", child }   -- a subtree in Horizon's light theme
--   HzTheme { scale = "small", child }   -- a subtree at the small UI size
--
-- `setup` declares every `horizon.*` token with Horizon's desktop values
-- for the scheme the window shows, again as it changes; registers the
-- `horizon-dark` and `horizon-light` theme files; and binds the two font
-- tokens. Options:
--   fonts  "horizon" (Inter and JetBrains Mono, the web's; the default) or
--          "geist" (Geist and Geist Mono, which Zeron's app bundles). Either
--          way the host provides the fonts: the library never loads one.
--   wear   true: the window wears horizon-dark or horizon-light, following
--          the system (a standalone app). An app with themes of its own
--          (Apollo) leaves it off: `horizon.*` follow its scheme anyway.
--   themes where the theme files are, as `ui.theme.load` reads a path: by
--          default the `horizon` package's `themes/` (a host listing the
--          library as a package), else `horizon/themes/` in the app's
--          directory (the library vendored into it).
--   glass  true: floating panels (menus, lists, popovers, tooltips, hover
--          cards) and dialogs, sheets and the command palette are frosted
--          glass (hzDepth.glass): a prototype, off by default; left out,
--          the switch stays as it is. `HzTheme.glass(on)` flips it at run
--          time.
--   window_glass  true: the window has the platform's glass behind it
--          (zgx.json `"glass": true`) and its own surfaces (canvas, the
--          frame's panels, sidebars, docks; the editor area, solid by
--          default) go translucent over it (hzDepth.glass_fill, `pane` and
--          `editor`); off by default. `HzTheme.window_glass(on)` at run
--          time.
--   scale  "small", "regular" (the default) or "large": the UI size, after
--          macOS's control sizes (web HorizonProvider `scale`). Small and
--          large change geometry only (control and row heights, radii,
--          padding, gaps, icons, tray padding, the type steps xs to md);
--          colours, depth and motion are the same. Left out, the size stays
--          as it is. `HzTheme.scale(s)` changes it at run time.

local control = require("@self/control")
local hzDepth = require("@self/depth")
local tokens = require("@self/tokens")

export type Scheme = "dark" | "light"
export type Fonts = "horizon" | "geist"
export type Scale = "small" | "regular" | "large"
export type Options = {
	scale: Scale?,
	fonts: Fonts?,
	wear: boolean?,
	themes: string?,
	glass: boolean?,
	window_glass: boolean?,
}

local NAMES = { dark = "horizon-dark", light = "horizon-light" }

local M = {}

M.names = NAMES

-- The declared UI size (`horizon.scale`, a shared state): what everything
-- outside an `HzTheme { scale }` subtree is drawn at.
local scale_state = ui.shared("horizon.scale", "regular")

local function check_scale(scale: any, who: string)
	assert(tokens.scales[scale], `{who}: scale is "small", "regular" or "large", not "{scale}"`)
end

local function load_themes(dir: string?)
	local candidates = if dir then { dir } else { "@horizon/themes", "horizon/themes" }
	local last: any = nil
	for _, base in candidates do
		local ok, err = pcall(function()
			ui.theme.load(`{base}/horizon-dark.json`)
			ui.theme.load(`{base}/horizon-light.json`)
		end)
		if ok then
			return
		end
		last = err
	end
	error(`HzTheme.setup: can't load the horizon themes ({last})`)
end

function M.setup(options: Options?)
	local opts: Options = options or {}
	local fonts = tokens.fonts[opts.fonts or "horizon"]
	assert(fonts, `HzTheme.setup: fonts is "horizon" or "geist", not "{opts.fonts}"`)
	tokens.declare_metrics()
	ui.theme.tokens { horizon = { font = fonts } }
	-- Recipes made from other tokens (a theme's tokens take no arithmetic).
	ui.theme.tokens {
		horizon = {
			depth = {
				-- Controls step. The ai tone's tint (web lib/tone.ts TONE_TINT.ai,
				-- `bg-hz-ai-2/10`); an off choice control's hover (inputs/choice.ts
				-- CHOICE_LIVE_OFF, well 88% toward fg); a text field's hover
				-- (tactile.css hz-field, well 92% toward fg).
				ai_tint = "alpha({horizon.color.ai_2}, 0.1)",
				well_hover = "mix({horizon.color.well}, {horizon.color.fg}, 0.12)",
				field_hover = "mix({horizon.color.well}, {horizon.color.fg}, 0.08)",
				-- Composite step. Nothing (the composer's transparent border and
				-- bare text, web `border-transparent`, `bg-transparent`); the busy
				-- composer's AI ring, its middle colour at the web's 80%
				-- (utilities.css hz-ai-ring, Gaps.md).
				clear = "alpha({horizon.color.fg}, 0)",
				ai_ring = "alpha({horizon.color.ai_2}, 0.8)",
				-- Feedback/Data step. A callout's hairline ring (web lib/tone.ts
				-- TONE_RING, `ring-hz-<tone>/25`; neutral is the line itself);
				-- the data grid's header (DataGrid.tsx `bg-hz-panel/90`).
				ring_accent = "alpha({horizon.color.accent}, 0.25)",
				ring_success = "alpha({horizon.color.success}, 0.25)",
				ring_warning = "alpha({horizon.color.warning}, 0.25)",
				ring_danger = "alpha({horizon.color.danger}, 0.25)",
				ring_info = "alpha({horizon.color.info}, 0.25)",
				ring_ai = "alpha({horizon.color.ai_2}, 0.25)",
				grid_header = "alpha({horizon.color.panel}, 0.9)",
				-- Display step (ZgxDisplay). A sparkline's area fill, its tone's
				-- glyph colour fading from 28% to nothing (Sparkline.tsx area
				-- gradient `stopOpacity` 0.28 → 0; ai fades ai_2).
				spark = {
					neutral = { top = "alpha({horizon.color.fg_subtle}, 0.28)", bottom = "alpha({horizon.color.fg_subtle}, 0)" },
					accent = { top = "alpha({horizon.color.accent}, 0.28)", bottom = "alpha({horizon.color.accent}, 0)" },
					success = { top = "alpha({horizon.color.success}, 0.28)", bottom = "alpha({horizon.color.success}, 0)" },
					warning = { top = "alpha({horizon.color.warning}, 0.28)", bottom = "alpha({horizon.color.warning}, 0)" },
					danger = { top = "alpha({horizon.color.danger}, 0.28)", bottom = "alpha({horizon.color.danger}, 0)" },
					info = { top = "alpha({horizon.color.info}, 0.28)", bottom = "alpha({horizon.color.info}, 0)" },
					ai = { top = "alpha({horizon.color.ai_2}, 0.28)", bottom = "alpha({horizon.color.ai_2}, 0)" },
				},
				-- end Display step
				-- Overlays step (ZgxOverlays). The live dot's halo and glow
				-- (tactile.css hz-live-dot: `0 0 0 2px` at 25%, `0 0 8px` at 60%
				-- of its colour); an ai pulse ring, ai_2 at 45% (motion.css
				-- hz-ring-pulse, HzAgentStatus); the primary split button's
				-- divider, the on-ink colour at 30% (SplitButton.tsx).
				live_dot_live = "0 0 0 2 alpha({horizon.color.live}, 0.25), 0 0 8 0 alpha({horizon.color.live}, 0.6)",
				live_dot_ai = "0 0 0 2 alpha({horizon.color.ai_2}, 0.25), 0 0 8 0 alpha({horizon.color.ai_2}, 0.6)",
				pulse_ai = "alpha({horizon.color.ai_2}, 0.45)",
				split_divider = "alpha({horizon.color.on_ink}, 0.3)",
				-- end Overlays step
				-- Review step (ZgxReview). The workflow graph's dot grid, line_strong
				-- at 80% (utilities.css hz-grid-bg).
				grid_dot = "alpha({horizon.color.line_strong}, 0.8)",
				-- end Review step
				-- Agent cards (ZgxBig). A picked answer row (Question.tsx
				-- `bg-hz-accent/7`); a flagged excerpt line by severity
				-- (ReviewFinding.tsx SEVERITY `bg-hz-danger/11`, `bg-hz-warning/12`,
				-- `bg-hz-info/11`).
				pick = "alpha({horizon.color.accent}, 0.07)",
				flag_blocker = "alpha({horizon.color.danger}, 0.11)",
				flag_major = "alpha({horizon.color.warning}, 0.12)",
				flag_minor = "alpha({horizon.color.info}, 0.11)",
				-- end Agent cards
				-- Agent step (ZgxAgent). A streaming answer's fading tail (web
				-- motion.css `hz-stream-tail`, a mask from opaque to clear over its
				-- last 3.5em), seven characters stepping down: step n is the ink at
				-- (n - 0.5) / 7, 1 the last character (markdown.luau, Gaps.md).
				tail = {
					["1"] = "alpha({horizon.color.fg}, 0.0714)",
					["2"] = "alpha({horizon.color.fg}, 0.2143)",
					["3"] = "alpha({horizon.color.fg}, 0.3571)",
					["4"] = "alpha({horizon.color.fg}, 0.5)",
					["5"] = "alpha({horizon.color.fg}, 0.6429)",
					["6"] = "alpha({horizon.color.fg}, 0.7857)",
					["7"] = "alpha({horizon.color.fg}, 0.9286)",
				},
				tail_muted = {
					["1"] = "alpha({horizon.color.fg_muted}, 0.0714)",
					["2"] = "alpha({horizon.color.fg_muted}, 0.2143)",
					["3"] = "alpha({horizon.color.fg_muted}, 0.3571)",
					["4"] = "alpha({horizon.color.fg_muted}, 0.5)",
					["5"] = "alpha({horizon.color.fg_muted}, 0.6429)",
					["6"] = "alpha({horizon.color.fg_muted}, 0.7857)",
					["7"] = "alpha({horizon.color.fg_muted}, 0.9286)",
				},
				-- The AI shimmer on live labels (utilities.css `hz-ai-shimmer`, at
				-- rest as reduced motion leaves it: fg_muted into ai_text_1 across
				-- the text) as one colour, halfway between (zgx text gradients take
				-- no theme colours: Gaps.md).
				shimmer = "mix({horizon.color.fg_muted}, {horizon.color.ai_text_1}, 0.5)",
				-- end Agent step
				-- Agent: Blueprint (ZgxBig.ZgxBlueprint). Blueprint.tsx's mixes:
				-- the agent chip (`bg-hz-ai-2/12`), a nested group (`bg-hz-surface/45`),
				-- the current step's ring and halo (NODE_CURRENT `0 0 0 2px accent,
				-- 0 0 0 6px accent 18%`), the current edge's glow (`drop-shadow(0 0 4px
				-- accent 70%)`), flow chips' ring
				-- (`ring-hz-accent/35`), past step dots (`bg-hz-accent/50`), the
				-- minimap (`bg-hz-surface/85`).
				bp_agent = "alpha({horizon.color.ai_2}, 0.12)",
				bp_group = "alpha({horizon.color.surface}, 0.45)",
				bp_ring = "0 0 0 2 {horizon.color.accent}, 0 0 0 6 alpha({horizon.color.accent}, 0.18)",
				bp_glow = "0 0 4 0 alpha({horizon.color.accent}, 0.7)",
				bp_chip_ring = "alpha({horizon.color.accent}, 0.35)",
				bp_past = "alpha({horizon.color.accent}, 0.5)",
				bp_minimap = "alpha({horizon.color.surface}, 0.85)",
				-- end Agent: Blueprint
				-- Shell (ZgxShell.ShellEditor). The code editor's breakpoint dot:
				-- its ring when set (CodeEditor.tsx `ring-2 ring-hz-danger/20`) and
				-- its fill on hover (`group-hover/bp:bg-hz-danger/30`).
				editor_breakpoint_ring = "0 0 0 2 alpha({horizon.color.danger}, 0.2)",
				editor_breakpoint_hover = "alpha({horizon.color.danger}, 0.3)",
				-- end Shell (ShellEditor)
				-- Web inputs step (ZgxWebInputs). A chosen colour swatch's ring
				-- (ColorSwatchPicker.tsx `ring-2 ring-hz-fg ring-offset-2
				-- ring-offset-hz-surface`); the recording shortcut input's pulse,
				-- the accent at 45% (motion.css hz-ring-pulse over `text-hz-accent`).
				swatch_ring = "0 0 0 2 {horizon.color.surface}, 0 0 0 4 {horizon.color.fg}",
				pulse_accent = "alpha({horizon.color.accent}, 0.45)",
				-- end Web inputs step
				-- Web data step (ZgxWebData). HzScrollArea's thumb at rest and
				-- under the pointer (ScrollArea.tsx `bg-hz-fg/20 hover:bg-hz-fg/35`).
				scroll_thumb = "alpha({horizon.color.fg}, 0.2)",
				scroll_thumb_hover = "alpha({horizon.color.fg}, 0.35)",
				-- end Web data step
			},
		},
	}
	if opts.scale ~= nil then
		M.scale(opts.scale)
	end
	ui.effect(function()
		tokens.declare_scale(scale_state:get())
	end)
	ui.effect(function()
		local kind = ui.theme.kind()
		tokens.declare(not (kind == "light" or kind == "high-contrast-light"))
	end)
	load_themes(opts.themes)
	if opts.wear then
		ui.theme.follow_system(NAMES)
	end
	if opts.glass ~= nil then
		M.glass(opts.glass)
	end
	if opts.window_glass ~= nil then
		M.window_glass(opts.window_glass)
	end
end

-- The glass switch (`horizon.glass`, a shared state): `HzTheme.glass(true)`
-- frosts the panels, `false` makes them solid again; with no argument it
-- only returns the state (to read, or to bind a switch to).
function M.glass(on: boolean?): any
	local state = hzDepth.glass_state
	if on ~= nil then
		state:set(on == true)
	end
	return state
end

-- The window glass switch (`horizon.window_glass`, a shared state): turn it
-- on only where the window has glass behind it (zgx.json `"glass": true`),
-- or what shows through the translucent surfaces is the desktop, unblurred.
-- With no argument it only returns the state.
function M.window_glass(on: boolean?): any
	local state = hzDepth.window_glass_state
	if on ~= nil then
		state:set(on == true)
	end
	return state
end

-- The UI size switch (`horizon.scale`, a shared state): `HzTheme.scale("small")`
-- redeclares the metrics at that size, popups and all; with no argument it
-- only returns the state (to read, or to bind a picker to).
function M.scale(scale: Scale?): any
	if scale ~= nil then
		check_scale(scale, "HzTheme.scale")
		scale_state:set(scale)
	end
	return scale_state
end

export type GlassTuning = {
	popup: (number | false)?,
	window: (number | false)?,
	pane: (number | false)?,
	editor: (number | false)?,
	blur: (number | false)?,
}

-- The glass's tuning, the prototype's tool: `popup` (menus, lists,
-- popovers, tooltips), `window` (dialogs, sheets, the palette), `pane`
-- (the window's surfaces under window glass) and `editor` (the frame's
-- editor area) the fill's alpha (0 to 1, of the solid fill), `blur` the
-- backdrop blur in points; `false` goes back to the generated value, a key
-- left out stays. Open panels follow. Returns the shared states
-- (`horizon.glass.alpha_popup`, `.alpha_window`, `.alpha_pane`,
-- `.alpha_editor`, `.blur`); `hzDepth.glass_alpha(group)` and
-- `hzDepth.glass_blur()` read what is in force.
function M.glass_alpha(tuning: GlassTuning?): { [string]: any }
	local states = hzDepth.glass_tuning
	for key, value in tuning or {} do
		local state = states[key]
		assert(state, `HzTheme.glass_alpha: {key} is popup, window, pane, editor or blur`)
		assert(value == false or type(value) == "number", `HzTheme.glass_alpha: {key} is a number or false`)
		state:set(value)
	end
	return states
end

-- `HzTheme { theme = "dark" | "light", scale = "small" | "regular" |
-- "large", child… }`: its children in that Horizon theme, at that UI size,
-- or both (a column; layout props pass through). Either left out is the
-- enclosing one; the nearest `scale` wins, popups opened inside included.
local function scope(props: { [any]: any }): Node
	local scheme: Scheme? = props.theme
	local scale: Scale? = props.scale
	local name = if scheme ~= nil then NAMES[scheme] else nil
	assert(scheme == nil or name, `HzTheme: theme is "dark" or "light", not "{scheme}"`)
	assert(scheme ~= nil or scale ~= nil, "HzTheme: give a theme, a scale or both")
	local out = table.clone(props)
	out.scale = nil
	if scale ~= nil then
		check_scale(scale, "HzTheme")
		control.scoped = true
		out.theme = { theme = name, horizon = tokens.scales[scale] }
		local provide = if props.provide then table.clone(props.provide) else {}
		provide[control.SCALE] = scale
		out.provide = provide
	else
		out.theme = name
	end
	return ui.column(out)
end

return setmetatable(M, {
	__call = function(_, props: { [any]: any }): Node
		return scope(props)
	end,
})
