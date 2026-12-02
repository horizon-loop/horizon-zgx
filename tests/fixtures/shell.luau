-- The shell components with ids on what tests/shell.test.luau drives: a
-- split pane over a size state (`split`), a second-fixed one (`split2`) and
-- a collapsible one (`folded`); editor tabs over `tabs`/`active` (closing
-- records `closed`); a dock bar recording `presses`; a run control over
-- `config`; and an app frame over `tools`, its left panel counting `hides`.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local split = ui.state("split", 200)
local split2 = ui.state("split2", 100)
local folded = ui.state("folded", false)
local tabs = ui.state("tabs", {
	{ id = "a", label = "A.kt" },
	{ id = "b", label = "B.kt", is_dirty = true },
	{ id = "c", label = "C.md", is_pinned = true },
})
local active = ui.state("active", "a")
local closed = ui.state("closed", "")
local presses = ui.state("presses", "")
local config = ui.state("config", "InvoiceServiceTest")
local tools = ui.state("tools", { left_open = true, right_open = false, bottom_open = true, bottom_tool = "console" })
local hides = ui.state("hides", 0)

local function box(id: string): Node
	return ui.div { id = id, grow = 1 }
end

return ui.column {
	w = 800,
	ui.row {
		h = 120,
		w_full = true,
		horizon.HzSplitPane {
			size = split,
			min = 120,
			max = 320,
			label = "Resize sidebar",
			first = box("split-first"),
			second = box("split-second"),
		},
	},
	ui.row {
		h = 120,
		w_full = true,
		horizon.HzSplitPane {
			size = split2,
			fixed = "second",
			min = 80,
			max = 300,
			bare = true,
			label = "Resize right",
			first = box("split2-first"),
			second = box("split2-second"),
		},
	},
	ui.row {
		h = 120,
		w_full = true,
		horizon.HzSplitPane {
			default_size = 160,
			collapsed = folded,
			animated = true,
			bare = true,
			label = "Resize folded",
			first = box("folded-first"),
			second = box("folded-second"),
		},
	},
	ui.row {
		id = "tabs-row",
		w_full = true,
		horizon.HzEditorTabs {
			tabs = tabs,
			active = active,
			on_close = function(id: string)
				closed:set(id)
				for i, t in tabs:peek() do
					if t.id == id then
						tabs:remove(i)
						break
					end
				end
			end,
		},
	},
	ui.row {
		id = "dock",
		h = 240,
		horizon.HzDockBar {
			top = { { id = "files", label = "Files", icon = "folderTree" } },
			bottom = { { id = "issues", label = "Issues", icon = "warning", badge = 3 } },
			default_active = "files",
			on_press = function(id: string, next: boolean)
				presses:set(`{id}:{next}`)
			end,
		},
	},
	ui.row { id = "run", horizon.HzRunControl { configuration = config } },
	ui.column {
		id = "frame",
		h = 600,
		w_full = true,
		horizon.HzAppFrame {
			tool_windows = tools,
			title_bar = horizon.HzTitleBar { project = "kotlin-service" },
			left = horizon.HzDockPanel {
				title = "Project",
				on_hide = function()
					hides:set(hides:peek() + 1)
				end,
			},
			bottom = function(tool: string): Node
				return horizon.HzDockPanel { title = if tool == "issues" then "Issues" else "Console" }
			end,
			editor = box("frame-editor"),
			status_bar = horizon.HzStatusBar {},
		},
	},
}
