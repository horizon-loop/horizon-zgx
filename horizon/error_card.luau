-- HzErrorCard: a failure summary with an expandable stack trace, Retry and
-- Copy (web: horizon-ui `ErrorCard`, components/feedback/ErrorCard.tsx;
-- A2UI `ErrorCard`).
--
--   HzErrorCard { title = "Build failed", message = "Cannot find RateTable", stack = trace, on_retry = rebuild }
--
-- An HzCard (elevation card, padding md): the error glyph and the title in
-- the danger ink (text.md semibold, one line); the message (text.md
-- fg_muted); with a `stack`, a "Stack trace" link disclosure (8 above its
-- content) over the trace in mono xs fg_muted on the inset fill, radius
-- field, padding 12, scrolling sideways. The footer: Retry (secondary sm,
-- the refresh glyph), Copy (ghost sm; copies the stack, else the message,
-- and reads "Copied" with a check for `horizon.code.copied` ms, the web's
-- 1500 too), and Report (ghost sm) when `on_report` is given. `open` (a
-- state, or a value: the card keeps its own; default closed) is whether
-- the trace shows.

local HzButton = require("@self/button")
local HzCard = require("@self/card")
local control = require("@self/control")
local disclosure = require("@self/disclosure")
local icons = require("@self/icons")

export type Props = {
	title: string?,
	message: string?,
	stack: string?,
	on_retry: (() -> ())?,
	on_report: (() -> ())?,
	open: any?,
}

local function trace(stack: string): Node
	local lines: { Node } = {}
	for line in string.gmatch(stack .. "\n", "(.-)\n") do
		table.insert(lines, control.text {
			line,
			literal = true,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			color = "$horizon.color.fg_muted",
		})
	end
	return ui.scroll_x {
		w_full = true,
		rounded = "$horizon.radius.field",
		bg = "$horizon.color.inset",
		ui.column { p = "$horizon.space.12", table.unpack(lines) },
	}
end

return ui.component(function(props: Props): Node
	local open = control.binding(props.open, false)
	local copied = ui.use_state(false)
	-- "Copied" holds a while, then reads "Copy" again: the effect owns the
	-- timer, so a second copy restarts it and unmounting stops it.
	ui.effect(function()
		if copied:get() then
			ui.on_cleanup(ui.after(ui.theme.get("horizon.code.copied") :: number, function()
				copied:set(false)
			end))
		end
	end)
	local function copy()
		local text = props.stack or props.message or ""
		if ui.clipboard.write(text) then
			copied:set(false) -- (a second copy holds "Copied" anew)
			copied:set(true)
		end
	end

	local footer: { [any]: any } = {
		items = "center",
		gap = "$horizon.space.8",
		HzButton { title = "Retry", size = "sm", icon = "refresh", action = props.on_retry },
		ui.show(
			copied,
			HzButton {
				title = "Copied",
				label = "Copy",
				variant = "ghost",
				size = "sm",
				icon = "check",
				action = copy,
			},
			HzButton { title = "Copy", variant = "ghost", size = "sm", icon = "copy", action = copy }
		),
	}
	if props.on_report then
		table.insert(footer, HzButton { title = "Report", variant = "ghost", size = "sm", action = props.on_report })
	end

	local card: { [any]: any } = {
		footer = ui.row(footer),
		-- The title row (web Card title: text-hz-md semibold, one line).
		ui.row {
			w_full = true,
			items = "center",
			gap = "$horizon.space.8",
			color = "$horizon.color.danger_fg",
			icons.svg("error", { aria_hidden = true }),
			control.text {
				props.title or "",
				literal = true,
				truncate = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.md.size",
				line_height = "$horizon.text.md.line",
				weight = "$horizon.weight.semibold",
				role = "heading",
			},
		},
	}
	if props.message then
		table.insert(card, control.text {
			props.message,
			literal = true,
			wrap = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.md.size",
			line_height = "$horizon.text.md.line",
			color = "$horizon.color.fg_muted",
		})
	end
	if props.stack then
		table.insert(card, ui.column {
			w_full = true,
			gap = "$horizon.space.8",
			disclosure.header { title = "Stack trace", open = open, variant = "link" },
			ui.show(open, trace(props.stack)),
		})
	end
	return HzCard(card)
end)
