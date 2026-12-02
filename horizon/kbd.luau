-- HzKbd: a keyboard shortcut drawn as keycaps (web: horizon-ui `Kbd`,
-- components/foundations/Kbd.tsx; desktop HzKbd, Foundation/HzSurfaces.swift).
--
--   HzKbd { keys = { "⌘", "K" } }              -- sm: 18 tall
--   HzKbd { keys = { "↵" }, size = "md" }      -- md: 26 tall
--
-- Each key: mono xs in fg_muted on the keycap recipe with the chip radius,
-- at least as wide as it is tall, 4 (sm) or 6 (md) in at the sides; keys 2
-- apart. Read as one name (the keys joined by spaces); not interactive.

local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Size = "sm" | "md"
export type Props = { keys: { string }, size: Size? }

local PX = { sm = "$horizon.space.4", md = "$horizon.space.6" }

return ui.component(function(props: Props): Node
	local size: Size = props.size or "sm"
	assert(PX[size], `HzKbd: size is "sm" or "md", not "{size}"`)
	local row: { [any]: any } = {
		label = table.concat(props.keys, " "),
		gap = "$horizon.space.2",
		items = "center",
		shrink = 0,
	}
	for _, key in props.keys do
		table.insert(
			row,
			ui.row(hzDepth("key", {
				aria_hidden = true,
				h = `$horizon.kbd.{size}`,
				min_w = `$horizon.kbd.{size}`,
				px = PX[size],
				rounded = "$horizon.radius.chip",
				items = "center",
				justify = "center",
				control.text {
					key,
					literal = true,
					font = "$horizon.font.mono",
					text_size = "$horizon.text.xs.size",
					line_height = "$horizon.text.xs.line",
					color = "$horizon.color.fg_muted",
				},
			}))
		)
	end
	return ui.row(row)
end)
