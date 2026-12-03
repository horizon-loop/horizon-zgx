-- HzChangeTable: horizon-ui's design previews (ChangeTable.tsx: a config
-- diff, with and without its unchanged row). Web references:
-- tools/references/web_data.tsx.

local horizon = require("@horizon")

local CONFIG = {
	{ id = "1", field = "replicas", before = "2", after = "4", change = "modified" },
	{ id = "2", field = "timeout", before = "30s", after = "45s", change = "modified" },
	{ id = "3", field = "retry.backoff", before = "-", after = "exponential", change = "added" },
	{ id = "4", field = "feature.legacyAuth", before = "true", after = "-", change = "removed" },
	{ id = "5", field = "region", before = "eu-west", after = "eu-west", change = "unchanged" },
	{ id = "6", field = "log.level", before = "info", after = "debug", change = "modified" },
}

local function pad(child: Node): Node
	return ui.column { w_full = true, p = "$horizon.space.16", child }
end

return {
	{
		id = "change-table",
		component = "HzChangeTable",
		w = 640,
		h = 222,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return pad(horizon.HzChangeTable { rows = CONFIG })
		end,
	},
	{
		id = "change-table-changes",
		component = "HzChangeTable",
		w = 640,
		h = 196,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return pad(horizon.HzChangeTable { rows = CONFIG, show_unchanged = false })
		end,
	},
}
