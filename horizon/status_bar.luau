-- HzStatusBar: the window status bar, flat on the canvas (web: horizon-ui
-- `StatusBar` and `StatusBarItem`, components/shell/StatusBar.tsx; desktop
-- `HzStatusBar`, `HzStatusBarItem`, `HzStatusBarDefaultItems`,
-- Shell/HzStatusBar.swift). `$horizon.shell.status_bar.h` tall, 12 from its
-- ends: `leading` content (a breadcrumb path), then at the right a running
-- task's progress (a 120-point bar and its label) and the `trailing` items,
-- 2 apart.
--
--   HzStatusBar {}                                   -- the web demo bar
--   HzStatusBar { progress = { label = "Indexing" }, leading = crumbs, trailing = {
--   	HzStatusBar.Item { text = "42:18", mono = true },
--   	HzStatusBar.Item { text = "main", icon = "gitBranch", action = pick_branch },
--   } }
--
-- With neither `leading` nor `trailing` it is the web demo's bar: the
-- breadcrumb path, then position, line ending, encoding, indent, branch and
-- Apollo idle (`HzStatusBar.DefaultItems`, the values in `HzStatusBar.DEMO`).
--
-- An item (`HzStatusBar.Item`, native `HzStatusBarItem`) is a pill
-- `$horizon.shell.status_bar.item` tall, 8 sideways, a 12-point icon 6
-- before text sm, in its tone's text colour (neutral: muted; the ai tone
-- keeps the body ink and puts its hue on the icon). With an `action` it is a
-- button that tints on hover; with a `tooltip` it explains itself on hover
-- and on keyboard focus (a static item with a tooltip takes focus).

local HzBreadcrumbs = require("@self/breadcrumbs")
local HzProgressBar = require("@self/progress_bar")
local HzStatusDot = require("@self/status_dot")
local HzTooltip = require("@self/tooltip")
local control = require("@self/control")
local icons = require("@self/icons")
local tone = require("@self/tone")

export type ItemProps = {
	text: string,
	-- An icon name or a node (a status dot).
	icon: (icons.Name | Node)?,
	tone: tone.DesktopTone?,
	tooltip: string?,
	mono: boolean?,
	-- The text in the AI shimmer's colours, for an agent at work (static
	-- here: docs/Gaps.md).
	shimmers: boolean?,
	action: (() -> ())?,
}

export type Progress = { label: string, value: number? }

export type Props = {
	progress: Progress?,
	leading: (Node | { Node })?,
	trailing: (Node | { Node })?,
}

local function list(v: (Node | { Node })?): { Node }
	if v == nil then
		return {}
	elseif type(v) == "table" then
		return v :: { Node }
	end
	return { v :: Node }
end

local Item = ui.component(function(props: ItemProps): Node
	local name: tone.DesktopTone = props.tone or "neutral"
	local palette = tone.desktop(name)
	local rest = if name == "neutral" then "$horizon.color.fg_muted" else palette.fg
	local hovered = ui.use_state(false)
	local function color(): string
		return if props.action and hovered:get() then "$horizon.color.fg" else rest
	end
	local p: { [any]: any } = {
		h = "$horizon.shell.status_bar.item",
		shrink = 0,
		px = "$horizon.space.8",
		gap = "$horizon.space.6",
		items = "center",
		rounded = "$radius.full",
		color = color,
		label = props.text,
	}
	if props.icon then
		local glyph = if type(props.icon) == "string"
			then icons.svg(props.icon :: icons.Name, { size = "$horizon.shell.status_bar.icon" })
			else props.icon :: Node
		if name == "ai" then
			table.insert(p, ui.row { items = "center", color = palette.glyph, glyph })
		else
			table.insert(p, glyph)
		end
	end
	table.insert(
		p,
		control.text {
			props.text,
			literal = true,
			wrap = false,
			font = if props.mono then "$horizon.font.mono" else "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			line_height = "$horizon.text.sm.line",
			color = if props.shimmers then "$horizon.color.ai_text_2" else nil,
		}
	)
	if props.action then
		p.role = "button"
		p.focusable = true
		p.focus = control.ring
		p.on_hover = function(inside: boolean)
			hovered:set(inside)
		end
		p.bg = function(): string
			-- (Fully transparent at rest: the bar shows.)
			return if hovered:get() then "$horizon.color.hover" else "transparent"
		end
		p.on_click = props.action
		p.on_key = function(e): boolean
			if e.key == "Enter" or e.key == " " then
				props.action()
				return true
			end
			return false
		end
	elseif props.tooltip then
		-- Reachable by keyboard so its tooltip is too.
		p.focusable = true
		p.focus = control.ring
	end
	if props.tooltip then
		for k, v in HzTooltip.props(props.tooltip, { side = "top" }) do
			p[k] = v
		end
	end
	return ui.row(p)
end)

-- The web demo's status values (native `HzStatusBarDemo`).
local DEMO = {
	path = { "kotlin-service", "billing", "InvoiceService.kt" },
	position = "42:18",
	line_ending = "LF",
	encoding = "UTF-8",
	indent = "4 spaces",
	branch = "feature/rate-table",
	agent = "Apollo · idle",
}

-- The demo bar's trailing cells (native `HzStatusBarDefaultItems`).
local function default_items(): { Node }
	return {
		Item { text = DEMO.position, mono = true },
		Item { text = DEMO.line_ending },
		Item { text = DEMO.encoding },
		Item { text = DEMO.indent },
		Item { text = DEMO.branch, icon = "gitBranch" },
		Item { text = DEMO.agent, icon = HzStatusDot { status = "idle", pulse = false } },
	}
end

-- hz-literal: the demo breadcrumb's `maxItems={5}`, a count.
local DEMO_CRUMBS = 5

local HzStatusBar = ui.component(function(props: Props): Node
	local demo = props.leading == nil and props.trailing == nil
	local leading = list(props.leading)
	local trailing = list(props.trailing)
	if demo then
		local items = {}
		for _, label in DEMO.path do
			table.insert(items, { label = label })
		end
		leading = { HzBreadcrumbs { items = items, max_items = DEMO_CRUMBS, size = "sm" } }
		trailing = default_items()
	end
	local bar: { [any]: any } = {
		h = "$horizon.shell.status_bar.h",
		w_full = true,
		shrink = 0,
		px = "$horizon.space.12",
		gap = "$horizon.space.2",
		items = "center",
		font = "$horizon.font.sans",
		text_size = "$horizon.text.sm.size",
		line_height = "$horizon.text.sm.line",
		color = "$horizon.color.fg_muted",
		role = "group",
		label = "Status bar",
	}
	for _, node in leading do
		table.insert(bar, node)
	end
	table.insert(bar, ui.div { grow = 1 })
	local progress = props.progress
	if progress then
		table.insert(
			bar,
			ui.row {
				role = "status",
				shrink = 0,
				gap = "$horizon.space.8",
				px = "$horizon.space.8",
				mr = "$horizon.space.4",
				items = "center",
				ui.column {
					w = "$horizon.shell.status_bar.progress",
					HzProgressBar { value = progress.value, size = "xs", label = progress.label },
				},
				control.text {
					progress.label,
					literal = true,
					wrap = false,
					font = "$horizon.font.sans",
					text_size = "$horizon.text.sm.size",
					line_height = "$horizon.text.sm.line",
				},
			}
		)
	end
	for _, node in trailing do
		table.insert(bar, node)
	end
	return ui.row(bar)
end)

return setmetatable({
	Item = Item,
	DefaultItems = default_items,
	DEMO = DEMO,
}, {
	__call = function(_, props: Props): Node
		return HzStatusBar(props)
	end,
})
