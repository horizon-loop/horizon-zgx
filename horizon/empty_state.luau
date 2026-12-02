-- HzEmptyState: the centred placeholder for a view with nothing to show: an
-- icon tile, a title, a line of description and the next step's actions
-- (web: horizon-ui `EmptyState`, components/feedback/EmptyState.tsx; A2UI
-- `EmptyState`; no native counterpart).
--
--   HzEmptyState { icon = "inbox", title = "No problems found",
--     description = "Run checks to analyze the project.",
--     actions = HzButton { title = "Run checks", variant = "primary" } }
--
-- The web slides it up as it mounts (`hz-animate-slide-up`); nothing here
-- moves on mount (CONTRACT.md, Rules 5).

local control = require("@self/control")
local icons = require("@self/icons")

export type Props = {
	title: string?,
	description: string?,
	-- An icon name or a node.
	icon: (icons.Name | Node)?,
	-- A node, or a list of them, in a row under the text.
	actions: any?,
	size: ("sm" | "md")?,
}

-- The web SIZE: `gap-2 px-4 py-6` (sm), `gap-3 px-6 py-12` (md).
local SIZE = {
	sm = { gap = "$horizon.space.8", px = "$horizon.space.16", py = "$horizon.space.24" },
	md = { gap = "$horizon.space.12", px = "$horizon.space.24", py = "$horizon.space.48" },
}

-- hz-literal: the icon tile and its glyph (web `size-10`, `[&_svg]:size-5`),
-- and the description's measure (web `max-w-xs`): literals there too.
local TILE = 40
local GLYPH = 20
local MEASURE = 320

return ui.component(function(props: Props): Node
	local size = props.size or "md"
	local look = SIZE[size]
	assert(look, `HzEmptyState: size is "sm" or "md", not "{size}"`)

	local box: { [any]: any } = {
		w_full = true,
		items = "center",
		gap = look.gap,
		px = look.px,
		py = look.py,
		font = "$horizon.font.sans",
	}
	if props.icon then
		table.insert(
			box,
			ui.row {
				aria_hidden = true,
				w = TILE,
				h = TILE,
				shrink = 0,
				items = "center",
				justify = "center",
				rounded = "$horizon.radius.card",
				bg = "$horizon.color.hover_2",
				color = "$horizon.color.fg_muted",
				if type(props.icon) == "string" then icons.svg(props.icon :: icons.Name, { size = GLYPH }) else props.icon,
			}
		)
	end
	if props.title then
		table.insert(
			box,
			control.text {
				props.title,
				literal = true,
				role = "heading",
				align = "center",
				text_size = "$horizon.text.md.size",
				line_height = "$horizon.text.md.line",
				weight = "$horizon.weight.semibold",
				color = "$horizon.color.fg",
				wrap = true,
			}
		)
	end
	if props.description then
		table.insert(
			box,
			control.text {
				props.description,
				literal = true,
				align = "center",
				max_w = MEASURE,
				text_size = "$horizon.text.base.size",
				line_height = "$horizon.text.base.line",
				color = "$horizon.color.fg_muted",
				wrap = true,
			}
		)
	end
	if props.actions then
		local row: { [any]: any } = { mt = "$horizon.space.4", gap = "$horizon.space.8", items = "center" }
		-- (A node is not a table: a table is a list of them.)
		for _, a in if type(props.actions) == "table" then props.actions else { props.actions } do
			table.insert(row, a)
		end
		table.insert(box, ui.row(row))
	end
	return ui.column(box)
end)
