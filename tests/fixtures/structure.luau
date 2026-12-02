-- The structure components with ids on what tests/structure.test.luau
-- measures: a keyed group over a list state (`files`), a static group, a
-- card, and a tab bar over a selection state (`tab`).

local horizon = require("@horizon")
horizon.HzTheme.setup()

local files = ui.state("files", {
	{ id = "a", title = "Alpha", subtitle = "first" },
	{ id = "b", title = "Beta" },
	{ id = "c", title = "Gamma" },
})
local tab = ui.state("tab", 1)
local pressed = ui.state("pressed", 0)
local opened = ui.state("opened", 0)
local backs = ui.state("backs", 0)

return ui.column {
	w = 400,
	p = "$horizon.space.20",
	gap = "$horizon.space.16",
	horizon.HzListGroup { id = "keyed", items = files },
	horizon.HzListGroup {
		id = "static",
		horizon.HzRow {
			id = "lead-row",
			title = "Inbox",
			lead = { icon = "inbox", tone = "accent" },
			chevron = "chevronRight",
			action = function()
				pressed:set(pressed:peek() + 1)
			end,
		},
		horizon.HzRow { id = "plain-row", title = "Version" },
	},
	horizon.HzCard { id = "card", title = "Build", footer = "Done" },
	horizon.HzCard {
		id = "live-card",
		title = "Open",
		interactive = true,
		action = function()
			opened:set(opened:peek() + 1)
		end,
	},
	horizon.HzNavBar {
		id = "nav",
		title = "Settings",
		on_back = function()
			backs:set(backs:peek() + 1)
		end,
	},
	horizon.HzSectionLabel { id = "label", text = "Recent" },
	horizon.HzTabBar {
		id = "tabs",
		items = {
			{ title = "Home", icon = "inbox" },
			{ title = "Agents", icon = "bot" },
			{ title = "Settings", icon = "gear", badge = "2" },
		},
		selection = tab,
	},
}
