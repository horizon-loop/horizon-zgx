-- HzDockBar and HzDockPanel: the web's left and right stripes with their
-- counts (Files and Console pressed on the left, Apollo on the right), and
-- a Console panel with underline tabs over a few lines of output. Web
-- references: tools/references/stories.tsx `dock-bar`, `dock-panel`.

local horizon = require("@horizon")
local HzDockBar = horizon.HzDockBar
local HzDockPanel = horizon.HzDockPanel
local DEMO = require("@horizon/dock").DEMO

local function line(text: string): Node
	return ui.text { text, literal = true, color = "$horizon.color.fg_muted" }
end

return {
	{
		id = "dock-bar",
		component = "HzDockBar",
		w = 160,
		h = 300,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.row {
				h_full = true,
				justify = "between",
				HzDockBar { side = "left", top = DEMO.left.top, bottom = DEMO.left.bottom, pressed = { "files", "console" } },
				HzDockBar { side = "right", top = DEMO.right.top, bottom = DEMO.right.bottom, pressed = { "apollo" } },
			}
		end,
	},
	{
		id = "dock-panel",
		component = "HzDockPanel",
		w = 420,
		h = 240,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.column {
				h_full = true,
				p = "$horizon.space.12",
				HzDockPanel {
					title = "Console",
					tabs = {
						{ id = "output", label = "Output" },
						-- (A count.)
						{ id = "problems", label = "Problems", count = 3 },
						{ id = "terminal", label = "Terminal" },
					},
					ui.column {
						p = "$horizon.space.12",
						gap = "$horizon.space.4",
						line("Compiling 14 sources"),
						line("BUILD SUCCESSFUL in 2s"),
					},
				},
			}
		end,
	},
}
