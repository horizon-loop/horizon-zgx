-- What the IDE sample (samples/ide) needed of the library: a dock panel
-- whose body its child fills, a terminal that follows its output, editor
-- tabs that reorder, a sheet of a given width, and a basic TextField named
-- by the HorizonUI FormField around it.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local tabs = ui.state("tabs", {
	{ id = "a", label = "A.kt" },
	{ id = "b", label = "B.kt" },
	{ id = "c", label = "C.kt" },
})
local lines = ui.state("lines", {} :: { any })
for i = 1, 40 do
	lines:push({ text = `line {i}` })
end
local sheet_open = ui.state("sheet_open", false)

local session = horizon.a2ui.session {}
session:process(
	[=[[{"version":"1.0","createSurface":{"surfaceId":"f","catalogId":"https://horizonui.dev/a2ui/v1/catalog.json"}},{"version":"1.0","updateComponents":{"surfaceId":"f","components":[{"id":"root","component":"FormField","label":"Branch","child":"name"},{"id":"name","component":"TextField","value":"main"}]}}]]=]
)

return ui.column {
	w_full = true,
	h_full = true,
	ui.column {
		id = "panel",
		h = 300,
		w = 400,
		horizon.HzDockPanel {
			title = "Chat",
			scrolls = false,
			ui.column { id = "filler", grow = 1, w_full = true },
		},
	},
	ui.column {
		id = "console",
		h = 120,
		w = 400,
		horizon.HzTerminal { lines = lines, follow = true },
	},
	horizon.HzEditorTabs {
		tabs = tabs,
		on_reorder = function(from: number, to: number)
			local item = tabs:remove(from)
			tabs:insert(to, item)
		end,
	},
	horizon.HzSheet { open = sheet_open, width = 640, title = "Wide", ui.div { id = "sheet-body", w_full = true } },
	ui.column { id = "form", w = 400, horizon.HzA2uiSurface { session = session, surface = "f", w_full = true } },
}
