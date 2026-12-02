-- HzPathBar: the code location above the editor (web: horizon-ui `PathBar`,
-- components/shell/PathBar.tsx; desktop `HzPathBar`,
-- Shell/HzEditorTabs.swift). `$horizon.shell.path_bar.h` tall between soft
-- 1-point hairlines (`line_soft`), 16 from its ends; segments 6 apart after
-- 12-point subtle chevrons, each an optional icon (a file kind's HzFileIcon
-- or an icon) and its label in text sm; muted, the last segment (the current
-- location) in the foreground. Not interactive; it reads out as one label.
--
--   HzPathBar { segments = {
--   	{ label = "billing", kind = "module" },
--   	{ label = "InvoiceService", kind = "kotlin" },
--   	{ label = "post()" },
--   } }

local control = require("@self/control")
local HzFileIcon = require("@self/file_icon")
local icons = require("@self/icons")

export type Segment = { label: string, kind: string?, icon: icons.Name? }
export type Props = { segments: { Segment } }

-- hz-literal: the web's icon box (`FileIcon size={14}`), a literal there too.
local ICON = 14

local function hairline(edge: "top" | "bottom"): Node
	return ui.div {
		absolute = true,
		left = 0,
		right = 0,
		[edge] = 0,
		h = 1,
		bg = "$horizon.color.line_soft",
		aria_hidden = true,
	}
end

return ui.component(function(props: Props): Node
	local segments = props.segments
	local labels = {}
	local row: { [any]: any } = { min_w = 0, gap = "$horizon.space.6", items = "center" }
	for i, s in segments do
		table.insert(labels, s.label)
		local last = i == #segments
		local item: { [any]: any } = {
			min_w = 0,
			gap = "$horizon.space.6",
			items = "center",
			color = if last then "$horizon.color.fg" else "$horizon.color.fg_muted",
		}
		if i > 1 then
			table.insert(
				item,
				icons.svg("chevronRight", { size = "$horizon.shell.path_bar.chevron", tint = "$horizon.color.fg_subtle" })
			)
		end
		if s.icon then
			table.insert(item, icons.svg(s.icon, { size = ICON }))
		elseif s.kind then
			table.insert(item, HzFileIcon { kind = s.kind :: any, size = ICON })
		end
		table.insert(
			item,
			control.text {
				s.label,
				literal = true,
				truncate = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.sm.size",
				line_height = "$horizon.text.sm.line",
			}
		)
		table.insert(row, ui.row(item))
	end
	return ui.row {
		h = "$horizon.shell.path_bar.h",
		w_full = true,
		shrink = 0,
		relative = true,
		px = "$horizon.space.16",
		items = "center",
		font = "$horizon.font.sans",
		text_size = "$horizon.text.sm.size",
		line_height = "$horizon.text.sm.line",
		color = "$horizon.color.fg_muted",
		role = "group",
		label = "Code path: " .. table.concat(labels, ", "),
		hairline("top"),
		hairline("bottom"),
		ui.row(row),
	}
end)
