-- HzAttachmentChip: token counts, a size, a long name capped, and the
-- remove button. Web reference (AttachmentChip's markup):
-- tools/references/stories.tsx `attachment-chip`.

local horizon = require("@horizon")
local HzAttachmentChip = horizon.HzAttachmentChip

return {
	{
		id = "attachment-chip",
		component = "HzAttachmentChip",
		w = 600,
		h = 104,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.8",
				items = "start",
				ui.row {
					gap = "$horizon.space.8",
					HzAttachmentChip { attachment = { id = "a", name = "Main.kt", tokens = 1240 } },
					HzAttachmentChip { attachment = { id = "b", name = "schema.sql", tokens = 860 } },
					HzAttachmentChip { attachment = { id = "c", name = "screenshot.png", size = "248 KB" } },
				},
				ui.row {
					gap = "$horizon.space.8",
					HzAttachmentChip {
						attachment = { id = "d", name = "payments-reconciliation-report-2026.md", tokens = 84200 },
					},
					HzAttachmentChip { attachment = { id = "e", name = "notes.txt", size = "2 KB" }, on_remove = function() end },
				},
			}
		end,
	},
}
