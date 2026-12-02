-- HzFormField: a label, hint and validation message around any input (web:
-- horizon-ui `FormField`, components/inputs/FormField.tsx; desktop
-- HzFormField, Components/Inputs/HzTextField.swift).
--
--   HzFormField {
--   	label = "Branch name",
--   	hint = "Lowercase, no spaces",
--   	message = "A branch with this name exists",
--   	validation = "error",
--   	is_required = true,
--   	HzField { placeholder = "feature/rate-table", text = branch },
--   }
--
-- The label sm medium in fg, a danger `*` when required; the hint xs subtle;
-- the message xs in the validation's ink with its 12 icon; 6 between parts.
-- `orientation = "horizontal"` puts the label (and hint) in a 144 column, 8
-- down, 12 from the field. The fields inside (HzField, HzSearchField,
-- HzTextArea, HzNumberField, HzTagInput) take its validation ring when they
-- have none of their own, and its label as their accessible name.

local control = require("@self/control")
local icons = require("@self/icons")
local well = require("@self/well")

export type Props = {
	label: string?,
	hint: string?,
	message: string?,
	validation: well.Validation?,
	is_required: boolean?,
	orientation: ("vertical" | "horizontal")?,
	[number]: Node,
	children: { Node }?,
}

-- hz-literal: the horizontal label column (web `w-36`) and the message
-- icon's 12 (web `size-3`): literals there too.
local LABEL_W = 144
local ICON = 12

local MESSAGE: { [string]: { color: string, icon: icons.Name? } } = {
	none = { color = "$horizon.color.fg_muted" },
	error = { color = "$horizon.color.danger_fg", icon = "error" },
	warning = { color = "$horizon.color.warning_fg", icon = "warning" },
	success = { color = "$horizon.color.success_fg", icon = "success" },
}

local function small(text: string, color: string): Node
	return control.text {
		text,
		literal = true,
		wrap = true,
		font = "$horizon.font.sans",
		text_size = "$horizon.text.xs.size",
		line_height = "$horizon.text.xs.line",
		color = color,
	}
end

return ui.component(function(props: Props): Node
	local validation = props.validation or "none"
	local look = MESSAGE[validation]
	assert(look, `HzFormField: validation is "none", "error", "warning" or "success", not "{validation}"`)
	local orientation = props.orientation or "vertical"
	assert(
		orientation == "vertical" or orientation == "horizontal",
		`HzFormField: orientation is "vertical" or "horizontal", not "{orientation}"`
	)
	local horizontal = orientation == "horizontal"

	local label_block: Node? = nil
	if props.label then
		local name: { [any]: any } = {
			gap = "$horizon.space.2",
			items = "start",
			control.text {
				props.label,
				literal = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				weight = "$horizon.weight.medium",
				color = "$horizon.color.fg",
			},
		}
		if props.is_required then
			table.insert(name, control.text {
				"*",
				aria_hidden = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
				weight = "$horizon.weight.medium",
				color = "$horizon.color.danger",
			})
		end
		local block: { [any]: any } = { gap = "$horizon.space.2", ui.row(name) }
		if props.hint then
			table.insert(block, small(props.hint, "$horizon.color.fg_subtle"))
		end
		if horizontal then
			block.w = LABEL_W
			block.shrink = 0
			block.pt = "$horizon.space.8"
		end
		label_block = ui.column(block)
	end

	local field: { [any]: any } = {
		gap = "$horizon.space.6",
		grow = 1,
		min_w = 0,
		w_full = not horizontal or nil,
	}
	for _, child in props.children or {} do
		table.insert(field, child)
	end
	if not props.label and props.hint then
		table.insert(field, small(props.hint, "$horizon.color.fg_subtle"))
	end
	if props.message then
		local message: { [any]: any } = { gap = "$horizon.space.4", items = "center" }
		if look.icon then
			table.insert(message, icons.svg(look.icon, { size = ICON, tint = look.color }))
		end
		table.insert(message, small(props.message, look.color))
		table.insert(field, ui.row(message))
	end

	local root: { [any]: any } = {
		w_full = true,
		min_w = 0,
		provide = {
			[well.CONTEXT] = {
				validation = validation,
				required = props.is_required == true,
				label = props.label,
			},
		},
	}
	if horizontal then
		root.items = "start"
		root.gap = "$horizon.space.12"
	else
		root.gap = "$horizon.space.6"
	end
	if label_block then
		table.insert(root, label_block)
	end
	table.insert(root, ui.column(field))
	return if horizontal then ui.row(root) else ui.column(root)
end)
