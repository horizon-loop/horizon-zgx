-- The glass prototype (hzDepth.glass): what tests/materials.test.luau reads
-- of each kind of panel as the switch and Reduce transparency change.
-- `HzTheme.setup { glass = true }` turns it on; buttons flip the switch
-- and stand a Reduce transparency of the test's own in.

local horizon = require("@horizon")
horizon.HzTheme.setup { glass = true }

local hzDepth = horizon.hzDepth
local reduced = ui.state("reduced", false)
hzDepth.reduced_transparency = reduced

-- A prop's value now (a function's, tracked).
local function value(v: any): any
	return if type(v) == "function" then v() else v
end

-- The alpha (0 to 1) of a colour, a token or `#rrggbbaa` / `#rrggbb`.
local function alpha(colour: string): number
	local hex = if string.sub(colour, 1, 1) == "$" then tostring(ui.theme.get(string.sub(colour, 2))) else colour
	local a = string.match(hex, "^#%x%x%x%x%x%x(%x%x)$")
	return if a then (tonumber(a, 16) :: number) / 255 else 1
end

-- The panels: one zgx anchors (a menu's, a list's), a popover's, a
-- tooltip's, a dialog's.
local panels = {
	tray = horizon.hzDepth.panel("tray", { p = 0 }),
	popover = horizon.HzPopover.look({}, {}),
	dialog = hzDepth.glass({}, "$horizon.color.dialog", "$horizon.glass.dialog"),
}

for name, panel in panels do
	local bg = ui.state(`{name}.bg`, "")
	local opacity = ui.state(`{name}.alpha`, 0)
	local blur = ui.state(`{name}.blur`, -1)
	ui.effect(function()
		local fill = value(panel.bg)
		bg:set(fill)
		opacity:set(alpha(fill))
		blur:set(value(panel.backdrop_blur))
	end)
end

-- The alphas in force (the tuning, else the generated ones).
local in_force = ui.state("in_force", {})
ui.effect(function()
	in_force:set({
		popup = hzDepth.glass_alpha("popup"),
		window = hzDepth.glass_alpha("window"),
		pane = hzDepth.glass_alpha("pane"),
		editor = hzDepth.glass_alpha("editor"),
		blur = hzDepth.glass_blur(),
	})
end)

-- The window's surfaces under window glass: the canvas, a frame's panel,
-- the editor area, and what lies flush in a pane.
local surfaces = {
	canvas = hzDepth.glass_fill("$horizon.color.canvas", "$horizon.glass.canvas"),
	pane = hzDepth.glass_fill("$horizon.color.panel", "$horizon.glass.pane"),
	editor = hzDepth.glass_fill("$horizon.color.surface", "$horizon.glass.editor"),
	flush = hzDepth.pane_clear("$horizon.color.surface"),
}
for name, fill in surfaces do
	local bg = ui.state(`window.{name}.bg`, "")
	local opacity = ui.state(`window.{name}.alpha`, 0)
	ui.effect(function()
		bg:set(fill())
		opacity:set(alpha(fill()))
	end)
end

return ui.column {
	ui.button {
		id = "tune",
		label = "Tune",
		on_click = function()
			horizon.HzTheme.glass_alpha { popup = 0.3, window = 0.5, blur = 8 }
		end,
	},
	ui.button {
		id = "untune",
		label = "Untune",
		on_click = function()
			horizon.HzTheme.glass_alpha { popup = false, window = false, pane = false, blur = false }
		end,
	},
	ui.button {
		id = "window-glass",
		label = "Window glass",
		on_click = function()
			local state = horizon.HzTheme.window_glass()
			horizon.HzTheme.window_glass(not state:peek())
		end,
	},
	ui.button {
		id = "tune-pane",
		label = "Tune panes",
		on_click = function()
			horizon.HzTheme.glass_alpha { pane = 0.4 }
		end,
	},
	ui.button {
		id = "glass-off",
		label = "Glass off",
		on_click = function()
			horizon.HzTheme.glass(false)
		end,
	},
	ui.button {
		id = "glass-on",
		label = "Glass on",
		on_click = function()
			horizon.HzTheme.glass(true)
		end,
	},
	ui.button {
		id = "reduce",
		label = "Reduce transparency",
		on_click = function()
			reduced:set(not reduced:peek())
		end,
	},
	horizon.HzTooltip.Bubble { text = "Run tests" },
}
