-- HzConfirmPopover: a compact "are you sure" anchored to its trigger (web:
-- horizon-ui `ConfirmPopover`, components/feedback/ConfirmPopover.tsx;
-- desktop HzConfirmPopover). Built on HzPopover.
--
--   HzConfirmPopover {
--       title = "Delete branch feature/rate-table?", description = "This can't be undone.",
--       confirm_label = "Delete", on_confirm = delete,
--       trigger = function(toggle) return HzButton { title = "Delete branch", variant = "ghost", action = toggle } end,
--   }
--   HzConfirmPopover.Panel { title = …, description = …, confirm_label = … }  -- the panel alone (mocks, stories)
--
-- An HzPopover `horizon.confirm_popover.width` (280) wide, 12 in, below the
-- trigger lined up with its start, 6 off: the title in text.md medium, the
-- description 4 under it in text.sm fg_muted, then 12 under that the two
-- small buttons at the end, 8 apart: a ghost Cancel and the confirm button
-- in the `tone`'s variant (`danger`, the default, or `accent`). Either
-- button closes it, the confirm one then calling `on_confirm`; Escape and a
-- click outside close it too. Opened, focus moves to Cancel and stays
-- inside; closed, it goes back to the trigger. `is_presented` is a state
-- it reads and writes (its own by default); the panel is labelled by the
-- title.

local HzButton = require("@self/button")
local HzPopover = require("@self/popover")
local control = require("@self/control")

export type Tone = "danger" | "accent"
export type Props = {
	title: string?,
	description: string?,
	confirm_label: string?,
	cancel_label: string?,
	tone: Tone?,
	on_confirm: (() -> ())?,
	is_presented: any?,
	-- The trigger, given the function toggling the popover.
	trigger: (toggle: () -> ()) -> Node,
}

local function content(props: Props, close: () -> ()): Node
	local tone: Tone = props.tone or "danger"
	assert(tone == "danger" or tone == "accent", `HzConfirmPopover: tone is "danger" or "accent", not "{tone}"`)
	local column: { [any]: any } = { w_full = true }
	if props.title then
		table.insert(column, control.text {
			props.title,
			literal = true,
			wrap = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.md.size",
			line_height = "$horizon.text.md.line",
			weight = "$horizon.weight.medium",
			color = "$horizon.color.fg",
		})
	end
	if props.description then
		table.insert(column, control.text {
			props.description,
			literal = true,
			wrap = true,
			mt = "$horizon.space.4",
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			color = "$horizon.color.fg_muted",
		})
	end
	table.insert(column, ui.row {
		mt = "$horizon.space.12",
		gap = "$horizon.space.8",
		justify = "end",
		HzButton { title = props.cancel_label or "Cancel", variant = "ghost", size = "sm", action = close },
		HzButton {
			title = props.confirm_label or "Confirm",
			variant = tone,
			size = "sm",
			action = function()
				close()
				if props.on_confirm then
					props.on_confirm()
				end
			end,
		},
	})
	return ui.column(column)
end

local function nothing() end

-- The panel alone, at rest where it is put.
local Panel = ui.component(function(props: Props): Node
	return HzPopover.Panel { width = "$horizon.confirm_popover.width", content(props, nothing) }
end)

local HzConfirmPopover = ui.component(function(props: Props): Node
	assert(props.trigger ~= nil, "HzConfirmPopover: trigger (a function of the toggle) is required")
	local open = control.binding(props.is_presented, false)
	local function toggle()
		open:set(not open:peek())
	end
	local function close()
		open:set(false)
	end
	return HzPopover {
		is_presented = open,
		anchor = props.trigger(toggle),
		label = props.title or props.confirm_label or "Confirm",
		width = "$horizon.confirm_popover.width",
		content(props, close),
	}
end)

return setmetatable({ Panel = Panel }, {
	__call = function(_, props: Props): Node
		return HzConfirmPopover(props)
	end,
})
