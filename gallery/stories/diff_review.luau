-- HzDiffReview: InvoiceService.kt's two hunks unified and split, and the
-- whole demo change decided (receipts; the bulk buttons off). Data:
-- horizon-ui's DEMO_DIFF. Web references: tools/references/stories.tsx
-- `diff-review`, `diff-review-split`, `diff-review-statuses`.

local horizon = require("@horizon")
local data = require("./review_data")
local HzDiffReview = horizon.HzDiffReview

local function first(): { any }
	return { data.diff()[1] }
end

-- Every hunk decided: the first accepted, the second rejected, the third
-- accepted.
local function decided(): { any }
	local files = data.diff()
	files[1].hunks[1].status = "accepted"
	files[1].hunks[2].status = "rejected"
	files[2].hunks[1].status = "accepted"
	return files
end

return {
	{
		id = "diff-review",
		component = "HzDiffReview",
		w = 640,
		h = 556,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column { p = "$horizon.space.16", HzDiffReview { files = first() } }
		end,
	},
	{
		id = "diff-review-split",
		component = "HzDiffReview",
		w = 860,
		h = 540,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column { p = "$horizon.space.16", HzDiffReview { files = first(), default_view = "split" } }
		end,
	},
	{
		id = "diff-review-statuses",
		component = "HzDiffReview",
		w = 560,
		h = 268,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.column { p = "$horizon.space.16", HzDiffReview { files = decided() } }
		end,
	},
}
