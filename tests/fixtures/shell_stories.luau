-- The shell's gallery stories (ZgxShell's own), each in its box in the dark
-- theme, for tests/shell.test.luau to mount without the rest of the gallery.

local horizon = require("@horizon")
horizon.HzTheme.setup()

local modules = {
	require("../../gallery/stories/app_frame"),
	require("../../gallery/stories/title_bar"),
	require("../../gallery/stories/run_control"),
	require("../../gallery/stories/dock"),
	require("../../gallery/stories/groove"),
	require("../../gallery/stories/split_pane"),
	require("../../gallery/stories/editor_tabs"),
	require("../../gallery/stories/path_bar"),
	require("../../gallery/stories/status_bar"),
}

local boxes = {}
for _, stories in modules do
	for _, story in stories do
		table.insert(boxes, ui.column {
			id = story.id,
			w = story.w,
			h = story.h,
			bg = story.bg,
			story.build(),
		})
	end
end

return ui.scroll {
	w_full = true,
	h_full = true,
	ui.column { gap = "$horizon.space.8", table.unpack(boxes) },
}
