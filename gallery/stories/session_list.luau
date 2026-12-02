-- HzSessionList: four of the web's demo sessions (working, waiting and
-- unread, failed, done), the first selected, the hover highlight pinned on
-- the third. Rendered static (`horizon.static`): the working session's
-- status dot doesn't pulse, as the reference is shot with reduced motion.
-- Web reference: tools/references/stories.tsx `session-list`.

local horizon = require("@horizon")

-- The first four of the web's `DEMO_SESSIONS`.
local SESSIONS = {
	{
		id = "s1",
		title = "Move InvoiceService onto RateTable",
		status = "acting",
		updated = "now",
		branch = "rate-table-refactor",
		changes = { added = 42, removed = 31 },
	},
	{
		id = "s2",
		title = "Approve the ledger export change",
		status = "waiting",
		updated = "2m",
		branch = "ledger-export",
		changes = { added = 8, removed = 2 },
		unread = true,
	},
	{
		id = "s3",
		title = "Fix flaky currency rounding test",
		status = "error",
		updated = "14m",
		branch = "fix-rounding-test",
		changes = { added = 3, removed = 3 },
	},
	{
		id = "s4",
		title = "Document the RateTable cache",
		status = "done",
		updated = "1h",
		branch = "docs-rate-table",
		changes = { added = 64, removed = 0 },
	},
}

return {
	{
		id = "session-list",
		component = "HzSessionList",
		w = 340,
		h = 280,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.8",
				provide = { ["horizon.static"] = true },
				horizon.HzSessionList {
					sessions = SESSIONS,
					default_selection = "s1",
					highlighted = "s3",
				},
			}
		end,
	},
}
