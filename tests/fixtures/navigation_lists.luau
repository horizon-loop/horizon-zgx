-- The navigation lists (HzTree, HzTrackList, HzSessionList) with ids on what
-- tests/navigation_lists.test.luau measures: a tree over an expanded set
-- (`tree_open`) and a selection (`tree_sel`), a track list over `track_sel`,
-- a session list over `session_sel`; activations counted in `activated`.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local tree_open = ui.state("tree_open", { src = true } :: { [string]: boolean })
local tree_sel = ui.state("tree_sel", "src" :: string?)
local track_sel = ui.state("track_sel", "beta" :: string?)
local session_sel = ui.state("session_sel", "s2" :: string?)
local activated = ui.state("activated", "")
local news = ui.state("news", 0)

local NODES = {
	{
		id = "src",
		label = "src",
		kind = "folder",
		children = {
			{ id = "app", label = "App.kt", kind = "kotlin" },
			{ id = "api", label = "Api.kt", kind = "kotlin", status = "modified" },
			{ id = "old", label = "Old.kt", kind = "kotlin", status = "deleted" },
			{ id = "lib", label = "lib", kind = "folder", children = { { id = "util", label = "Util.kt", kind = "kotlin" } } },
		},
	},
	{ id = "build", label = "build", kind = "folder", disabled = true, children = { { id = "out", label = "out" } } },
	{ id = "readme", label = "README.md", kind = "md", badge = "2", meta = "docs" },
	{ id = "rules", label = "rules.md", kind = "md" },
}

return ui.column {
	w = 400,
	p = "$horizon.space.20",
	gap = "$horizon.space.16",
	horizon.HzTree {
		id = "tree",
		nodes = NODES,
		expanded = tree_open,
		selected = tree_sel,
		on_activate = function(node)
			activated:set(`tree:{node.id}`)
		end,
	},
	horizon.HzTrackList {
		id = "track",
		label = "Projects",
		items = {
			{ id = "alpha", label = "alpha", description = "~/alpha" },
			{ id = "beta", label = "beta", description = "~/beta" },
			{ id = "gamma", label = "gamma", disabled = true },
			{ id = "delta", label = "delta", trailing = "⌘D" },
		},
		value = track_sel,
		on_activate = function(id: string)
			activated:set(`track:{id}`)
		end,
	},
	horizon.HzTrackList {
		id = "dense",
		label = "Dense",
		dense = true,
		items = { { id = "one", label = "One" }, { id = "two", label = "Two" } },
	},
	horizon.HzSessionList {
		id = "sessions",
		sessions = {
			{ id = "s1", title = "Refactor rates", status = "done", updated = "now", branch = "rates", changes = { added = 4, removed = 1 } },
			{ id = "s2", title = "Approve export", status = "waiting", updated = "2m", unread = true },
			{ id = "s3", title = "Fix test", status = "error", updated = "1h" },
		},
		selection = session_sel,
		on_new = function()
			news:set(news:peek() + 1)
		end,
	},
}
