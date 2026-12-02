-- HzSidebar: expanded (Agents selected, a count badge, a shortcut badge, an
-- open row with children) and the collapsed rail. No hover pinned: the web
-- Sidebar has no prop for it (the highlight is covered by
-- tests/navigation_bars.test.luau). Web reference:
-- tools/references/stories.tsx `sidebar`, `sidebar-collapsed`.

local horizon = require("@horizon")
local hzDepth = horizon.hzDepth
local icons = horizon.icons

local SECTIONS = {
	{
		id = "top",
		items = {
			{ id = "new-chat", label = "New chat", icon = "plus" },
			{ id = "search", label = "Search", icon = "search", badge = { shortcut = { "⌘", "K" } } },
		},
	},
	{
		id = "workspace",
		title = "Workspace",
		items = {
			{ id = "agents", label = "Agents", icon = "bot" },
			{ id = "runs", label = "Runs", icon = "play", badge = { text = "3" } },
			{
				id = "evals",
				label = "Evals",
				icon = "test",
				default_open = true,
				children = {
					{ id = "smoke", label = "Smoke" },
					{ id = "regression", label = "Regression" },
				},
			},
		},
	},
	{
		id = "recents",
		title = "Recents",
		items = {
			{ id = "chat-flaky", label = "Fix flaky checkout test" },
			{ id = "chat-retry", label = "Explain retry backoff" },
		},
	},
}

local function mark(): Node
	-- The web's `bg-hz-ink-fill` monogram tile.
	local tile: { [any]: any } = hzDepth.fill("horizon.gradient.ink")
	tile = table.clone(tile)
	-- hz-literal: the web's `size-6` monogram tile.
	tile.w = 24
	tile.h = 24
	tile.shrink = 0
	tile.rounded = "$horizon.radius.chip"
	tile.items = "center"
	tile.justify = "center"
	table.insert(
		tile,
		horizon.control.text {
			"H",
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			weight = "$horizon.weight.semibold",
			color = "$horizon.color.on_ink",
		}
	)
	return ui.row(tile)
end

local function header(collapsed: boolean): Node
	if collapsed then
		return mark()
	end
	return ui.row {
		grow = 1,
		min_w = 0,
		gap = "$horizon.space.8",
		items = "center",
		mark(),
		horizon.control.text {
			"Horizon Loop",
			literal = true,
			grow = 1,
			min_w = 0,
			truncate = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.base.size",
			line_height = "$horizon.text.base.line",
			weight = "$horizon.weight.medium",
			color = "$horizon.color.fg",
		},
		-- hz-literal: the web's `size-3.5` icon.
		icons.svg("chevronsUpDown", { size = 14, tint = "$horizon.color.fg_subtle" }),
	}
end

local function avatar(): Node
	return ui.row {
		-- hz-literal: a 24 avatar, the web's `size={24}`.
		w = 24,
		h = 24,
		shrink = 0,
		rounded = "$radius.full",
		bg = "$horizon.color.accent_tint",
		items = "center",
		justify = "center",
		horizon.control.text {
			"AL",
			literal = true,
			font = "$horizon.font.sans",
			text_size = "$horizon.text.xs.size",
			line_height = "$horizon.text.xs.line",
			weight = "$horizon.weight.semibold",
			color = "$horizon.color.accent_fg",
		},
	}
end

local function footer(collapsed: boolean): Node
	if collapsed then
		return avatar()
	end
	return ui.row {
		grow = 1,
		min_w = 0,
		gap = "$horizon.space.8",
		items = "center",
		avatar(),
		ui.column {
			grow = 1,
			min_w = 0,
			horizon.control.text {
				"Ada Lovelace",
				literal = true,
				truncate = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.base.size",
				line_height = "$horizon.text.base.line",
				color = "$horizon.color.fg",
			},
			horizon.control.text {
				"ada@example.com",
				literal = true,
				truncate = true,
				font = "$horizon.font.sans",
				text_size = "$horizon.text.xs.size",
				line_height = "$horizon.text.xs.line",
				color = "$horizon.color.fg_subtle",
			},
		},
	}
end

local function sidebar(collapsed: boolean): Node
	return horizon.HzSidebar {
		sections = SECTIONS,
		selection = "agents",
		collapsed = collapsed,
		header = header,
		footer = footer,
	}
end

return {
	{
		id = "sidebar",
		component = "HzSidebar",
		w = 240,
		h = 520,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.row { h = 520, sidebar(false) } -- hz-literal: the story's height
		end,
	},
	{
		id = "sidebar-collapsed",
		component = "HzSidebar",
		w = 48,
		h = 340,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return ui.row { h = 340, sidebar(true) } -- hz-literal: the story's height
		end,
	},
}
