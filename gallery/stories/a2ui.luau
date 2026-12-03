-- A2UI surfaces drawn by horizon/a2ui's renderer (HzA2uiSurface): the
-- Basic Catalog's components in horizon-native's basic-catalog-all and
-- HorizonUI's seven fixtures (horizon-ui a2ui/fixtures), framed as
-- horizon-ui's A2UI preview page frames a fixture (a 760 column, 24 padding,
-- on the canvas), and the specification's contact form, framed as
-- horizon-gpui's kitchensink frames it (560 wide, 16 padding). Web
-- references: tools/references/a2ui.tsx (horizon-ui's `HorizonA2UISurface`
-- drawing the same streams).

local horizon = require("@horizon")
local a2ui = horizon.a2ui
local streams = require("@self/a2ui_streams")

local function surface(stream: string, id: string, pad: string): Node
	local session = a2ui.session {}
	session:process(streams[stream])
	return ui.column {
		w_full = true,
		p = pad,
		a2ui.HzA2uiSurface { session = session, surface = id, w_full = true },
	}
end

local stories = {
	{
		id = "a2ui-basic-catalog-all",
		component = "HzA2uiSurface",
		w = 760,
		h = 900,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return surface("basic-catalog-all", "basic-catalog-all", "$horizon.space.24")
		end,
	},
	{
		id = "a2ui-contact-form",
		component = "HzA2uiSurface",
		w = 560,
		h = 720,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return surface("contact-form", "contact_form_1", "$horizon.space.16")
		end,
	},
}

-- HorizonUI's fixtures: stream (file stem), surface id, the story's height
-- (the web page's content and its 24 bottom padding).
local FIXTURES = {
	{ stream = "approval-card", surface = "approval", h = 410 },
	{ stream = "run-summary", surface = "run", h = 920 },
	{ stream = "settings-form", surface = "settings", h = 640 },
	{ stream = "diff-review", surface = "review", h = 630 },
	{ stream = "blueprint", surface = "architecture", h = 610 },
	{ stream = "question", surface = "retry-policy", h = 720 },
	{ stream = "review-finding", surface = "review-212", h = 1030 },
}

for _, f in FIXTURES do
	table.insert(stories, {
		id = `a2ui-{f.stream}`,
		component = "HzA2uiSurface",
		w = 760,
		h = f.h,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return surface(f.stream, f.surface, "$horizon.space.24")
		end,
	})
end

return stories
