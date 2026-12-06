-- HzTray: the raised tactile container toolbars, action bars and palettes sit
-- in (desktop `HzTray`, Foundation/HzSurfaces.swift; web: horizon-ui `Tray`,
-- components/foundations/Tray.tsx): items in a row, `padding` sm 6 / md the tray
-- padding (`tray_pad`, 8; 4 at the small scale) on every side, `spacing` between them (default `space.8`), corners `key` (the
-- card radius 12), `tray` (16) or `full` (a pill). The controls inside take
-- the nested corner (control.contain).
--
--   HzTray { padding = "sm", radius = "full", key_a, key_b }

local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Padding = "sm" | "md"
export type Radius = "key" | "tray" | "full"

export type Props = {
	padding: Padding?,
	radius: Radius?,
	-- The gap between items: a `$horizon.space.*` token.
	spacing: string?,
	-- Children, and any row prop (id, role, label, provide, …).
	[any]: any,
}

local INSET: { [Padding]: string } = { sm = "$horizon.space.6", md = "$horizon.tray_pad" }
local RADIUS: { [Radius]: string } = {
	key = "$horizon.radius.card",
	tray = "$horizon.radius.tray",
	full = "$radius.full",
}

-- Tray's own props; everything else (id, role, label, provide, focus_group,
-- w_full, …) passes through to the row.
local OWN = { padding = true, radius = true, spacing = true, children = true }

return ui.component(function(props: Props): Node
	local row: { [any]: any } = {
		gap = props.spacing or "$horizon.space.8",
		items = "center",
	}
	for k, v in props do
		if type(k) ~= "string" or not OWN[k] then
			row[k] = v
		end
	end
	return ui.row(control.contain(hzDepth("tray", row), {
		radius = RADIUS[props.radius or "tray"],
		inset = INSET[props.padding or "md"],
	}))
end)
