-- HzCollapsible: one disclosure, a header button over content it shows and
-- hides (web: horizon-ui `Collapsible`, components/overlays/Collapsible.tsx;
-- desktop HzCollapsible; Radix Collapsible).
--
--   HzCollapsible { title = "Advanced options", is_open = open, meta = "3", content… }
--   HzCollapsible { title = "Details", variant = "link", ui.text { … } }
--
-- `is_open` is a boolean state it reads and writes, or a plain boolean (open
-- at first; default closed). `variant`: `default`, a settings row
-- (`size.control_lg`, radius control, text.base medium, hover `hover_2`, a
-- 16 chevron in fg_subtle); `caps`, a mono caps group header with a hairline
-- (as HzPropertyGrid's); `link`, a small muted inline toggle (as
-- HzErrorCard's). `meta` is muted text at the header's end. The chevron
-- points right closed and turns down open; Return or Space on the focused
-- header toggles it (a button, `expanded` said). The content's space eases
-- open and shut (`horizon.duration.3`) on a change only: nothing moves as it
-- mounts or reloads, and under reduced motion it opens at once.

local control = require("@self/control")
local disclosure = require("@self/disclosure")

export type Props = {
	title: string,
	is_open: any?,
	meta: string?,
	variant: disclosure.Variant?,
	role: string?,
	[number]: Node,
}

return ui.component(function(props: Props): Node
	local variant: disclosure.Variant = props.variant or "default"
	assert(
		variant == "default" or variant == "caps" or variant == "link",
		`HzCollapsible: variant is "default", "caps" or "link", not "{variant}"`
	)
	local open = control.binding(props.is_open, false)
	local content: { Node } = {}
	for _, child in ipairs(props) do
		table.insert(content, child)
	end
	return ui.column {
		role = props.role,
		w_full = true,
		disclosure.header { title = props.title, open = open, variant = variant, meta = props.meta },
		disclosure.region(open, function(): Node
			local body: { [any]: any } = { w_full = true }
			for _, child in content do
				table.insert(body, child)
			end
			return ui.column(body)
		end),
	}
end)
