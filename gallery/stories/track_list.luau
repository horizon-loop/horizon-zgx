-- HzTrackList: the web's demo projects with the first selected and the
-- hover highlight pinned on the third; and a dense file menu with trailing
-- shortcuts, a description and a disabled row. Web references:
-- tools/references/stories.tsx `track-list`, `track-list-dense`.

local horizon = require("@horizon")

-- The web's `DEFAULT_ITEMS` (native `HzTrackItem.demo`).
local PROJECTS = {
	{ id = "kotlin-service", label = "kotlin-service", description = "~/work/kotlin-service" },
	{ id = "web-console", label = "web-console", description = "~/work/web-console" },
	{ id = "billing-api", label = "billing-api", description = "~/work/billing-api" },
	{ id = "data-pipeline", label = "data-pipeline", description = "~/work/data/pipeline" },
	{ id = "design-system", label = "design-system", description = "~/dev/design-system" },
	{ id = "infra", label = "infra", description = "~/work/infra" },
}

local MENU = {
	{ id = "open", label = "Open project", trailing = "⌘O" },
	{ id = "recent", label = "Recent", description = "6 items" },
	{ id = "clone", label = "Clone repository", trailing = "⌘⇧C" },
	{ id = "close", label = "Close project", disabled = true },
}

return {
	{
		id = "track-list",
		component = "HzTrackList",
		w = 320,
		h = 232,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.8",
				horizon.HzTrackList {
					items = PROJECTS,
					default_value = "kotlin-service",
					highlighted = "billing-api",
					label = "Projects",
				},
			}
		end,
	},
	{
		id = "track-list-dense",
		component = "HzTrackList",
		w = 240,
		h = 120,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.8",
				horizon.HzTrackList { items = MENU, default_value = "recent", dense = true, label = "File" },
			}
		end,
	},
}
