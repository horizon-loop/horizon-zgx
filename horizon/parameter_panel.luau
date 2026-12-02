-- HzParameterPanel: generation settings in a card: a slider per field with
-- its live readout, then switches (web: horizon-ui `ParameterPanel`,
-- components/ai/ParameterPanel.tsx; desktop HzParameterPanel,
-- Components/AI/HzParameterPanel.swift).
--
--   HzParameterPanel {
--   	title = "Generation",
--   	fields = {
--   		{ id = "temperature", label = "Temperature", min = 0, max = 2, step = 0.1, value = 0.7, hint = "Randomness" },
--   	},
--   	options = { { id = "stream", label = "Stream tokens", is_on = true } },
--   	on_change = function(id, value) … end,
--   	on_reset = function() … end,
--   }
--
-- A card (elevation 1, padding 16) titled with the sliders icon (16, muted,
-- 6 from the title) and a ghost small Reset; under it a slider per field,
-- 16 apart: the label (base medium) and its hint (sm muted, right, on the
-- label's baseline) 6 over the slider, whose readout is 80 wide; then the
-- switches (sm) 10 apart under a hairline, 14 below it. Edits show at once
-- and go to `on_change(id, value)` (a number or a boolean); Reset puts the
-- given values back and calls `on_reset`.

local icons = require("@self/icons")
local HzButton = require("@self/button")
local HzCard = require("@self/card")
local control = require("@self/control")
local HzSlider = require("@self/slider")
local HzSwitch = require("@self/switch")

export type Field = {
	id: string,
	label: string,
	min: number,
	max: number,
	step: number,
	value: number,
	format: ((v: number) -> string)?,
	hint: string?,
}

export type Option = { id: string, label: string, is_on: boolean }

export type Props = {
	title: string?,
	fields: { Field },
	options: { Option }?,
	on_change: ((id: string, value: number | boolean) -> ())?,
	on_reset: (() -> ())?,
}

-- hz-literal: the readout's width (web `valueClassName="w-20"`), which keeps
-- the stacked tracks the same length, and the title icon's 16 (web
-- `size-4`): literals there too.
local READOUT = 80
local ICON = 16

return ui.component(function(props: Props): Node
	local options = props.options or {}
	-- Each value's state, the last value reported for it, and its given one.
	local entries: { { id: string, state: any, given: any, last: any } } = {}
	local function track(id: string, given: any): any
		local state = ui.use_state(given)
		local entry = { id = id, state = state, given = given, last = given }
		table.insert(entries, entry)
		-- An edit (not a reset) reports itself.
		ui.effect(function()
			local v = state:get()
			if v ~= entry.last then
				entry.last = v
				if props.on_change then
					props.on_change(id, v)
				end
			end
		end)
		return state
	end
	local function reset()
		for _, entry in entries do
			entry.last = entry.given
			entry.state:set(entry.given)
		end
		if props.on_reset then
			props.on_reset()
		end
	end

	local title: { [any]: any } = {
		gap = "$horizon.space.6",
		items = "center",
		min_w = 0,
		grow = 1,
		icons.svg("sliders", { size = ICON, tint = "$horizon.color.fg_muted" }),
	}
	if props.title then
		table.insert(title, control.text {
			props.title,
			literal = true,
			role = "heading",
			truncate = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.md.size",
			line_height = "$horizon.text.md.line",
			weight = "$horizon.weight.semibold",
			color = "$horizon.color.fg",
		})
	end
	local header = ui.row {
		w_full = true,
		items = "start",
		gap = "$horizon.space.12",
		ui.row(title),
		HzButton { title = "Reset", variant = "ghost", size = "sm", icon = "undo", action = reset },
	}

	local body: { [any]: any } = { w_full = true, gap = "$horizon.space.16" }
	for _, f in props.fields do
		local value = track(f.id, f.value)
		local top: { [any]: any } = {
			w_full = true,
			items = "baseline",
			justify = "between",
			gap = "$horizon.space.12",
			control.text {
				f.label,
				literal = true,
				shrink = 0,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.base.size",
				line_height = "$horizon.text.base.line",
				weight = "$horizon.weight.medium",
				color = "$horizon.color.fg",
			},
		}
		if f.hint then
			table.insert(top, control.text {
				f.hint,
				literal = true,
				truncate = true,
				min_w = 0,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				color = "$horizon.color.fg_muted",
			})
		end
		table.insert(body, ui.column {
			w_full = true,
			gap = "$horizon.space.6",
			ui.row(top),
			HzSlider {
				value = value,
				min = f.min,
				max = f.max,
				step = f.step,
				format = f.format,
				label = f.label,
				value_min_width = READOUT,
			},
		})
	end
	if #options > 0 then
		local switches: { [any]: any } = {
			w_full = true,
			relative = true,
			gap = "$horizon.space.10",
			pt = "$horizon.parameter.options_top",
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
		}
		for _, o in options do
			table.insert(switches, HzSwitch { is_on = track(o.id, o.is_on), title = o.label, size = "sm" })
		end
		table.insert(body, ui.column(switches))
	end

	return ui.column {
		role = "group",
		label = props.title or "Parameters",
		w_full = true,
		HzCard { padding = "md", header, ui.column(body) },
	}
end)
