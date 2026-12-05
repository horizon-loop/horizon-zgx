-- Apollo IDE: the IDE from horizonui.dev's hero (horizon-ui
-- playground/src/screens/AdeScreen.tsx and site/src/home/HeroAgent.tsx) as
-- a zgx app on horizon-zgx. A project tree, editor tabs over editable,
-- highlighted files, the run console and its issues, and Apollo: a scripted
-- agent streaming A2UI surfaces whose actions it answers. README.md says
-- what to try.

local horizon = require("@horizon")
local project = require("./ide/project")
local S = require("./ide/state")
local R = require("./ide/run")
local A = require("./agent/engine")
local Editor = require("./ide/editor")
local Apollo = require("./ide/apollo")
local Review = require("./ide/review")
local Settings = require("./ide/settings")
local GlassBar = require("./ide/glass_bar")
local palette = require("./ide/palette")

horizon.HzTheme.setup()

-- Inter and JetBrains Mono (zgx-run registers no fonts): the repository's
-- copies, the ones the harness shoots with. Until they load, and if they
-- can't, the system's faces stand in.
ui.task(function()
	for _, name in {
		"Inter-Regular",
		"Inter-Medium",
		"Inter-SemiBold",
		"Inter-Bold",
		"JetBrainsMono-Regular",
		"JetBrainsMono-Medium",
	} do
		local ok, err = pcall(function()
			ui.load_font(`../../harness/fonts/{name}.ttf`):await()
		end)
		-- (Headless, under `zgx test`, no fonts are added: nothing to say.)
		if not ok and not string.find(tostring(err), "no fonts are added", 1, true) then
			print(`fonts: {name}: {err}`)
		end
	end
end)

-- The theme setting: Horizon dark or light, or the system's.
ui.effect(function()
	local theme = S.theme:get()
	if theme == "dark" or theme == "light" then
		ui.theme.set(horizon.HzTheme.names[theme])
	else
		ui.theme.follow_system(horizon.HzTheme.names)
	end
end)

