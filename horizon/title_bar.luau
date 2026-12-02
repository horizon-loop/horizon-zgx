-- HzTitleBar: the window title bar on the canvas (web: horizon-ui
-- `TitleBar`, components/shell/TitleBar.tsx; desktop `HzTitleBar`,
-- `HzWindowPlatform`, `HzTrafficLights`, `HzTrafficLightLayout`,
-- Shell/HzTitleBar.swift, Shell/HzWindowChrome.swift).
-- `$horizon.shell.titlebar.h` tall, 12 from the window edges, its parts 6
-- apart. On the mac the traffic lights come first (drawn, or room for the
-- native ones), then the project and branch chips, the run widget at the
-- right, and the keys: ghost round keys straight on the bar, no tray.
-- Windows and Linux end with drawn minimise, maximise and close buttons. The
-- empty bar drags the window and a double click does the system's title-bar
-- double click (zgx `window_drag`).
--
--   HzTitleBar { project = "kotlin-service", branch = "feature/rate-table",
--       run_widget = HzRunControl {}, on_search = search }
--
-- The default keys are Ask Apollo (pressed, with an AI live dot and the AI
-- glow while `ai_active`), Search and Settings, after a danger Stop key and
-- a groove when `on_stop` is set; `actions` (a node or a list) replaces
-- them. The drawn window buttons call `on_minimize`, `on_maximize` and
-- `on_close`: a script can't act on its window in zgx (docs/Gaps.md).
--
-- `HzTitleBar.light_origin(index, size, height?, leading?)` is the native
-- `HzTrafficLightLayout.origin`: where AppKit's button `index` (0 close, 1
-- minimise, 2 zoom) of `size` goes, centred on the drawn dots, for a host's
-- `traffic_lights` (zgx.json) under `lights = "native"`.

local HzGroove = require("@self/groove")
local HzIconButton = require("@self/icon_button")
local HzKey = require("@self/key")
local ShellChip = require("@self/shell_chip")
local avatar = require("@self/avatar")
local control = require("@self/control")
local icons = require("@self/icons")

export type Platform = "mac" | "windows" | "linux"

export type Props = {
	project: string?,
	branch: string?,
	platform: Platform?,
	lights: ("drawn" | "native")?,
	ai_active: boolean?,
	on_stop: (() -> ())?,
	on_search: (() -> ())?,
	on_settings: (() -> ())?,
	on_ask_apollo: (() -> ())?,
	on_project_click: (() -> ())?,
	on_branch_click: (() -> ())?,
	on_minimize: (() -> ())?,
	on_maximize: (() -> ())?,
	on_close: (() -> ())?,
	run_widget: Node?,
	actions: (Node | { Node })?,
}

local function noop() end

-- hz-literal: three traffic lights, the count of the mac's window buttons.
local LIGHTS = 3

-- The room the lights take: three dots, two 8-point gaps.
local function lights_width(): number
	local dot = control.points("$horizon.shell.titlebar.light")
	local gap = control.points("$horizon.space.8")
	return LIGHTS * dot + (LIGHTS - 1) * gap
end

local function traffic_lights(drawn: boolean): Node
	if not drawn then
		return ui.div {
			w = lights_width(),
			h = "$horizon.shell.titlebar.light",
			mr = "$horizon.space.12",
			shrink = 0,
			aria_hidden = true,
		}
	end
	local row: { [any]: any } = { mr = "$horizon.space.12", gap = "$horizon.space.8", shrink = 0, aria_hidden = true }
	for i = 1, LIGHTS do
		-- Platform chrome mock: the web's fixed hues (horizon.color.traffic_1-3).
		table.insert(row, ui.div {
			w = "$horizon.shell.titlebar.light",
			h = "$horizon.shell.titlebar.light",
			rounded = "$radius.full",
			bg = `$horizon.color.traffic_{i}`,
		})
	end
	return ui.row(row)
end

local function default_keys(props: Props): { Node }
	local keys: { Node } = {}
	if props.on_stop then
		table.insert(keys, HzKey {
			icon = "stop",
			label = "Stop all",
			size = "sm",
			shape = "round",
			look = "ghost",
			tone = "danger",
			action = props.on_stop,
		})
		table.insert(keys, HzGroove { length = "$horizon.groove.short" })
	end
	local active = props.ai_active == true
	-- The glow sits behind the key, on a wrapper (web `data-ai-glow`). zgx
	-- paints an outer shadow under its box too (CSS clips it there), so the
	-- wrapper takes the bar's canvas while it glows, keeping the glow out of
	-- the key's face (docs/Gaps.md).
	table.insert(keys, ui.row {
		rounded = "$radius.full",
		shrink = 0,
		shadow = if active then "$horizon.shadow.ai_glow" else nil,
		bg = if active then "$horizon.color.canvas" else nil,
		HzKey {
			icon = "sparkles",
			label = if active then "Ask Apollo, working" else "Ask Apollo",
			size = "sm",
			shape = "round",
			look = "ghost",
			tone = "ai",
			state = if active then "pressed" else nil,
			live = if active then "ai" else nil,
			action = props.on_ask_apollo or noop,
		},
	})
	table.insert(keys, HzKey {
		icon = "search",
		label = "Search",
		size = "sm",
		shape = "round",
		look = "ghost",
		action = props.on_search or noop,
	})
	table.insert(keys, HzKey {
		icon = "settings",
		label = "Settings",
		size = "sm",
		shape = "round",
		look = "ghost",
		action = props.on_settings or noop,
	})
	return keys
