-- The command palette's items (⌘K): the project's files, their functions
-- (symbols, which reveal their line) and the IDE's actions.

local horizon = require("@horizon")
local project = require("./project")
local S = require("./state")
local R = require("./run")
local A = require("../agent/engine")

local M = {}

-- Set by the app: puts the caret on a line of a file.
M.reveal = nil :: ((id: string, line: number) -> ())?

function M.items(): { any }
	local items = {}
	for _, f in project.FILES do
		table.insert(items, {
			id = `file:{f.id}`,
			label = f.name,
			group = "Files",
			kind = horizon.HzFileIcon.kind_from_name(f.name),
			detail = string.match(f.path, "^(.*)/[^/]+$") or "root",
			on_select = function()
				S.open(f.id)
			end,
		})
	end
	for _, f in project.FILES do
		local n = 0
		for line in string.gmatch(f.text, "([^\n]*)\n") do
			n += 1
			local name = string.match(line, "fun ([%w_]+)%(")
			if name then
				local at = n
				table.insert(items, {
					id = `sym:{f.id}:{name}`,
					label = `{name}()`,
					group = "Symbols",
					icon = "hash",
					detail = f.name,
					on_select = function()
						if M.reveal then
							M.reveal(f.id, at)
						end
					end,
				})
			end
		end
	end
	local function action(id: string, label: string, icon: string, run: () -> (), shortcut: { string }?, ai: boolean?)
		table.insert(items, {
			id = id,
			label = label,
			group = "Actions",
			icon = icon,
			ai_icon = ai,
			shortcut = shortcut,
			on_select = run,
		})
	end
	action("ask", "Ask Apollo to review its change", "sparkles", function()
		S.tool_windows:set_key("right_open", true)
		A.send("Review your change")
	end, nil, true)
	action("review", "Review changes", "diff", function()
		S.review_open:set(true)
	end, { "⌘", "⇧", "R" })
	action("run", "Run InvoiceServiceTest", "play", R.start, { "⌃", "R" })
	action("save", "Save file", "save", function()
		S.save()
	end, { "⌘", "S" })
	action("theme", "Toggle dark / light theme", "moon", S.toggle_theme, { "⌘", "⇧", "L" })
	action("settings", "Open settings", "settings", function()
		S.settings_open:set(true)
	end, { "⌘", "," })
	action("files", "Toggle Files panel", "panelLeft", function()
		S.toggle("left_open")
	end, { "⌘", "B" })
	action("console", "Toggle Console panel", "panelBottom", function()
		S.toggle("bottom_open")
	end, { "⌘", "J" })
	action("apollo", "Toggle Apollo panel", "panelRight", function()
		S.toggle("right_open")
	end, { "⌘", "⌥", "B" })
	action("glass", "Toggle glass controls", "layers", S.toggle_glass_bar, { "⌥", "⌘", "G" })
	action("clear", "Clear the Apollo conversation", "trash", A.clear)
	return items
end

return M
