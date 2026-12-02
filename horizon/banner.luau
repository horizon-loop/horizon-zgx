-- HzBanner: a full-width status strip, a message about the whole surface
-- (an outage, a required update) (web: horizon-ui `Banner`,
-- components/feedback/Banner.tsx; A2UI `Banner`).
--
--   HzBanner { tone = "warning", title = "Sync paused", text = "Updating project dependencies." }
--   HzBanner { tone = "danger", text = "Deploy failed", action = HzButton { … }, open = shown, on_dismiss = … }
--
-- The tone's soft fill and text, 16 × 8 padding, gap 12: the tone's glyph,
-- the title (semibold) and the text run together on one paragraph, the
-- `action` slot, and a ghost dismiss button in the banner's own colour.
-- `open` (a state, or a value: the banner keeps its own) says whether it
-- shows; dismissing calls `on_dismiss`, then closes it: the strip collapses
-- to nothing over `horizon.duration.2` and is gone (at once under reduced
-- motion). Nothing animates as it mounts, open or closed. `danger` is
-- announced as an alert, the other tones as a status.

local callout = require("@self/callout")
local control = require("@self/control")
local icons = require("@self/icons")

export type Props = {
	tone: callout.Tone?,
	title: string?,
	-- The message (web children, A2UI `text`).
	text: string?,
	-- Nodes at the end, before the dismiss button (usually an HzButton).
	action: (Node | { Node })?,
	open: any?,
	on_dismiss: (() -> ())?,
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

-- The dismiss button: the web's ghost IconButton sm with `text-current`
-- (the banner's colour, hover included), so drawn here rather than by
-- HzIconButton, whose ghost has a muted ink of its own.
local function dismiss(action: () -> ()): Node
	return ui.button {
		variant = "ghost",
		label = "Dismiss",
		w = "$horizon.size.control_sm",
		h = "$horizon.size.control_sm",
		shrink = 0,
		px = "$horizon.space.0",
		py = "$horizon.space.0",
		items = "center",
		justify = "center",
		rounded = "$horizon.radius.control",
		bg = "transparent",
		color = "currentColor",
		hover = { bg = "$horizon.color.hover" },
		active = { bg = "$horizon.color.pressed" },
		focus = control.ring,
		on_click = action,
		-- hz-literal: the sm icon button's glyph box (web `[&_svg]:size-3.5`).
		icons.svg("close", { size = 14 }),
	}
end

return ui.component(function(props: Props): Node
	local tone: callout.Tone = props.tone or "info"
	local look = callout.of(tone)
	local open = control.binding(props.open, true)
	-- Gone: closed and collapsed (closed from the start, gone at once).
	local gone = ui.use_state(not open:peek())
	local strip = ui.ref()
	ui.effect(function()
		if open:get() then
			gone:set(false)
			return
		end
		if gone:peek() then
			return
		end
		local motion = control.motion("horizon.duration.2", "horizon.ease.out")
		-- (Read as it is: an effect following the strip's height would start
		-- again as the collapse shrinks it.)
		local el = strip:peek()
		local height = if el then el.height else nil
		if not motion or not height then
			gone:set(true)
			return
		end
		local collapse = anime.animate(strip, {
			h = { height, 0 },
			duration = motion.duration,
			ease = motion.ease,
			onComplete = function()
				gone:set(true)
			end,
		})
		ui.on_cleanup(function()
			collapse:revert()
		end)
	end)

	local message: { [any]: any } = {
		wrap = true,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.base.size",
		line_height = "$horizon.text.base.line",
	}
	if props.title then
		table.insert(message, ui.span { props.title, weight = "$horizon.weight.semibold" })
	end
	if props.title and props.text then
		table.insert(message, " ")
	end
	if props.text then
		table.insert(message, props.text)
	end
	local row: { [any]: any } = {
		w_full = true,
		items = "center",
		gap = "$horizon.space.12",
		px = "$horizon.space.16",
		py = "$horizon.space.8",
		bg = look.bg,
		color = look.fg,
		ui.row { shrink = 0, aria_hidden = true, icons.svg(look.glyph :: any, { tint = look.icon }) },
		ui.row { grow = 1, min_w = 0, control.rich(message) },
	}
	local actions = list(props.action)
	if #actions > 0 then
		table.insert(row, ui.row { shrink = 0, items = "center", gap = "$horizon.space.8", table.unpack(actions) })
	end
	table.insert(
		row,
		dismiss(function()
			if props.on_dismiss then
				props.on_dismiss()
			end
			open:set(false)
		end)
	)
	return ui.show(
		function()
			return not gone:get()
		end,
		ui.column {
			ref = strip,
			w_full = true,
			-- (Its clip would let a crowded column squeeze it: it keeps its height.)
			shrink = 0,
			overflow = "hidden",
			role = callout.role(tone),
			class = "hz-banner",
			ui.row(row),
		}
	)
end)
