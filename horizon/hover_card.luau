-- HzHoverCard: a rich preview shown while the pointer rests on its trigger
-- or keyboard focus reaches it (web: horizon-ui `HoverCard`,
-- components/overlays/HoverCard.tsx; desktop HzHoverCard; Radix HoverCard).
-- Built on HzTooltip.card, zgx's interactive tooltip.
--
--   HzHoverCard { trigger = HzResourceChip { name = "payments-service", action = open }, content… }
--   HzHoverCard.Panel { content… }   -- the card alone (mocks, stories)
--
-- The card: the overlay surface of HzPopover (radius card, elevation 3),
-- `horizon.hover_card.width` (300) wide, 16 in, text.md fg; `side` of the
-- trigger (default below), lined up with its start, 8 off, flipping and
-- staying in the window. It opens once the pointer has rested
-- `open_delay` ms (default `horizon.hover_card.delay`, 400) or as focus
-- arrives, and the pointer can move into it and use what it holds; it goes
-- as the pointer leaves both (after zgx's grace, not the web's 150 ms:
-- docs/Gaps.md) or on Escape.

local HzPopover = require("@self/popover")
local HzTooltip = require("@self/tooltip")
local control = require("@self/control")

export type Side = "top" | "bottom" | "left" | "right"
export type Props = {
	trigger: Node,
	side: Side?,
	open_delay: number?,
	[number]: Node,
}

local function card(children: { [any]: any }): Node
	local out: { [any]: any } = {}
	for _, child in ipairs(children) do
		table.insert(out, child)
	end
	return ui.column(HzPopover.look({
		width = "$horizon.hover_card.width",
		padding = "$horizon.space.16",
	}, out))
end

-- The card alone, laid out where it is put.
local Panel = ui.component(function(props: { [number]: Node }): Node
	return card(props)
end)

local HzHoverCard = ui.component(function(props: Props): Node
	assert(props.trigger ~= nil, "HzHoverCard: trigger is required")
	local out: { [any]: any } = HzTooltip.card(card(props), {
		side = props.side or "bottom",
		align = "start",
		offset = control.points("$horizon.space.8"),
		delay = props.open_delay or (ui.theme.get("horizon.hover_card.delay") :: number),
	})
	out.shrink = 0
	table.insert(out, props.trigger)
	return ui.div(out)
end)

return setmetatable({ Panel = Panel }, {
	__call = function(_, props: Props): Node
		return HzHoverCard(props)
	end,
})
