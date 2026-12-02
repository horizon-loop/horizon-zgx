-- HzResourceChip: a reference to a project, repo or service: a coloured
-- monogram and its name on a 24 tall keycap pill (web: horizon-ui
-- `ResourceChip`, components/data/ResourceChip.tsx, and its A2UI catalog
-- entry; HorizonDesktop has none). With `action` it is a button: the
-- keycap's hover tint and press, the focus ring, `disabled`.
--
--   HzResourceChip { name = "payments-service" }
--   HzResourceChip { name = "horizon-ui", monogram = "HU", color = "cat-5", action = open }
--
-- `color` is a categorical colour, `cat-1` to `cat-8` (default `cat-2`);
-- `monogram` defaults to the name's initials. Remote avatars (`avatarUrl`)
-- are not drawn: no network.

local avatar = require("@self/avatar")
local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Color = "cat-1" | "cat-2" | "cat-3" | "cat-4" | "cat-5" | "cat-6" | "cat-7" | "cat-8"

export type Props = {
	name: string,
	monogram: string?,
	color: Color?,
	action: (() -> ())?,
	disabled: any?,
}

return ui.component(function(props: Props): Node
	local color = props.color or "cat-2"
	assert(string.match(color, "^cat%-[1-8]$"), `HzResourceChip: color is cat-1 to cat-8, not "{color}"`)
	local mark = ui.div {
		w = "$horizon.resource_chip.mark",
		h = "$horizon.resource_chip.mark",
		shrink = 0,
		items = "center",
		justify = "center",
		rounded = "$horizon.radius.chip",
		bg = `$horizon.color.{(string.gsub(color, "-", "_"))}`,
		aria_hidden = true,
		control.text {
			props.monogram or avatar.initials(props.name),
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.resource_chip.mark_text",
			line_height = "$horizon.resource_chip.mark_text",
			weight = "$horizon.weight.semibold",
			color = "$horizon.color.on_fill",
		},
	}
	local p: { [any]: any } = {
		shrink = 0,
		h = "$horizon.resource_chip.h",
		pl = "$horizon.space.2",
		pr = "$horizon.space.8",
		gap = "$horizon.space.6",
		items = "center",
		rounded = "$radius.full",
		color = "$horizon.color.fg",
		mark,
		control.text {
			props.name,
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
		},
	}
	if not props.action then
		return ui.row(hzDepth("key", p))
	end
	local function is_disabled(): boolean
		return control.value(props.disabled) == true
	end
	p.role = "button"
	p.label = props.name
	p.focusable = function(): boolean
		return not is_disabled()
	end
	p.focus = control.ring
	p.disabled = is_disabled
	p.opacity = function(): number
		return if is_disabled() then control.DISABLED_OPACITY else 1
	end
	p.on_click = function()
		if not is_disabled() and props.action then
			props.action()
		end
	end
	hzDepth.live_key(p, { disabled = is_disabled })
	-- (A fill shader ignores `opacity`: one layer, which the dimming fades.)
	if props.disabled ~= nil and props.disabled ~= false then
		p.layer = true
	end
	return ui.row(p)
end)
