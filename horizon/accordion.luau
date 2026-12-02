-- HzAccordion: stacked disclosures. Each item is a header (optional icon,
-- title, muted meta, a chevron that turns 180 degrees open) over content that
-- slides open and shut (web: horizon-ui `Accordion`,
-- components/overlays/Accordion.tsx with `disclosure.ts`; A2UI `Accordion`;
-- no native counterpart).
--
--   HzAccordion { items = { { value = "a", title = "Workspace", content = "…" } }, value = open }
--
-- `value` is the open items' values: a state the accordion reads and writes,
-- or a plain list (the items open at first). `type = "single"` keeps at most
-- one open (opening one shuts the other; the open one shuts again), the
-- default `"multiple"` lets each go its own way. Enter and Space toggle the
-- focused header; ArrowDown and ArrowUp move between headers (round the
-- ends), Home and End to the first and last (Radix's Accordion, which the web
-- is built on). Opening eases the space the content takes from nothing and
-- shutting back to it (`horizon.duration.3`, the web's opening time), the
-- content cut to it as it goes; only a change does: nothing moves as it
-- mounts or reloads, and under reduced motion it opens and shuts at once.

local control = require("@self/control")
local hzDepth = require("@self/depth")
local icons = require("@self/icons")

export type Item = {
	value: string,
	title: string,
	-- Text, or a node.
	content: any,
	-- An icon name or a node.
	icon: (icons.Name | Node)?,
	meta: string?,
}

export type Props = {
	items: { Item },
	type: ("single" | "multiple")?,
	value: any?,
	variant: ("plain" | "card")?,
}

-- hz-literal: the header's least height (web `min-h-10`) and the icons' box
-- (web `[&_svg]:size-4`, `size-4`): literals there too.
local HEADER = 40
local GLYPH = 16
-- hz-literal: the chevron's turn when open (web `rotate-180`) and the
-- plain item's hairline (web `hz-hairline-b`, a 1px inset shadow).
local TURN = 180
local HAIRLINE = 1

local function has(list: { string }, v: string): boolean
	return table.find(list, v) ~= nil
end

return ui.component(function(props: Props): Node
	local single = props.type == "single"
	assert(
		props.type == nil or single or props.type == "multiple",
		`HzAccordion: type is "single" or "multiple", not "{props.type}"`
	)
	local variant = props.variant or "plain"
	assert(variant == "plain" or variant == "card", `HzAccordion: variant is "plain" or "card", not "{variant}"`)
	local open = control.binding(props.value, {})
	local items = props.items
	local headers: { any } = {}
	for i in items do
		headers[i] = ui.ref()
	end

	local function toggle(v: string)
		local now = open:peek() :: { string }
		if has(now, v) then
			local rest = {}
			for _, o in now do
				if o ~= v then
					table.insert(rest, o)
				end
			end
			open:set(rest)
		elseif single then
			open:set({ v })
		else
			local more = table.clone(now)
			table.insert(more, v)
			open:set(more)
		end
	end

	local function focus(i: number)
		local el = headers[i]:peek()
		if el then
			el:focus()
		end
	end

	-- Decided as it is built, as every motion here (control.motion).
	local motion = control.motion("horizon.duration.3", "horizon.ease.out")
	local turning = control.motion("horizon.duration.1", "horizon.ease.out")

	local root: { [any]: any } = {
		w_full = true,
		gap = if variant == "card" then "$horizon.space.8" else nil,
		font = "$horizon.font.sans",
	}
	for i, item in items do
		local is_open = ui.computed(function(): boolean
			return has(open:get(), item.value)
		end)

		local header: { [any]: any } = {
			ref = headers[i],
			role = "button",
			label = item.title,
			expanded = is_open,
			focusable = true,
			cursor = "pointer",
			w_full = true,
			min_h = HEADER,
			px = "$horizon.space.12",
			py = "$horizon.space.8",
			gap = "$horizon.space.8",
			items = "center",
			text_size = "$horizon.text.base.size",
			line_height = "$horizon.text.base.line",
			weight = "$horizon.weight.medium",
			color = "$horizon.color.fg",
			hover = { bg = "$horizon.color.hover_2" },
			focus = control.ring,
			on_click = function()
				toggle(item.value)
			end,
			on_key = function(e)
				if e.key == " " or e.key == "Enter" then
					toggle(item.value)
				elseif e.key == "ArrowDown" then
					focus(i % #items + 1)
				elseif e.key == "ArrowUp" then
					focus(if i == 1 then #items else i - 1)
				elseif e.key == "Home" then
					focus(1)
				elseif e.key == "End" then
					focus(#items)
				else
					return false
				end
				return true
			end,
		}
		if item.icon then
			table.insert(
				header,
				ui.row {
					aria_hidden = true,
					shrink = 0,
					color = "$horizon.color.fg_muted",
					if type(item.icon) == "string"
						then icons.svg(item.icon :: icons.Name, { size = GLYPH })
						else item.icon,
				}
			)
		end
		table.insert(header, control.text {
			item.title,
			literal = true,
			grow = 1,
			min_w = 0,
			truncate = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.base.size",
			line_height = "$horizon.text.base.line",
		})
		if item.meta then
			table.insert(
				header,
				control.text {
					item.meta,
					literal = true,
					shrink = 0,
					text_size = "$horizon.text.sm.size",
					line_height = "$horizon.text.sm.line",
					weight = "$horizon.weight.regular",
					color = "$horizon.color.fg_subtle",
				}
			)
		end
		table.insert(
			header,
			icons.svg("chevronDown", {
				size = GLYPH,
				tint = "$horizon.color.fg_subtle",
				-- (the web's `hz-transition`; a binding starts where its state is,
				-- so an item open as it mounts shows turned, unmoved.)
				rotate = if turning
					then ui.tween(is_open, { from = 0, to = TURN, duration = turning.duration, ease = turning.ease })
					else function(): number
						return if is_open:get() then TURN else 0
					end,
			})
		)

		local function body(): Node
			local content = item.content
			return ui.column {
				role = "group",
				label = item.title,
				w_full = true,
				px = "$horizon.space.12",
				pb = "$horizon.space.12",
				text_size = "$horizon.text.md.size",
				line_height = "$horizon.text.md.line",
				color = "$horizon.color.fg_muted",
				wrap = true,
				if type(content) == "string"
					then control.text {
						content,
						literal = true,
						font = "$horizon.font.sans",
						text_size = "$horizon.text.md.size",
						line_height = "$horizon.text.md.line",
					}
					else content,
			}
		end
		-- The content's place: its space eases to the content's height as it
		-- comes and goes, the content cut to it; the content leaving stays
		-- (unchanged) while the space shuts over it. One duration both ways
		-- (zgx's `layout_duration` is a number; docs/Gaps.md, Navigation).
		local region = ui.column {
			w_full = true,
			layout = if motion then "height" else nil,
			layout_clip = if motion then true else nil,
			layout_duration = if motion then motion.duration else nil,
			layout_ease = if motion then motion.ease else nil,
			ui.presence(function(): string?
				return if is_open:get() then "open" else nil
			end, body, {
				w_full = true,
				exit = if motion then { opacity = { 1, 1 }, duration = motion.duration } else nil,
			}),
		}

		local box: { [any]: any } = {
			relative = true,
			w_full = true,
			overflow = "hidden",
			ui.row(header),
			region,
		}
		if variant == "card" then
			box = hzDepth("card", box)
		else
			-- The hairline under the item, over its last point (an inset shadow
			-- on the web, which takes no space).
			table.insert(box, ui.div {
				aria_hidden = true,
				absolute = true,
				left = 0,
				right = 0,
				bottom = 0,
				h = HAIRLINE,
				bg = "$horizon.color.line",
			})
		end
		table.insert(root, ui.column(box))
	end
	return ui.column(root)
end)