end

local HzTitleBar = ui.component(function(props: Props): Node
	local platform: Platform = props.platform or "mac"
	local icon = control.points("$horizon.shell.chip.icon")
	local bar: { [any]: any } = {
		h = "$horizon.shell.titlebar.h",
		w_full = true,
		shrink = 0,
		px = "$horizon.space.12",
		gap = "$horizon.space.6",
		items = "center",
		window_drag = true,
		role = "group",
		label = "Title bar",
		font = "$horizon.font.sans",
		text_size = "$horizon.text.base.size",
		line_height = "$horizon.text.base.line",
		color = "$horizon.color.fg",
	}
	if platform == "mac" then
		table.insert(bar, traffic_lights(props.lights ~= "native"))
	end
	if props.project then
		table.insert(bar, ShellChip {
			label = `Project {props.project}`,
			action = props.on_project_click or noop,
			content = {
				ui.row {
					w = "$horizon.shell.titlebar.mark",
					h = "$horizon.shell.titlebar.mark",
					shrink = 0,
					items = "center",
					justify = "center",
					rounded = "$horizon.radius.chip",
					bg = "$horizon.color.cat_2",
					aria_hidden = true,
					control.text {
						avatar.initials(props.project),
						literal = true,
						text_size = "$horizon.shell.titlebar.mark_text",
						line_height = "$horizon.shell.titlebar.mark_text",
						weight = "$horizon.weight.semibold",
						color = "$horizon.color.on_fill",
					},
				},
				control.text {
					props.project,
					literal = true,
					wrap = false,
					-- (ShellChip's type, on the text for its baseline.)
					font = "$horizon.font.sans",
					text_size = "$horizon.text.base.size",
					line_height = "$horizon.text.base.line",
				},
				icons.svg("chevronsUpDown", { size = icon, tint = "$horizon.color.fg_subtle", aria_hidden = true }),
			},
		})
	end
	if props.branch then
		table.insert(bar, ShellChip {
			label = `Branch {props.branch}`,
			color = "$horizon.color.fg_muted",
			action = props.on_branch_click or noop,
			content = {
				icons.svg("gitBranch", { size = icon, aria_hidden = true }),
				control.text {
					props.branch,
					literal = true,
					wrap = false,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.base.size",
					line_height = "$horizon.text.base.line",
				},
			},
		})
	end
	table.insert(bar, ui.div { grow = 1 })
	if props.run_widget then
		table.insert(bar, props.run_widget)
	end
	local keys: { [any]: any } = {
		shrink = 0,
		gap = "$horizon.space.4",
		items = "center",
		role = "group",
		label = "Window actions",
	}
	local actions = props.actions
	local list = if actions == nil
		then default_keys(props)
		elseif type(actions) == "table" then actions :: { Node }
		else { actions :: Node }
	for _, k in list do
		table.insert(keys, k)
	end
	table.insert(bar, ui.row(keys))
	if platform ~= "mac" then
		table.insert(bar, ui.row {
			ml = "$horizon.space.4",
			shrink = 0,
			items = "center",
			HzIconButton {
				icon = "windowMinimize",
				label = "Minimize window",
				size = "sm",
				action = props.on_minimize or noop,
			},
			HzIconButton {
				icon = "windowMaximize",
				label = "Maximize window",
				size = "sm",
				action = props.on_maximize or noop,
			},
			HzIconButton { icon = "windowClose", label = "Close window", size = "sm", action = props.on_close or noop },
		})
	end
	return ui.row(bar)
end)

-- The native `HzTrafficLightLayout.origin`: the top left of AppKit's
-- window button `index` (0 close, 1 minimise, 2 zoom) of `size` in a title
-- bar `height` tall (default the bar's), the first light `leading` from the
-- window's edge (default 12), centred on the drawn dots, on whole points,
-- from the window's top left (zgx.json `traffic_lights` takes the close
-- button's).
local function light_origin(index: number, size: { w: number, h: number }, height: number?, leading: number?): { x: number, y: number }
	local dot = control.points("$horizon.shell.titlebar.light")
	local pitch = dot + control.points("$horizon.space.8")
	local h = height or control.points("$horizon.shell.titlebar.h")
	local lead = leading or control.points("$horizon.space.12")
	-- hz-literal: halves, to centre the button on its dot and in the bar.
	local centre = lead + dot / 2 + pitch * index
	return { x = math.round(centre - size.w / 2), y = math.round((h - size.h) / 2) }
end

return setmetatable({ light_origin = light_origin }, {
	__call = function(_, props: Props): Node
		return HzTitleBar(props)
	end,
})
