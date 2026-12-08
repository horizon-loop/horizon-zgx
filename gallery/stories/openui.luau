-- OpenUI Lang messages drawn by horizon/openui (HzOpenUISurface, with the A2UI
-- renderers): HorizonUI's nine fixtures as OpenUI Lang programs (horizon-ui
-- openui/fixtures/program, the A2UI stories' streams rewritten), framed as
-- their A2UI stories are (gallery/stories/a2ui.luau: a 760 column, 24
-- padding, on the canvas; the contact form 560 wide, 16 padding), and one
-- message mid-stream. Web references: tools/references/openui.tsx
-- (horizon-ui's `HorizonOpenUIRenderer` drawing the same programs).

local horizon = require("@horizon")
local openui = horizon.openui
local fixtures = require("@self/openui_programs")

local function surface(program: string, pad: string): Node
	local session = openui.session {}
	session:update(program, false)
	return ui.column {
		w_full = true,
		p = pad,
		openui.HzOpenUISurface { session = session, w_full = true },
	}
end

-- The fixtures: A2UI fixture stem, the story's width, height and padding
-- (the A2UI story's frame).
local FIXTURES = {
	{ stem = "basic-catalog-all", w = 760, h = 900 },
	{ stem = "contact-form", w = 560, h = 720, pad = "$horizon.space.16" },
	{ stem = "approval-card", w = 760, h = 410 },
	{ stem = "run-summary", w = 760, h = 920 },
	{ stem = "settings-form", w = 760, h = 640 },
	{ stem = "diff-review", w = 760, h = 630 },
	{ stem = "blueprint", w = 760, h = 610 },
	{ stem = "question", w = 760, h = 720 },
	{ stem = "review-finding", w = 760, h = 1030 },
}

local stories = {}

for _, f in FIXTURES do
	table.insert(stories, {
		id = `openui-{f.stem}`,
		component = "HzOpenUISurface",
		w = f.w,
		h = f.h,
		bg = "$horizon.color.canvas",
		build = function(): Node
			return surface(fixtures.programs[f.stem], f.pad or "$horizon.space.24")
		end,
	})
end

-- The settings form mid-stream: its first half of lines arrived, the stream
-- still open (what has arrived draws; the rest is not there yet).
table.insert(stories, {
	id = "openui-streamed",
	component = "HzOpenUISurface",
	w = 760,
	h = 640,
	bg = "$horizon.color.canvas",
	build = function(): Node
		local session = openui.session {}
		local half = #fixtures.streamed // 2
		for i = 1, half do
			session:append(fixtures.streamed[i])
		end
		return ui.column {
			w_full = true,
			p = "$horizon.space.24",
			openui.HzOpenUISurface { session = session, w_full = true },
		}
	end,
})

return stories
