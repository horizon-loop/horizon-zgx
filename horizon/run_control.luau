-- HzRunControl: the run configuration chip with its configuration menu and
-- the run, debug, rerun and stop buttons (web: horizon-ui `RunControl`,
-- components/shell/RunControl.tsx; desktop `HzRunControl`, `HzRunStatus`,
-- Shell/HzTitleBar.swift).
--
--   HzRunControl { configuration = config, status = "running", on_run = run, on_stop = stop }
--
-- Idle: the chip in the foreground with Run and Debug. Running or debugging:
-- the chip in the status tone's tint (success, info) with a dot of its fill,
-- Rerun and a danger Stop. Building: the same in the warning tone, with an
-- indeterminate bar under the chip and no Rerun. The chip opens a menu of
-- `configurations` (a radio group, HzDropdownMenu); `configuration` is a
-- state of the chosen name (or its own, from the first). The status dot's
-- ring pulse isn't drawn (docs/Gaps.md, as HzStatusDot's).

local HzDropdownMenu = require("@self/dropdown_menu")
local HzIconButton = require("@self/icon_button")
local HzProgressBar = require("@self/progress_bar")
local ShellChip = require("@self/shell_chip")
local control = require("@self/control")
local icons = require("@self/icons")
local tone = require("@self/tone")

export type Status = "idle" | "running" | "debugging" | "building"

export type Props = {
	configurations: { string }?,
	configuration: any?,
	status: Status?,
	on_run: (() -> ())?,
	on_debug: (() -> ())?,
	on_stop: (() -> ())?,
}

-- The web demo's configurations (native `HzRunControl.demoConfigurations`).
local DEMO = { "InvoiceServiceTest", "RateTableTest", "Application" }

local TONE: { [Status]: tone.DesktopTone? } = {
	idle = nil,
	running = "success",
	debugging = "info",
	building = "warning",
}

local function noop() end

local HzRunControl = ui.component(function(props: Props): Node
	local configurations = props.configurations or DEMO
	local status: Status = props.status or "idle"
	assert(status == "idle" or TONE[status], `HzRunControl: no status "{status}"`)
	local current = control.binding(props.configuration, configurations[1] or "")
	local open = ui.use_state(false)
	local name = TONE[status]
	local palette = if name then tone.desktop(name) else nil

	-- A name not in the list shows first (web `all`).
	local options = {}
	local now = current:peek()
	if now ~= "" and not table.find(configurations, now) then
		table.insert(options, { value = now, label = now })
	end
	for _, c in configurations do
		table.insert(options, { value = c, label = c })
	end

	local chip_parts: { Node } = {}
	if palette then
		table.insert(
			chip_parts,
			ui.div {
				w = "$horizon.dot",
				h = "$horizon.dot",
				shrink = 0,
				rounded = "$radius.full",
				bg = palette.fill,
				aria_hidden = true,
			}
		)
	end
	table.insert(
		chip_parts,
		control.text {
			function(): string
				return current:get()
			end,
			wrap = false,
			-- (ShellChip's type, on the text for its baseline.)
			font = "$horizon.font.sans",
			text_size = "$horizon.text.base.size",
			line_height = "$horizon.text.base.line",
		}
	)
	table.insert(
		chip_parts,
		icons.svg("chevronDown", { size = ShellChip.ICON, tint = "$horizon.color.fg_subtle", aria_hidden = true })
	)
	local chip = ShellChip {
		label = `{now}, {if status == "idle" then "configuration" else status}`, -- (the native's, as built)
		tint = if palette then palette.tint else nil,
		color = if palette then palette.fg else nil,
		action = function()
			open:set(not open:peek())
		end,
		content = chip_parts,
	}
	local anchor: { [any]: any } = {
		relative = true,
		shrink = 0,
		HzDropdownMenu.attach(chip, {
			items = { { kind = "radio", id = "configurations", selection = current, options = options } },
			is_presented = open,
		}),
	}
	if status == "building" then
		table.insert(
			anchor,
			ui.column {
				absolute = true,
				-- (Insets take points: a token there isn't resolved.)
				left = control.points("$horizon.space.16"),
				right = control.points("$horizon.space.16"),
				bottom = 0,
				pointer_events = "none",
				HzProgressBar { value = nil, size = "xs", tone = "warning", label = `Building {now}` },
			}
		)
	end

	local row: { [any]: any } = {
		shrink = 0,
		gap = "$horizon.space.4",
		items = "center",
		role = "group",
		label = "Run control",
		ui.row(anchor),
	}
	if status == "idle" then
		table.insert(row, HzIconButton { icon = "play", label = "Run", size = "sm", action = props.on_run or noop })
		table.insert(row, HzIconButton { icon = "debug", label = "Debug", size = "sm", action = props.on_debug or noop })
	else
		if status ~= "building" then
			table.insert(row, HzIconButton { icon = "rerun", label = "Rerun", size = "sm", action = props.on_run or noop })
		end
		-- The danger Stop (web `text-hz-danger` on the ghost icon button).
		table.insert(
			row,
			HzIconButton {
				icon = icons.svg("stop", { size = control.points("$horizon.shell.chip.icon"), tint = "$horizon.color.danger" }),
				label = "Stop",
				size = "sm",
				action = props.on_stop or noop,
			}
		)
	end
	return ui.row(row)
end)

return setmetatable({ DEMO = DEMO }, {
	__call = function(_, props: Props): Node
		return HzRunControl(props)
	end,
})
