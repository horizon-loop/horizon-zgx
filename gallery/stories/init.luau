-- The gallery's stories, in order: one module per component, each returning
-- a list of stories. To add a component's, write `stories/<module>.luau`
-- and add one line below (CONTRACT.md).
--
-- A story is a fixed specimen at a fixed size, shown in both themes, which
-- the harness shoots (harness/tests/shots.rs) and tools/compare.py scores
-- against the web reference of the same id (tools/references/).

export type Story = {
	-- File stem of its pictures: `<id>-<theme>.png`; unique, kebab-case.
	id: string,
	-- The component(s) it shows, as named in CONTRACT.md.
	component: string,
	-- Its size in points (the web reference's CSS size).
	w: number,
	h: number,
	-- The colour token behind it (the web reference's background).
	bg: string,
	-- Builds the specimen (inside the story's box, in the story's theme).
	build: () -> Node,
}

local modules: { { Story } } = {
	require("@self/depth"),
	-- Controls.
	require("@self/button"),
	require("@self/icon_button"),
	require("@self/segmented"),
	require("@self/chip"),
	require("@self/tag"),
	require("@self/switch"),
	require("@self/field"),
	-- Structure.
	require("@self/list"),
	require("@self/card"),
	require("@self/section_label"),
	require("@self/large_title"),
	require("@self/nav_bar"),
	require("@self/tab_bar"),
	-- Composite.
	require("@self/sheet"),
	require("@self/toast"),
	require("@self/composer"),
	require("@self/action_bar"),
	require("@self/code_block"),
}

local list: { Story } = {}
local seen: { [string]: boolean } = {}
for _, stories in modules do
	for _, story in stories do
		assert(not seen[story.id], `two stories are named "{story.id}"`)
		seen[story.id] = true
		table.insert(list, story)
	end
end

return list
