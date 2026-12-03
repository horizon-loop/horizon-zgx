-- The web overlays with ids on what tests/web_overlays.test.luau drives: a
-- confirm popover (counting confirms), a hover card, a selection toolbar
-- (the last action heard), a context tray over a list state (removing and
-- pinning in place), collapsibles (one bound to a state), skeletons and a
-- loader. Motion is off (`horizon.static`), as in the gallery.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local confirmed = ui.state("confirmed", 0)
local confirm_open = ui.state("confirm_open", false)
local heard = ui.state("heard", "")
local details = ui.state("details", false)
local context = ui.state("context", {
	{ id = "c1", kind = "file", label = "RateTable.kt", detail = "billing/", tokens = 1200, pinned = true },
	{ id = "c2", kind = "symbol", label = "RateTable.lookup", detail = "function", tokens = 90 },
	{ id = "c3", kind = "url", label = "Rate table notes", detail = "docs.example.com", tokens = 2100 },
})

local function index_of(id: string): number?
	for i, item in context:peek() do
		if item.id == id then
			return i
		end
	end
	return nil
end

return ui.column {
	provide = { ["horizon.static"] = true },
	gap = "$horizon.space.16",
	p = "$horizon.space.20",
	horizon.HzConfirmPopover {
		title = "Delete branch?",
		description = "This can't be undone.",
		confirm_label = "Delete",
		is_presented = confirm_open,
		on_confirm = function()
			confirmed:set(confirmed:peek() + 1)
		end,
		trigger = function(toggle)
			return horizon.HzButton { id = "confirm-trigger", title = "Delete branch", variant = "ghost", action = toggle }
		end,
	},
	horizon.HzHoverCard {
		trigger = ui.column { id = "card-trigger", horizon.HzResourceChip { name = "payments-service", action = function() end } },
		ui.text { "Handles invoices.", id = "card-body" },
	},
	ui.column {
		id = "toolbar",
		horizon.HzSelectionToolbar {
			text = "rates.lookup",
			actions = { { id = "ask", label = "Ask", ai = true, shortcut = "⌘⇧L" }, { id = "copy", label = "Copy" } },
			on_action = function(id, text)
				heard:set(`{id}:{text}`)
			end,
		},
	},
	ui.column {
		id = "tray",
		horizon.HzContextTray {
			items = context,
			on_remove = function(id)
				local i = index_of(id)
				if i then
					context:remove(i)
				end
			end,
			on_pin_change = function(id, pinned)
				local i = index_of(id)
				if i then
					context:set_key({ i, "pinned" }, pinned)
				end
			end,
		},
	},
	ui.column {
		id = "advanced",
		horizon.HzCollapsible { title = "Advanced options", is_open = details, meta = "3", ui.text { "Timeout 30 s" } },
	},
	ui.column {
		id = "closed",
		horizon.HzCollapsible { title = "Request headers", variant = "caps", ui.text { "Accept: */*" } },
	},
	ui.column { id = "skeleton-3", w = 200, horizon.HzSkeleton {} },
	ui.column { id = "skeleton-1", w = 200, horizon.HzSkeleton { width = 50 } },
	ui.column { id = "loader", horizon.HzLoader { label = "Loading workspace" } },
}
