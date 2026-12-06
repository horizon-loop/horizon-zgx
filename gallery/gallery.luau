-- horizon-zgx's gallery: every story in Horizon's dark and light themes,
-- side by side. Run it with `zgx run gallery/gallery.luau` (gallery/zgx.json
-- lends it the library as the `horizon` package).
--
-- The screenshot harness (harness/) shows one story alone: it sets the
-- shared `horizon.gallery.story` to the story's id and
-- `horizon.gallery.theme` to `dark` or `light`, and crops to `#story`. The
-- gallery lists the story ids in `horizon.gallery.stories` for it. The UI
-- size (`HzTheme.scale`) is `horizon.gallery.scale` (`small`, `regular`,
-- `large`), which the harness sets too; the full gallery has a picker.

ui.theme.strict("error")
local horizon = require("@horizon")
local stories = require("./stories")

local SCALES = { "small", "regular", "large" }
local gallery_scale = ui.shared("horizon.gallery.scale", "regular")
horizon.HzTheme.setup { wear = true, scale = gallery_scale:peek() }

local HzTheme = horizon.HzTheme

local ids = {}
for _, story in stories do
	table.insert(ids, story.id)
end
ui.shared("horizon.gallery.stories", ids)
local only: string = ui.shared("horizon.gallery.story", ""):peek()
local only_theme: string = ui.shared("horizon.gallery.theme", "dark"):peek()

-- A story's box in one theme, at its size, on its background. Stories are
-- still specimens (native `hzStaticRendering`): what would loop (a spinner,
-- a live dot, a status pulse) rests (`horizon.static`).
local function boxed(story: stories.Story, theme: "dark" | "light", id: string?): Node
	return HzTheme {
		theme = theme,
		ui.column {
			id = id,
			w = story.w,
			h = story.h,
			bg = story.bg,
			provide = { ["horizon.static"] = true },
			story.build(),
		},
	}
end

if only ~= "" then
	for _, story in stories do
		if story.id == only then
			return ui.column {
				bg = "$horizon.color.canvas",
				boxed(story, if only_theme == "light" then "light" else "dark", "story"),
			}
		end
	end
	error(`gallery: no story "{only}"`)
end

-- Every story: its id and component, then dark and light side by side.
local function row(story: stories.Story): Node
	return ui.column {
		gap = "$horizon.space.8",
		ui.text {
			`{story.id} · {story.component}`,
			font = "$horizon.font.mono",
			text_size = "$horizon.text.xs.size",
			color = "$horizon.color.fg_subtle",
		},
		ui.row {
			gap = "$horizon.space.16",
			items = "start",
			boxed(story, "dark"),
			boxed(story, "light"),
		},
	}
end

-- The UI size picker: the whole gallery, popups included, at that size.
local scale_index = ui.state("horizon.gallery.scale_index", table.find(SCALES, gallery_scale:peek()) or 2)
ui.effect(function()
	local scale = SCALES[scale_index:get()]
	gallery_scale:set(scale)
	HzTheme.scale(scale)
end)

local rows = {
	ui.row {
		gap = "$horizon.space.8",
		items = "center",
		ui.text {
			"Size",
			font = "$horizon.font.sans",
			text_size = "$horizon.text.sm.size",
			color = "$horizon.color.fg_muted",
		},
		horizon.HzSegmented { options = { "Small", "Regular", "Large" }, selection = scale_index, label = "Size" },
	},
}
for _, story in stories do
	table.insert(rows, row(story))
end

return ui.scroll {
	w_full = true,
	h_full = true,
	bg = "$horizon.color.canvas",
	ui.column {
		p = "$horizon.space.24",
		gap = "$horizon.space.32",
		table.unpack(rows),
	},
}