-- The glass setting: frosted menus, popovers, tooltips and dialogs
-- (HzTheme.glass, a prototype of the library's, off unless asked for).
ui.effect(function()
	horizon.HzTheme.glass(S.glass:get())
end)

-- Window glass: zgx.json gives the window the platform's glass
-- (`"glass": true`); the frame's surfaces go translucent over it while the
-- setting is on (HzTheme.window_glass), solid otherwise.
ui.effect(function()
	horizon.HzTheme.window_glass(S.window_glass:get())
end)

-- The tree's single click previews a file; its double click (activate)
-- keeps the tab. The tree follows the shown tab.
ui.effect(function()
	local id = S.selected_file:get()
	if id and project.BY_ID[id] then
		S.open(id, true)
	end
end)
ui.effect(function()
	local id = S.active:get()
	if id then
		S.selected_file:set(id)
	end
end)

-- The bottom panel's tabs and the frame's bottom tool are one choice.
ui.effect(function()
	S.tool_windows:set_key("bottom_tool", S.bottom_tab:get())
end)
ui.effect(function()
	S.bottom_tab:set(S.tool_windows:get().bottom_tool)
end)

local toggle = S.toggle
local toggle_theme = S.toggle_theme

-- Commands: the menu bar and their keys (zgx takes them only here).
horizon.HzCommandPalette.hotkey(S.palette_open)
ui.command { id = "ide.save", title = "Save", menu = "File", key = "cmd+s", run = S.save }
ui.command {
	id = "ide.settings",
	title = "Settings…",
	menu = "File",
	key = "cmd+,",
	run = function()
		S.settings_open:set(true)
	end,
}
ui.command {
	id = "ide.files",
	title = "Toggle Files",
	menu = "View",
	key = "cmd+b",
	run = function()
		toggle("left_open")
	end,
}
ui.command {
	id = "ide.console",
	title = "Toggle Console",
	menu = "View",
	key = "cmd+j",
	run = function()
		toggle("bottom_open")
	end,
}
ui.command {
	id = "ide.apollo",
	title = "Toggle Apollo",
	menu = "View",
	key = "cmd+alt+b",
	run = function()
		toggle("right_open")
	end,
}
ui.command { id = "ide.theme", title = "Toggle Dark/Light", menu = "View", key = "cmd+shift+l", run = toggle_theme }
ui.command { id = "ide.run", title = "Run Tests", menu = "Run", key = "ctrl+r", run = R.start }
ui.command {
	id = "ide.review",
	title = "Review Changes",
	menu = "Run",
	key = "cmd+shift+r",
	run = function()
		S.review_open:set(true)
	end,
}
ui.command {
	id = "ide.tab_left",
	title = "Move Tab Left",
	menu = "Window",
	key = "ctrl+shift+pageup",
	run = function()
		local at = S.tab_index(S.active:peek() or "")
		if at then
			S.move_tab(at, at - 1)
		end
	end,
}
ui.command {
	id = "ide.tab_right",
	title = "Move Tab Right",
	menu = "Window",
	key = "ctrl+shift+pagedown",
	run = function()
		local at = S.tab_index(S.active:peek() or "")
		if at then
			S.move_tab(at, at + 1)
		end
	end,
}
ui.command { id = "ide.stop", title = "Stop Apollo", menu = "Run", key = "cmd+.", run = A.stop }
ui.command {
	id = "ide.glass",
	title = "Glass Controls",
	menu = "View",
	key = "cmd+alt+g",
	run = S.toggle_glass_bar,
}

-- Puts the caret on `line` of file `id` and shows it.
local function reveal(id: string, line: number)
	S.open(id)
	local el = S.editor_refs[id] and S.editor_refs[id]:peek()
	if not el then
		return
	end
	local text = S.buffers[id]:peek()
	local at, n = 0, 1
	while n < line do
		local nl = string.find(text, "\n", at + 1, true)
		if not nl then
			break
		end
		at, n = nl, n + 1
	end
	el:focus()
	el:set_selection_bytes(at, at)
	ui.editor.scroll_to_line(el, line, { align = "center" })
end
palette.reveal = reveal

local FILE_BY_NAME: { [string]: string } = {}
for _, f in project.FILES do
	FILE_BY_NAME[f.name] = f.id
end

local title_bar = ui.presence(function(): string
	return `{A.run:get().phase ~= "idle"}|{S.run_status:get()}`
end, function(key: string): Node
	local working, status = string.match(key, "^([^|]*)|(.*)$")
	return horizon.HzTitleBar {
		project = project.NAME,
		branch = project.BRANCH,
		platform = "mac",
		lights = "native",
		ai_active = working == "true",
		on_stop = function()
			A.stop()
			if S.run_status:peek() ~= "idle" then
				R.stop()
			end
		end,
		on_search = function()
			S.palette_open:set(true)
		end,
		on_settings = function()
			S.settings_open:set(true)
		end,
		on_ask_apollo = function()
			S.tool_windows:set_key("right_open", true)
		end,
		on_project_click = function()
			horizon.HzToast.show { message = project.NAME, description = "The one project in this demo.", tone = "info" }
		end,
		on_branch_click = function()
			horizon.HzToast.show { message = project.BRANCH, description = "Branches aren't wired in this demo.", tone = "info" }
		end,
		run_widget = horizon.HzRunControl {
			configurations = { "InvoiceServiceTest", "All tests" },
			configuration = S.run_config,
			status = status :: any,
			on_run = R.start,
			on_debug = R.start,
			on_stop = R.stop,
		},
	}
end, { w_full = true })

local files = horizon.HzDockPanel {
	title = "Files",
	on_hide = function()
		S.tool_windows:set_key("left_open", false)
	end,
	horizon.HzTree {
		id = "tree",
		label = "Project files",
		nodes = project.TREE,
		expanded = S.expanded,
		selected = S.selected_file,
		on_activate = function(node: any)
			if project.BY_ID[node.id] then
				S.open(node.id)
			end
		end,
	},
}

local function bottom(_tool: string): Node
	return ui.presence(function(): number
		return #R.problems:get()
	end, function(count: number): Node
		return horizon.HzDockPanel {
			title = "Run",
			scrolls = false,
			tabs = { { id = "console", label = "Console" }, { id = "issues", label = "Issues", count = count } },
			active_tab = S.bottom_tab,
			on_hide = function()
				S.tool_windows:set_key("bottom_open", false)
			end,
			-- Both stay mounted (the console keeps its scroll), one shown.
			ui.column {
				grow = 1,
				min_h = 0,
				w_full = true,
				hidden = function(): boolean
					return S.bottom_tab:get() ~= "console"
				end,
				horizon.HzTerminal { lines = S.terminal, cwd = "~/kotlin-service", follow = true },
			},
			ui.column {
				grow = 1,
				min_h = 0,
				w_full = true,
				hidden = function(): boolean
					return S.bottom_tab:get() ~= "issues"
				end,
				horizon.HzProblemsList {
					id = "problems",
					problems = R.problems,
					on_open = function(p: any)
						local id = FILE_BY_NAME[p.file]
						if id then
							reveal(id, p.line)
						end
					end,
					on_quick_fix = R.quick_fix,
				},
			},
		}
	end, { w_full = true, h_full = true })
end

local status_bar = horizon.HzStatusBar {
	leading = ui.presence(function(): string
		return S.active:get() or ""
	end, function(id: string): Node
		local items = { { label = project.NAME } }
		local f = project.BY_ID[id]
		if f then
			for _, part in string.split(f.path, "/") do
				table.insert(items, { label = part })
			end
		end
		return horizon.HzBreadcrumbs { items = items, size = "sm", max_items = 5 }
	end),
	trailing = {
		ui.presence(function(): string
			local c = S.caret:get()
			return `{c.line}:{c.column}`
		end, function(text: string): Node
			return horizon.HzStatusBar.Item { text = text, mono = true, tooltip = "Line:Column" }
		end),
		horizon.HzStatusBar.Item { text = "UTF-8" },
		horizon.HzStatusBar.Item {
			text = "Glass",
			icon = "layers",
			tooltip = "Glass controls (⌥⌘G)",
			action = S.toggle_glass_bar,
		},
		horizon.HzStatusBar.Item { text = project.BRANCH, icon = "gitBranch" },
		ui.presence(function(): string
			local _, detail = A.status()
			return if A.run:get().phase == "idle" then "Apollo · idle" else `Apollo · {string.lower(detail)}`
		end, function(text: string): Node
			return horizon.HzStatusBar.Item {
				text = text,
				icon = "sparkles",
				tone = "ai",
				shimmers = text ~= "Apollo · idle",
				action = function()
					S.tool_windows:set_key("right_open", true)
				end,
			}
		end),
		ui.presence(function(): string
			return if ui.theme.kind() == "light" then "light" else "dark"
		end, function(kind: string): Node
			local dark = kind == "dark"
			return horizon.HzStatusBar.Item {
				text = if dark then "Dark" else "Light",
				icon = if dark then "moon" else "sun",
				tooltip = "Switch theme (⌘⇧L)",
				action = toggle_theme,
			}
		end),
	},
}

return ui.column {
	w_full = true,
	h_full = true,
	relative = true,
	-- The frame paints the window's canvas (glass under window glass).
	bg = horizon.hzDepth.pane_clear("$horizon.color.canvas"),
	horizon.HzAppFrame {
		tool_windows = S.tool_windows,
		left_width = S.left_width,
		right_width = S.right_width,
		bottom_height = S.bottom_height,
		title_bar = title_bar,
		left = files,
		right = Apollo {},
		bottom = bottom,
		editor = Editor {},
		status_bar = status_bar,
	},
	Review {},
	Settings {},
	GlassBar {},
	horizon.HzCommandPalette {
		is_presented = S.palette_open,
		query = S.palette_query,
		items = palette.items(),
		placeholder = "Search files, symbols and actions",
	},
	horizon.HzToast.Stack {},
}
