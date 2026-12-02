-- HzToolbar and HzSidebar with ids on what tests/navigation_bars.test.luau
-- measures: a toolbar of three keys (the second a toggle over `note`) and a
-- search counting `opens`; a sidebar over `page` and `rail`.

local horizon = require("@horizon")
local HzKey = horizon.HzKey
horizon.HzTheme.setup()

local picks = ui.state("picks", "")
local note = ui.state("note", false)
local opens = ui.state("opens", 0)
local page = ui.state("page", "agents")
local rail = ui.state("rail", false)

local function pick(name: string): () -> ()
	return function()
		picks:append(name)
	end
end

return ui.row {
	h = 600,
	gap = "$horizon.space.16",
	horizon.HzSidebar {
		id = "sidebar",
		selection = page,
		collapsed = rail,
		sections = {
			{
				id = "main",
				title = "Workspace",
				items = {
					{ id = "agents", label = "Agents", icon = "bot" },
					{
						id = "evals",
						label = "Evals",
						icon = "test",
						children = {
							{ id = "smoke", label = "Smoke" },
							{ id = "regression", label = "Regression" },
						},
					},
					{ id = "runs", label = "Runs", icon = "play", badge = { text = "3" } },
					{ id = "chat", label = "A chat" },
				},
			},
		},
	},
	ui.column {
		p = "$horizon.space.20",
		horizon.HzToolbar {
			id = "toolbar",
			HzKey { icon = "pointer", label = "Select", action = pick("a") },
			HzKey { icon = "stickyNote", label = "Note", is_on = note, action = pick("b") },
			HzKey { icon = "image", label = "Image", action = pick("c") },
			horizon.HzToolbarSeparator {},
			horizon.HzToolbarSearch {
				id = "search",
				shortcut = { "⌘", "K" },
				on_open = function()
					opens:set(opens:peek() + 1)
				end,
			},
		},
	},
}
