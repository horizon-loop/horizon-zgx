-- HzCombobox: closed with its placeholder and with a value, and the tray
-- open under a combobox (the chosen branch checked). Web reference:
-- tools/references/web_inputs.tsx `combobox`, `combobox-open`.

local horizon = require("@horizon")
local HzCombobox = horizon.HzCombobox

-- The web Combobox's DEFAULT_OPTIONS: branches with the branch icon.
local function branches(names: { string }): { any }
	local out = {}
	for _, name in names do
		table.insert(out, { value = name, label = name, icon = "gitBranch" })
	end
	return out
end

local BRANCHES = branches({
	"main",
	"develop",
	"feature/rate-table",
	"feature/apollo-panel",
	"fix/null-checkout",
	"release/2.4",
	"hotfix/login-timeout",
	"chore/bump-deps",
})
local FEW = branches({ "main", "develop", "feature/rate-table", "feature/apollo-panel", "release/2.4" })

return {
	{
		id = "combobox",
		component = "HzCombobox",
		w = 520,
		h = 74,
		bg = "$horizon.color.surface",
		build = function(): Node
			return ui.row {
				p = "$horizon.space.20",
				gap = "$horizon.space.12",
				ui.column { w = 220, HzCombobox { options = BRANCHES, selection = "", placeholder = "Checkout branch…" } },
				ui.column {
					w = 220,
					HzCombobox { options = BRANCHES, selection = "develop", placeholder = "Checkout branch…" },
				},
			}
		end,
	},
	{
		id = "combobox-open",
		component = "HzCombobox",
		w = 300,
		h = 276,
		bg = "$horizon.color.surface",
		build = function(): Node
			-- (The tray alone reads states; shared by both themes' boxes.)
			local selection = ui.state("story.combobox_open.selection", "feature/rate-table")
			return ui.column {
				p = "$horizon.space.20",
				gap = "$horizon.space.6",
				w = 300,
				ui.column { w = 260, HzCombobox { options = FEW, selection = selection } },
				ui.column {
					items = "start",
					HzCombobox.List {
						options = FEW,
						selection = selection,
						active = ui.state("story.combobox_open.active", 0),
						min_w = 260,
					},
				},
			}
		end,
	},
}
