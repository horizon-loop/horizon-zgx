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
	-- Display (ZgxDisplay).
	require("@self/badge"),
	require("@self/avatar"),
	require("@self/file_icon"),
	require("@self/status_pill"),
	require("@self/resource_chip"),
	require("@self/attachment_chip"),
	require("@self/progress_bar"),
	require("@self/stat"),
	require("@self/delta_pill"),
	require("@self/sparkline"),
	require("@self/caret"),
	-- end Display
	-- Navigation (ZgxNavigation.NavBars).
	require("@self/tray"),
	require("@self/toolbar"),
	require("@self/sidebar"),
	-- Navigation (ZgxNavigation.NavTabs).
	require("@self/tabs"),
	require("@self/breadcrumbs"),
	-- end Navigation (NavTabs)
	-- Shell (ZgxShell).
	require("@self/app_frame"),
	require("@self/title_bar"),
	require("@self/run_control"),
	require("@self/dock"),
	require("@self/groove"),
	require("@self/split_pane"),
	require("@self/editor_tabs"),
	require("@self/path_bar"),
	require("@self/status_bar"),
	require("@self/code_editor"),
	require("@self/terminal"),
	require("@self/problems_list"),
	require("@self/settings_layout"),
	-- end Shell
	-- Navigation (ZgxNavigation.NavSteps).
	require("@self/accordion"),
	require("@self/stepper"),
	require("@self/progress_steps"),
	require("@self/empty_state"),
	-- end Navigation (NavSteps)
	-- Navigation (ZgxNavigation.NavLists).
	require("@self/tree"),
	require("@self/track_list"),
	require("@self/session_list"),
	-- end Navigation (NavLists)
	-- Agent components.
	-- Agent: Review (ZgxBig.ZgxReview).
	require("@self/diff_review"),
	require("@self/workflow_graph"),
	require("@self/insight_carousel"),
	-- end Agent: Review
	-- Agent: cards (ZgxBig).
	require("@self/question"),
	require("@self/decision_card"),
	require("@self/review_finding"),
	-- end Agent: cards
	-- Agent: Blueprint (ZgxBig.ZgxBlueprint).
	require("@self/blueprint"),
	-- end Agent: Blueprint
	-- Agent: chat and agent state (ZgxAgent).
	require("@self/chat_thread"),
	require("@self/chat_message"),
	require("@self/markdown"),
	require("@self/streamed_answer"),
	require("@self/thought_trace"),
	require("@self/tool_run"),
	require("@self/permission_prompt"),
	require("@self/agent_status"),
	require("@self/context_meter"),
	require("@self/token_usage"),
	require("@self/plan_checklist"),
	-- end Agent: chat and agent state
	-- end Agent components
	-- Inputs (ZgxInputs).
	require("@self/checkbox"),
	require("@self/radio_group"),
	require("@self/slider"),
	require("@self/search_field"),
	require("@self/text_area"),
	require("@self/number_field"),
	require("@self/tag_input"),
	require("@self/form_field"),
	require("@self/file_drop"),
	require("@self/parameter_panel"),
	require("@self/link"),
	-- end Inputs
	-- Web inputs (ZgxWebInputs).
	require("@self/combobox"),
	require("@self/inline_edit"),
	require("@self/inline_suggestion"),
	require("@self/shortcut_input"),
	require("@self/color_swatch_picker"),
	require("@self/pagination"),
	require("@self/counter"),
	-- end Web inputs
	-- Overlays (ZgxOverlays).
	require("@self/kbd"),
	require("@self/key"),
	require("@self/spinner"),
	require("@self/tooltip"),
	require("@self/popover"),
	require("@self/dialog"),
	require("@self/menu"),
	require("@self/command_palette"),
	require("@self/model_picker"),
	require("@self/select"),
	require("@self/split_button"),
	require("@self/button_group"),
	-- end Overlays
	-- Feedback/Data (ZgxFeedbackData).
	require("@self/feedback_data"),
	-- end Feedback/Data
	-- Web overlays (ZgxWebOverlays).
	require("@self/confirm_popover"),
	require("@self/hover_card"),
	require("@self/selection_toolbar"),
	require("@self/context_tray"),
	require("@self/collapsible"),
	require("@self/loader"),
	require("@self/skeleton"),
	-- end Web overlays
	-- Web data (ZgxWebData).
	require("@self/change_table"),
	require("@self/filtered_table"),
	require("@self/minimap"),
	require("@self/agent_live_view"),
	require("@self/stack"),
	require("@self/divider"),
	require("@self/scroll_area"),
	-- end Web data
	-- A2UI (ZgxA2uiCore): surfaces drawn by horizon/a2ui's renderer.
	require("@self/a2ui"),
	-- end A2UI
	-- OpenUI (ZgxOpenUI): OpenUI Lang messages drawn by horizon/openui with the A2UI renderers.
	require("@self/openui"),
	-- end OpenUI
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
