-- hzDepth in a box that holds controls: a tray holding a keycap, inset by
-- the one padding on every side (control.contain). What
-- tests/materials.test.luau measures.

local horizon = require("@horizon")
horizon.HzTheme.setup()
local hzDepth = horizon.hzDepth

return ui.column {
	p = "$horizon.space.20",
	items = "start",
	ui.row(horizon.control.contain(
		hzDepth("tray", {
			id = "tray",
			gap = "$horizon.space.8",
			ui.div(hzDepth("key", { id = "key", w = "$horizon.size.key", h = "$horizon.size.key" })),
			ui.div(hzDepth("key_down", { id = "key-down", w = "$horizon.size.key", h = "$horizon.size.key" })),
		}),
		{ radius = "$horizon.radius.tray", inset = "$horizon.space.8" }
	)),
}
