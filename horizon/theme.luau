-- HzTheme: Horizon's tokens and its two themes.
--
--   HzTheme.setup()                      -- once, before mounting what uses them
--   HzTheme { theme = "light", child }   -- a subtree in Horizon's light theme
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

local tokens = require("@self/tokens")

export type Scheme = "dark" | "light"
export type Fonts = "horizon" | "geist"
export type Options = { fonts: Fonts?, wear: boolean?, themes: string? }

local NAMES = { dark = "horizon-dark", light = "horizon-light" }

local M = {}

M.names = NAMES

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
	-- Recipes made from other tokens (a theme's tokens take no arithmetic):
	-- a hovered keycap's face, the hover tint laid over the key gradient.
	ui.theme.tokens {
		horizon = {
			depth = {
				key_hover = {
					top = "over({horizon.gradient.key.top}, {horizon.color.hover})",
					bottom = "over({horizon.gradient.key.bottom}, {horizon.color.hover})",
				},
			},
		},
	}
	ui.effect(function()
		local kind = ui.theme.kind()
		tokens.declare(not (kind == "light" or kind == "high-contrast-light"))
	end)
	load_themes(opts.themes)
	if opts.wear then
		ui.theme.follow_system(NAMES)
	end
end

-- `HzTheme { theme = "dark" | "light", child… }`: its children in that
-- Horizon theme (a column; layout props pass through).
local function scope(props: { [any]: any }): Node
	local scheme: Scheme = props.theme
	local name = NAMES[scheme]
	assert(name, `HzTheme: theme is "dark" or "light", not "{scheme}"`)
	local out = table.clone(props)
	out.theme = name
	return ui.column(out)
end

return setmetatable(M, {
	__call = function(_, props: { [any]: any }): Node
		return scope(props)
	end,
})
