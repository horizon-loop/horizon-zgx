-- HzTooltip: the hover and focus label (web: horizon-ui `Tooltip`,
-- components/overlays/Tooltip.tsx; desktop `hzTooltip` / HzTooltipBubble,
-- Overlays/HzTooltip.swift).
--
--   HzTooltip { text = "Run tests", shortcut = { "⌘", "R" }, side = "bottom", HzKey { … } }
--   ui.row(merge(HzTooltip.props("Run tests", { side = "bottom" }), { … }))  -- no wrapper
--   HzTooltip.Bubble { text = "Run tests", shortcut = { "⌘", "R" } }          -- the bubble alone (mocks)
--
-- The bubble: the tooltip fill, control radius, 10 × 6 in, text sm in the
-- tooltip ink, elevation 3; shortcut keys follow 8 after, mono, 2 apart,
-- at 60%. Drawn by zgx's tooltip: it opens once the pointer rests on its
-- trigger for `horizon.tooltip.delay` (the web provider's 400 ms) or as
-- keyboard focus reaches it, `side` of it (default above), 6 off, centred;
-- it goes as the pointer leaves or presses, or a key is pressed. It takes
-- no focus and lets the pointer through. `is_enabled = false` leaves it out
-- (a trigger whose menu is open).
--
-- `HzTooltip.card(node, { side?, align?, offset?, delay? })`: the props of a
-- hover card (an interactive tooltip the pointer can move into: the web's
-- HoverCard behaviour), `node` its content, painted by the caller (HzHoverCard
-- is the finished one).

local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Side = "top" | "bottom" | "left" | "right"
export type Options = { shortcut: { string }?, side: Side?, is_enabled: boolean? }
export type Props = {
	text: string,
	shortcut: { string }?,
	side: Side?,
	is_enabled: boolean?,
	[number]: Node,
}

local function bubble(text: string, shortcut: { string }?): Node
	local row: { [any]: any } = {
		gap = "$horizon.space.8",
		px = "$horizon.space.10",
		py = "$horizon.space.6",
		items = "center",
		color = "$horizon.color.tooltip_fg",
		rounded = "$horizon.radius.control",
		shadow = "$horizon.shadow.elevation3",
		inset_shadow = "$horizon.inset.elevation3",
		font = "$horizon.font.sans",
		text_size = "$horizon.text.sm.size",
		line_height = "$horizon.text.sm.line",
		control.text {
			text,
			literal = true,
			wrap = false,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
		},
	}
	if shortcut and #shortcut > 0 then
		local keys: { [any]: any } = {
			gap = "$horizon.space.2",
			font = "$horizon.font.mono",
			-- hz-literal: the keys at the web's `opacity-60`, a literal there too.
			opacity = 0.6,
			aria_hidden = true,
		}
		for _, key in shortcut do
			table.insert(keys, control.text {
				key,
				literal = true,
				font = "$horizon.font.mono",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
			})
		end
		table.insert(row, ui.row(keys))
	end
	-- The tooltip fill, glass while it is on (`hzDepth.glass`).
	return ui.row(hzDepth.glass(row, "$horizon.color.tooltip", "$horizon.glass.tooltip"))
end

local function placement(side: Side?): { [string]: any }
	return { side = side or "top", align = "center", offset = control.points("$horizon.space.6") }
end

local M = {}

-- The bubble alone, laid out where it is put (native HzTooltipBubble).
M.Bubble = ui.component(function(props: { text: string, shortcut: { string }? }): Node
	return bubble(props.text, props.shortcut)
end)

-- The tooltip props for a node of the caller's own (native `.hzTooltip`).
function M.props(text: string, options: Options?): { [string]: any }
	local opts: Options = options or {}
	if opts.is_enabled == false then
		return {}
	end
	return {
		tooltip = bubble(text, opts.shortcut),
		tooltip_placement = placement(opts.side),
		tooltip_delay = ui.theme.get("horizon.tooltip.delay") :: number,
	}
end

-- A hover card's props: `node` shown `side` of the trigger (default top),
-- lined up by `align` (default centred), `offset` points off (default 6),
-- once the pointer rests `delay` ms (default the tooltip's) or focus
-- arrives; the pointer can move into it.
function M.card(
	node: Node,
	options: { side: Side?, align: ("start" | "center" | "end")?, offset: number?, delay: number? }?
): { [string]: any }
	local opts = options or {}
	local at = placement(opts.side)
	at.align = opts.align or at.align
	at.offset = opts.offset or at.offset
	return {
		tooltip = node,
		tooltip_interactive = true,
		tooltip_placement = at,
		tooltip_delay = opts.delay or (ui.theme.get("horizon.tooltip.delay") :: number),
	}
end

local HzTooltip = ui.component(function(props: Props): Node
	local out: { [any]: any } = M.props(props.text, {
		shortcut = props.shortcut,
		side = props.side,
		is_enabled = props.is_enabled,
	})
	out.shrink = 0
	for _, child in ipairs(props) do
		table.insert(out, child)
	end
	return ui.div(out)
end)

return setmetatable(M, {
	__call = function(_, props: Props): Node
		return HzTooltip(props)
	end,
})
