-- HzActionBar: the bottom bar of a pushed screen (native `HzActionBar`,
-- HorizonMobile Components/HzBars.swift; web: built from `hz-tray` and
-- `Button`, as the web `ActionBar` is a tray of keys). A pill tray, 8 in and
-- 8 between: two equal-width buttons, secondary then primary, at the
-- desktop's large size.
--
--   HzActionBar {
--       secondary = { title = "Cancel", action = cancel },
--       primary = { title = "Save", variant = "primary", action = save },
--   }
--
-- Children instead make a free row in the same tray.

local HzButton = require("@self/button")
local hzDepth = require("@self/depth")

export type Props = {
	secondary: { [string]: any }?,
	primary: { [string]: any }?,
	[number]: Node,
}

-- A button's props made full width at the large size; secondary unless it
-- says otherwise (as the native's `HzButton` default).
local function full(props: { [string]: any }): Node
	local out = table.clone(props)
	out.full_width = true
	out.size = out.size or "lg"
	return HzButton(out)
end

return ui.component(function(props: Props): Node
	local bar = hzDepth("tray", {
		role = "group",
		rounded = "$radius.full",
		p = "$horizon.tray_pad",
		gap = "$horizon.space.8",
		items = "center",
	})
	if props.secondary then
		table.insert(bar, ui.row { grow = 1, basis = 0, full(props.secondary) })
	end
	if props.primary then
		table.insert(bar, ui.row { grow = 1, basis = 0, full(props.primary) })
	end
	for _, child in ipairs(props) do
		table.insert(bar, child)
	end
	return ui.row(bar)
end)
