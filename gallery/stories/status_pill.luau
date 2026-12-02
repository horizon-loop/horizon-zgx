-- HzStatusPill in its still statuses (syncing turns, so no story shows it).
-- Web reference (StatusPill): tools/references/stories.tsx `status-pill`.

local horizon = require("@horizon")
local HzStatusPill = horizon.HzStatusPill

return {
	{
		id = "status-pill",
		component = "HzStatusPill",
		w = 600,
		h = 136,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				items = "start",
				ui.row {
					gap = "$horizon.space.8",
					HzStatusPill { status = "ok", label = "Synced", detail = "2m ago" },
					HzStatusPill { status = "warning", label = "Degraded" },
					HzStatusPill { status = "error", label = "Offline", detail = "retrying" },
				},
				ui.row {
					gap = "$horizon.space.8",
					HzStatusPill { status = "ai", label = "Agent", detail = "planning" },
					HzStatusPill { status = "idle", label = "Idle" },
				},
			}
		end,
	},
}
