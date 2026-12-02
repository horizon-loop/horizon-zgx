-- HzResourceTable: a compact listing of resources with a status each
-- (services, buckets, jobs) (web: horizon-ui `ResourceTable`,
-- components/data/ResourceTable.tsx; A2UI `ResourceTable`).
--
--   HzResourceTable { rows = {
--       { id = "a", name = "billing-api", type = "service", status = "ok", updated = "3 min ago", size = "212 MB" },
--   } }
--
-- An HzDataGrid, compact, labelled "Resources", with the web's columns:
-- Name (mono, sortable, at least 160), Type (110), Status (120: an
-- HzStatusDot and its label: ok Healthy, warning Degraded, error Failing,
-- syncing Syncing; sorts by the label), Updated (110), Size (90, mono,
-- right-aligned, "-" when none). `fill` stretches it to its parent's
-- height. A syncing row's one shimmer as it appears (web) is not drawn:
-- nothing animates as it mounts (docs/Gaps.md). `rows` may be a list state.

local HzDataGrid = require("@self/data_grid")
local HzStatusDot = require("@self/status_dot")

export type Status = "ok" | "warning" | "error" | "syncing"

export type Row = {
	id: string,
	name: string,
	type: string,
	status: Status,
	updated: string,
	size: string?,
}

export type Props = {
	rows: any,
	fill: boolean?,
}

local STATUS: { [Status]: { dot: HzStatusDot.Status, label: string } } = {
	ok = { dot = "success", label = "Healthy" },
	warning = { dot = "warning", label = "Degraded" },
	error = { dot = "error", label = "Failing" },
	syncing = { dot = "syncing", label = "Syncing" },
}

-- hz-literal: the web's column widths (ResourceTable.tsx COLUMNS), literals there too.
local COLUMNS: { HzDataGrid.Column } = {
	{ key = "name", header = "Name", mono = true, sortable = true, min_width = 160 },
	{ key = "type", header = "Type", width = 110 },
	{
		key = "status",
		header = "Status",
		width = 120,
		value = function(r: Row)
			return STATUS[r.status].label
		end,
		cell = function(r: Row): Node
			local s = STATUS[r.status]
			return HzStatusDot { status = s.dot, label = s.label }
		end,
	},
	{ key = "updated", header = "Updated", width = 110 },
	{
		key = "size",
		header = "Size",
		align = "right",
		mono = true,
		width = 90,
		value = function(r: Row)
			return r.size or "-"
		end,
	},
}

return ui.component(function(props: Props): Node
	return HzDataGrid {
		label = "Resources",
		columns = COLUMNS,
		rows = props.rows or {},
		density = "compact",
		fill = props.fill,
	}
end)
