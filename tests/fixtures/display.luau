-- The display components with what tests/display.test.luau measures:
-- badges, avatars, file icons, chips, deltas, progress, stats, sparklines.

-- (Each module by itself, so the fixture needs only what it shows.)
local avatar = require("@horizon/avatar")
local horizon = {
	HzTheme = require("@horizon/theme"),
	HzBadge = require("@horizon/badge"),
	HzAvatar = avatar.HzAvatar,
	HzAvatarStack = avatar.HzAvatarStack,
	HzFileIcon = require("@horizon/file_icon"),
	HzStatusPill = require("@horizon/status_pill"),
	HzResourceChip = require("@horizon/resource_chip"),
	HzAttachmentChip = require("@horizon/attachment_chip"),
	HzProgressBar = require("@horizon/progress_bar"),
	HzProgressRing = require("@horizon/progress_bar").Ring,
	HzStat = require("@horizon/stat"),
	HzDeltaPill = require("@horizon/delta_pill"),
	HzSparkline = require("@horizon/sparkline"),
	HzCaret = require("@horizon/caret"),
}
horizon.HzTheme.setup()

local removed = ui.state("removed", 0)
local opened = ui.state("opened", 0)
local done = ui.state("done", 30)
local busy = ui.state("busy", false)
local series = ui.state("series", { 4, 6, 5, 8, 7, 9 })

local function bump(s: any)
	s:set(s:peek() + 1)
end

return ui.column {
	p = "$horizon.space.20",
	gap = "$horizon.space.8",
	items = "start",
	ui.row {
		gap = "$horizon.space.8",
		items = "center",
		horizon.HzStatusPill { id = "pill", status = "ok", label = "Synced", detail = "2m ago" },
		horizon.HzStatusPill { id = "pill-sync", status = "syncing", label = "Syncing" },
		horizon.HzResourceChip { id = "chip-static", name = "payments-service" },
		horizon.HzResourceChip {
			id = "chip-button",
			name = "horizon-ui",
			color = "cat-5",
			action = function()
				bump(opened)
			end,
		},
		horizon.HzResourceChip { id = "chip-off", name = "Off", action = function()
			bump(opened)
		end, disabled = true },
	},
	ui.row {
		gap = "$horizon.space.8",
		items = "center",
		horizon.HzAttachmentChip { id = "att", attachment = { id = "a", name = "Main.kt", tokens = 1240 } },
		horizon.HzAttachmentChip {
			id = "att-remove",
			attachment = { id = "b", name = "a-very-long-file-name-that-will-not-fit-the-chip.json", size = "4 KB" },
			on_remove = function()
				bump(removed)
			end,
		},
		horizon.HzDeltaPill { id = "delta", value = "1.2k", delta = 12.4 },
		horizon.HzDeltaPill { id = "delta-flat", delta = 0 },
		horizon.HzDeltaPill { id = "delta-down", delta = -4.25 },
	},
	ui.column {
		w = 240,
		gap = "$horizon.space.8",
		horizon.HzProgressBar { id = "bar", value = done, total = 60, label = "Upload" },
		horizon.HzProgressBar { id = "bar-busy", value = function()
			return if busy:get() then nil else 1
		end, size = "xs" },
		ui.row {
			gap = "$horizon.space.8",
			horizon.HzProgressRing { id = "ring", value = done, total = 60, label = "Upload" },
			horizon.HzProgressRing { id = "ring-small", value = 64, size = 16, stroke = 2, tone = "warning", center = false },
			horizon.HzProgressRing { id = "ring-busy", value = function()
				return if busy:get() then nil else 1
			end, label = "Sync", tone = "ai" },
		},
		horizon.HzStat { id = "stat", label = "Tokens today", value = "184,203", delta = 8.1, spark = { 1, 3, 2, 5 } },
		horizon.HzSparkline { id = "spark", data = series, label = "Requests" },
		horizon.HzSparkline { id = "spark-fill", data = { 3, 1, 2 }, width = "fill", tone = "ai", label = false },
		ui.row {
			items = "baseline",
			ui.text { id = "streamed", "Hello", font = "$horizon.font.sans", text_size = "$horizon.text.md.size", line_height = "$horizon.text.md.line" },
			horizon.HzCaret { id = "caret" },
			horizon.HzCaret { id = "caret-idle", idle = true },
		},
	},
	ui.row {
		gap = "$horizon.space.8",
		items = "center",
		horizon.HzBadge { id = "badge-md", text = "Beta" },
		horizon.HzBadge { id = "badge-sm", text = "New", size = "sm", tone = "danger", variant = "solid", icon = "error" },
		horizon.HzBadge { id = "badge-outline", text = "Draft", tone = "neutral", variant = "outline" },
		horizon.HzBadge { id = "badge-ai", text = "AI", tone = "ai", variant = "solid", icon = "sparkles" },
	},
	ui.row {
		gap = "$horizon.space.8",
		items = "center",
		horizon.HzAvatar { id = "avatar-16", name = "Ada Lovelace", size = 16 },
		horizon.HzAvatar { id = "avatar-32", name = "Grace Hopper", size = 32, status = "online" },
		horizon.HzAvatar { id = "avatar-bot", name = "Claude", bot = true },
		horizon.HzAvatarStack {
			id = "stack",
			people = {
				{ name = "Ada Lovelace" },
				{ name = "Grace Hopper" },
				{ name = "Alan Turing" },
				{ name = "Edsger Dijkstra" },
				{ name = "Barbara Liskov" },
			},
		},
	},
	ui.row {
		gap = "$horizon.space.8",
		items = "center",
		horizon.HzFileIcon { id = "icon-kotlin", kind = "kotlin" },
		horizon.HzFileIcon { id = "icon-folder", kind = "folder", size = 14 },
		horizon.HzFileIcon { id = "icon-file", kind = horizon.HzFileIcon.kind_from_name("notes.txt") },
	},
	-- What the helpers compute, for the test to read.
	ui.text {
		id = "computed",
		literal = true,
		(function(): string
			local kind = horizon.HzFileIcon.kind_from_name
			local initials = require("@horizon/avatar").initials
			local out = {}
			for _, name in { "src/App.tsx", "Main.kt", "Dockerfile", "Cargo.lock", "package-lock.json", ".gitignore", ".env.local", "README", "notes." } do
				table.insert(out, kind(name))
			end
			for _, name in { "Ada Lovelace", "payments-service", "claude", "Jean Paul Sartre" } do
				table.insert(out, initials(name))
			end
			return table.concat(out, " ")
		end)(),
	},
	ui.text { id = "removed", function()
		return `removed {removed:get()} opened {opened:get()}`
	end },
}
