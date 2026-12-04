-- Review changes: Apollo's two hunks in an HzDiffReview on a right HzSheet.
-- Accepting a hunk applies it to the file's buffer (the tab turns dirty and
-- the editor shows it); rejecting leaves the file alone. A hunk whose lines
-- the file no longer holds (edited since) goes back to pending.

local horizon = require("@horizon")
local project = require("./project")
local S = require("./state")

local function decide(file: number, hunk_id: string, decision: string)
	local entry = S.diff:peek()[file]
	if not entry or decision ~= "accepted" then
		return
	end
	local hunk
	for _, h in entry.hunks do
		if h.id == hunk_id then
			hunk = h
		end
	end
	local buffer = S.buffers[entry.id]
	local name = project.BY_ID[entry.id].name
	local applied = hunk and project.apply_hunk(buffer:peek(), hunk)
	if not applied then
		S.diff:set_key({ file, "hunks", { id = hunk_id }, "status" }, "pending")
		horizon.HzToast.show {
			message = `Can't apply to {name}`,
			description = "The file changed since Apollo read it.",
			tone = "danger",
		}
		return
	end
	buffer:set(applied)
	horizon.HzToast.show {
		message = `Applied to {name}`,
		description = "Save with ⌘S, or run the tests.",
		tone = "success",
		action_title = "Open",
		action = function()
			S.review_open:set(false)
			S.open(entry.id)
		end,
	}
end

return ui.component(function(): Node
	return horizon.HzSheet {
		open = S.review_open,
		side = "right",
		-- AdeScreen's Review changes sheet.
		width = 640,
		title = "Review changes",
		description = "2 files changed by Apollo",
		footer = {
			horizon.HzButton {
				title = "Reset review",
				variant = "ghost",
				action = function()
					S.diff:set(project.DIFF)
				end,
			},
			horizon.HzButton {
				title = "Done",
				variant = "primary",
				action = function()
					S.review_open:set(false)
				end,
			},
		},
		horizon.HzDiffReview { files = S.diff, on_hunk_decision = decide },
	}
end)
