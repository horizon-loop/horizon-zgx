-- HzCard: a surface grouping related content: an optional title row (title,
-- description, actions), the body, an optional footer under a hairline
-- (web: horizon-ui `Card`, components/data/Card.tsx; desktop `HzCard`,
-- Components/Data/HzCard.swift; native `HzCard`, Components/HzList.swift).

local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Padding = "none" | "sm" | "md" | "lg"
export type Elevation = "flat" | "card" | "raised" | "popover" | "dialog"

export type Props = {
	padding: Padding?,
	title: string?,
	description: string?,
	elevation: Elevation?,
	-- Hover lifts it one level and a point; it becomes a focusable button.
	interactive: boolean?,
	disabled: boolean?,
	action: (() -> ())?,
	actions: (Node | { Node })?,
	footer: (string | Node)?,
	[number]: Node,
	children: { Node }?,
}

-- Web `PAD` (p-0/3/4/6).
local PAD: { [Padding]: string } = {
	none = "$horizon.space.0",
	sm = "$horizon.space.12",
	md = "$horizon.space.16",
	lg = "$horizon.space.24",
}

-- Web `FOOTER`: its side and bottom padding the card's (16 for none),
-- 12 above (16 for lg).
local FOOTER: { [Padding]: { x: string, top: string, bottom: string } } = {
	none = { x = "$horizon.space.16", top = "$horizon.space.12", bottom = "$horizon.space.16" },
	sm = { x = "$horizon.space.12", top = "$horizon.space.12", bottom = "$horizon.space.12" },
	md = { x = "$horizon.space.16", top = "$horizon.space.12", bottom = "$horizon.space.16" },
	lg = { x = "$horizon.space.24", top = "$horizon.space.16", bottom = "$horizon.space.24" },
}

-- Each elevation's material (web SURFACE + SHADOW: 0 a hairline ring, 1-4
-- shadow-hz-1…4) and the shadows an interactive card lifts to on hover
-- (web LIFT: one level up, the top level stays).
local KIND = { card = "card", raised = "raised", popover = "popover", dialog = "dialog" }
local LIFT: { [Elevation]: string } = {
	flat = "elevation1",
	card = "elevation2",
	raised = "elevation3",
	popover = "elevation4",
	dialog = "elevation4",
}

-- A slot as a list: a node (zgx's `Node` is userdata) or a list of them.
local function list(v: any): { Node }
	if v == nil then
		return {}
	elseif type(v) == "table" then
		return v
	end
	return { v }
end

return ui.component(function(props: Props): Node
	local padding = props.padding or "md"
	local elevation = props.elevation or "card"
	local pad = PAD[padding]
	local footer = FOOTER[padding]

	local body: { [any]: any } = {
		w_full = true,
		gap = "$horizon.space.12",
		px = pad,
		pt = pad,
		-- With a footer: the gap and its 4 of margin (web `mt-1`) above it.
		pb = if props.footer then "$horizon.space.16" else pad,
	}
	local actions = list(props.actions)
	if props.title or props.description or #actions > 0 then
		local heading: { [any]: any } = { grow = 1, min_w = 0, truncate = true }
		if props.title then
			table.insert(heading, control.text {
				props.title,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.md.size",
				line_height = "$horizon.text.md.line",
				weight = "$horizon.weight.semibold",
				color = "$horizon.color.fg",
				truncate = true,
			})
		end
		if props.description then
			table.insert(heading, control.text {
				props.description,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_muted",
				truncate = true,
			})
		end
		local top: { [any]: any } = {
			w_full = true,
			items = "start",
			justify = "between",
			gap = "$horizon.space.12",
			ui.column(heading),
		}
		if #actions > 0 then
			table.insert(top, ui.row { shrink = 0, items = "center", gap = "$horizon.space.4", table.unpack(actions) })
		end
		table.insert(body, ui.row(top))
	end
	for _, child in props.children or {} do
		table.insert(body, child)
	end

	local card: { [any]: any } = {
		w_full = true,
		color = "$horizon.color.fg",
		font = "$horizon.font.sans",
		ui.column(body),
	}
	if props.footer then
		local content = props.footer
		table.insert(card, ui.column {
			w_full = true,
			px = footer.x,
			pt = footer.top,
			pb = footer.bottom,
			relative = true,
			-- The web's `hz-hairline-t`: a 1-point line along its top.
			ui.div {
				absolute = true,
				top = 0,
				left = 0,
				right = 0,
				h = 1,
				bg = "$horizon.color.line",
				aria_hidden = true,
			},
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			color = "$horizon.color.fg_muted",
			if type(content) == "string"
				then control.text {
					content,
					literal = true,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.sm.size",
					line_height = "$horizon.text.sm.line",
				}
				else content,
		})
	end

	if elevation == "flat" then
		-- Web elevation 0: the surface and a 1-point ring in the line colour,
		-- outside its edge as `ring-1` (a box-shadow) is.
		card.bg = "$horizon.color.surface"
		card.rounded = "$horizon.radius.card"
		card.outline = 1
		card.outline_offset = 0
		card.outline_color = "$horizon.color.line"
	else
		hzDepth(KIND[elevation] :: any, card)
		-- Dialog's material has the tray corner; a card keeps its own.
		card.rounded = "$horizon.radius.card"
	end

	if props.interactive then
		local lift = LIFT[elevation]
		card.role = "button"
		card.focusable = not props.disabled
		card.cursor = if props.disabled then nil else "pointer"
		card.disabled = props.disabled
		card.focus = control.ring
		card.on_click = props.action
		card.on_key = function(e)
			if e.key == "Enter" or e.key == " " then
				if props.action then
					props.action()
				end
				return true
			end
			return false
		end
		if not props.disabled then
			card.hover = {
				shadow = `$horizon.shadow.{lift}`,
				inset_shadow = `$horizon.inset.{lift}`,
				-- (Web `-translate-y-px`.)
				y = -1,
			}
			card.active = { y = 0, opacity = 0.9 } -- hz-literal: web PRESSED_LOOK `opacity-90`
		end
	end
	return ui.column(card)
end)
