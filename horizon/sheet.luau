-- HzSheet: a panel against an edge of the window (web: horizon-ui `Sheet`,
-- components/overlays/Sheet.tsx on `DialogShell`; desktop `HzSheetPanel` /
-- `hzSheet(isPresented:)`, native `HzSheet` / `hzSheet`).
--
--   HzSheet { open = editing, title = "Settings", description = "…",
--       footer = { HzButton { title = "Cancel", variant = "ghost", … }, HzButton { … } },
--       body… }
--
-- With `open` (a state) it is presented on zgx's `ui.modal` over Horizon's
-- scrim: right and left sheets full height, `width` points wide (default
-- `horizon.sheet.width`, the web's 420);
-- bottom sheets full width and as tall as their content, at most
-- `horizon.sheet.max` of the window. Escape, a click on the scrim and the
-- close button dismiss it (`on_dismiss` is told) when `is_dismissible`;
-- focus stays in it while open and goes back as it closes. It slides in from
-- its edge over `horizon.duration.3` as `open` turns true and out over
-- `horizon.duration.2` (not under reduced motion); open already when it
-- mounts, or across a reload, it just shows.
--
-- Without `open` it is the panel alone, laid out where it is put (a gallery,
-- a mock of a window), as the native `HzSheet` view is.
--
-- The panel (web `DialogShell`): the dialog fill, elevation 4, the window
-- radius on the corners away from its edge. A header 20 in (12 below): the
-- title (text.lg semibold), the description (text.md, fg_muted) 4 under it,
-- a small ghost close button; the body 20 in at the sides and below, text.md;
-- an optional footer bar on the panel colour with a line on top, 16 in, its
-- actions at the end 8 apart.
--
-- `style`: `docked` (default) against the edge; `floating` a free card, every
-- corner rounded, 16 off the edges; `presented` no fill of its own (a host
-- that paints the sheet).

local HzIconButton = require("@self/icon_button")
local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Side = "right" | "left" | "bottom"
export type Style = "docked" | "floating" | "presented"
export type Props = {
	open: any?,
	style: Style?,
	side: Side?,
	title: string?,
	description: string?,
	is_dismissible: boolean?,
	on_dismiss: (() -> ())?,
	-- Left and right sheets' width in points (web `width`); default
	-- `horizon.sheet.width`.
	width: number?,
	footer: { Node }?,
	[number]: Node,
}

local R = "$horizon.radius.window"

-- The panel's corners: round away from its edge (docked), all (floating).
local function corners(side: Side, style: Style): { [string]: any }
	if style == "presented" then
		return {}
	elseif style == "floating" then
		return { rounded = R }
	elseif side == "right" then
		return { corners = { tl = R, tr = 0, br = 0, bl = R } }
	elseif side == "left" then
		return { corners = { tl = 0, tr = R, br = R, bl = 0 } }
	end
	return { corners = { tl = R, tr = R, br = 0, bl = 0 } }
end

-- The panel: header, body, footer.
local function panel(props: Props, close: () -> (), extra: { [string]: any }?): Node
	local side: Side = props.side or "right"
	local style: Style = props.style or "docked"
	local dismissible = props.is_dismissible ~= false
	local content: { [any]: any } = {
		px = "$horizon.space.20",
		pb = "$horizon.space.20",
		font = "$horizon.font.sans",
		text_size = "$horizon.text.md.size",
		line_height = "$horizon.text.md.line",
		color = "$horizon.color.fg",
	}
	for _, child in ipairs(props) do
		table.insert(content, child)
	end
	-- Beside an edge the body scrolls in the panel's height; at the bottom
	-- (and in HzDialog) it is as tall as what it holds (a scroll takes no
	-- height from its content, 240 by default), the panel cut at its max
	-- (docs/Gaps.md).
	local body: Node = if side == "bottom"
		then ui.column(content)
		else ui.scroll { grow = 1, ui.column(content) }
	local out: { [any]: any } = {
		role = "dialog",
		label = props.title or "Dialog",
		overflow = "hidden",
		-- The header.
		ui.row {
			px = "$horizon.space.20",
			pt = "$horizon.space.20",
			pb = "$horizon.space.12",
			gap = "$horizon.space.12",
			items = "start",
			shrink = 0,
			ui.column {
				grow = 1,
				min_w = 0,
				gap = "$horizon.space.4",
				if props.title
					then control.text {
						props.title,
						literal = true,
						wrap = true,
						role = "heading",
						font = "$horizon.font.sans",
						text_size = "$horizon.text.lg.size",
						line_height = "$horizon.text.lg.line",
						weight = "$horizon.weight.semibold",
						color = "$horizon.color.fg",
					}
					else nil,
				if props.description
					then control.text {
						props.description,
						literal = true,
						wrap = true,
						font = "$horizon.font.sans",
						text_size = "$horizon.text.md.size",
						line_height = "$horizon.text.md.line",
						color = "$horizon.color.fg_muted",
					}
					else nil,
			},
			if dismissible
				then HzIconButton { icon = "x", label = "Close", size = "sm", tooltip = false, action = close }
				else nil,
		},
		body,
		if props.footer
			then ui.row {
				shrink = 0,
				p = "$horizon.space.16",
				gap = "$horizon.space.8",
				justify = "end",
				items = "center",
				bg = hzDepth.glass_fill("$horizon.color.panel", "$horizon.glass.panel"),
				border_sides = { 1, 0, 0, 0 },
				border_color = "$horizon.color.line",
				table.unpack(props.footer),
			}
			else nil,
	}
	if style ~= "presented" then
		-- The dialog fill, glass while it is on (`hzDepth.glass`): the panel
		-- blurs the scrimmed window under it (the scrim itself can't blur).
		hzDepth.glass(out, "$horizon.color.dialog", "$horizon.glass.dialog")
		hzDepth("dialog", out)
	end
	for k, v in corners(side, style) do
		out[k] = v
	end
	if style ~= "presented" then
		out.rounded = out.rounded or 0
	end
	for k, v in extra or {} do
		out[k] = v
	end
	return ui.column(out)
end

-- Presented on a modal, sliding from its edge.
local Presented = ui.component(function(props: Props): Node
	local open = props.open
	local side: Side = props.side or "right"
	local style: Style = props.style or "docked"
	-- 1 in place, 0 out past the edge. Open as it mounts (or across a
	-- reload), it is in place at once.
	local phase = ui.use_state(if open:peek() then 1 else 0)
	local shown = ui.use_state(open:peek())
	ui.effect(function()
		local want = open:get()
		local reduced = (ui.prefers :: any).reduced_motion:peek()
		if want then
			shown:set(true)
		end
		if not want and not shown:peek() then
			return
		end
		local target = if want then 1 else 0
		if reduced then
			phase:set(target)
			if not want then
				shown:set(false)
			end
			return
		end
		local moving = anime.animate(phase, {
			value = target,
			duration = ui.theme.get(if want then "horizon.duration.3" else "horizon.duration.2"),
			ease = ui.theme.get("horizon.ease.out"),
			onComplete = function()
				if not want then
					shown:set(false)
				end
			end,
		})
		ui.on_cleanup(function()
			moving:cancel()
		end)
	end)
	local function close()
		open:set(false)
		if props.on_dismiss then
			props.on_dismiss()
		end
	end
	local dismissible = props.is_dismissible ~= false
	local bottom = side == "bottom"
	local inset = if style == "floating" then control.points("$horizon.space.16") else 0
	local width = props.width or control.points("$horizon.sheet.width")
	local max = ui.theme.get("horizon.sheet.max") :: number
	-- How far it travels: its own size and the inset past the edge.
	local function travel(el: any): number
		return (if el then (if bottom then el.height else el.width) else width) + inset
	end
	local box = ui.ref()
	-- The window's size: a modal's panel takes no percentage of it, and is
	-- held inside it unless told its height outright.
	local function window(): { width: number, height: number }
		return (ui.window :: any).size:get()
	end
	return ui.div {
		-- (zgx's modal dims with the `backdrop` token: Horizon's scrim here.)
		theme = { backdrop = "{horizon.color.scrim}" },
		ui.modal {
			open = function(): boolean
				return shown:get()
			end,
			on_close = function()
				if dismissible then
					close()
				end
			end,
			dismiss_on_backdrop = dismissible,
			label = props.title or "Dialog",
			placement = {
				x = if side == "left" then "start" elseif bottom then "center" else "end",
				y = if bottom then "end" else "start",
				inset = inset,
			},
			-- zgx-lint: allow(window-size-layout)
			w = if bottom then function()
					return window().width - inset - inset
				end else width,
			-- zgx-lint: allow(window-size-layout)
			h = if bottom then nil else function()
				return window().height - inset - inset
			end,
			-- zgx-lint: allow(window-size-layout)
			max_h = function()
				return (window().height - inset - inset) * (if bottom then max else 1)
			end,
			p = 0,
			gap = 0,
			bg = "$horizon.depth.clear",
			border = 0,
			rounded = 0,
			-- (Its content built once, with the sheet: the caller's children
			-- are nodes, each used once. A closed modal keeps it.)
			panel(props, close, {
				ref = box,
				w_full = true,
				h_full = not bottom,
				x = function()
					local sign = if side == "left" then -1 else 1
					return if bottom then 0 else sign * travel(box:get()) * (1 - phase:get())
				end,
				y = function()
					return if bottom then travel(box:get()) * (1 - phase:get()) else 0
				end,
			}),
		},
	}
end)

local HzSheet = ui.component(function(props: Props): Node
	if props.open then
		return Presented(props)
	end
	-- The panel alone fills what holds it (full height unless at the bottom).
	return panel(props, function()
		if props.on_dismiss then
			props.on_dismiss()
		end
	end, { w_full = true, h_full = props.side ~= "bottom" })
end)

-- `panel(props, close, extra)`: the web's DialogShell panel (header, body,
-- footer) that HzDialog shares; `extra` props win.
return setmetatable({ panel = panel }, {
	__call = function(_, props: Props): Node
		return HzSheet(props)
	end,
})
