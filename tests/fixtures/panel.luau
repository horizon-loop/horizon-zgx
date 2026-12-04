-- hzDepth.panel: the tray's material for a panel zgx anchors (its own
-- window), what tests/materials.test.luau reads.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local panel = horizon.hzDepth.panel("tray", { p = 0 })
ui.state("bg", panel.bg)
ui.state("shader", panel.bg_shader ~= nil or panel.shader_params ~= nil)
ui.state("shadow", panel.shadow)
ui.state("inset", panel.inset_shadow)
ui.state("rounded", panel.rounded)
ui.state("border", panel.border)
ui.state("p", panel.p)

return ui.column {}
