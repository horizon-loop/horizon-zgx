-- The pill chip of the title bar and the run control (web: horizon-ui
-- `CHIP`, components/shell/chip.ts; desktop `HzShellChip`, internal in
-- Shell/HzTitleBar.swift): `$horizon.shell.chip.h` tall, 12 sideways, 8
-- between its parts, text base medium; the hover tint when it has no tone
-- of its own. A button: `action` on click, Return or Space.
--
--   ShellChip { label = "Branch main", color = "$horizon.color.fg_muted", action = pick, glyph, text }

local control = require("@self/control")

export type Props = {
	-- Its accessible name.
	label: string,
	-- A tone's tint, the fill at rest and on hover; nil: the hover tint.
	tint: string?,
	color: string?,
	action: (() -> ())?,
	-- Names the node (`#id`).
	id: string?,
	-- Its parts, in order.
	content: { Node },
}

-- A chip's icon edge (`[&_svg]:size-3.5`).
local ICON = "$horizon.shell.chip.icon"

local ShellChip = ui.component(function(props: Props): Node
	local p: { [any]: any } = {
		id = props.id,
		h = "$horizon.shell.chip.h",
		shrink = 0,
		px = "$horizon.space.12",
		gap = "$horizon.space.8",
		items = "center",
		rounded = "$radius.full",
		role = "button",
		label = props.label,
		focusable = true,
		focus = control.ring,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.base.size",
		line_height = "$horizon.text.base.line",
		weight = "$horizon.weight.medium",
		color = props.color or "$horizon.color.fg",
		on_click = props.action,
		on_key = function(e): boolean
			if (e.key == "Enter" or e.key == " ") and props.action then
				props.action()
				return true
			end
			return false
		end,
	}
	if props.tint then
		p.bg = props.tint
	else
		-- (Fully transparent at rest: the bar shows.)
		p.bg = "transparent"
		p.hover = { bg = "$horizon.color.hover" }
	end
	-- (`content`, not `children`: a component's `children` are its array part.)
	for _, child in props.content do
		table.insert(p, child)
	end
	return ui.row(p)
end)

return setmetatable({ ICON = ICON }, {
	__call = function(_, props: Props): Node
		return ShellChip(props)
	end,
})
