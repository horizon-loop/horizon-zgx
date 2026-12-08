-- horizon-zgx: HorizonUI's components for zgx.
--
--   local horizon = require("@horizon")
--   horizon.HzTheme.setup()
--
-- Every module here requires its siblings with `@self/…`, so the library
-- works wherever it is put: required as `@horizon/…` (a `.luaurc` alias or a
-- host package) or as `@app/horizon/…`. Components are added below, one line
-- each, in the order of CONTRACT.md's list.

return {
	HzTheme = require("@self/theme"),
	hzDepth = require("@self/depth"),
	-- Controls (CONTRACT.md order).
	HzButton = require("@self/button"),
	HzIconButton = require("@self/icon_button"),
	HzSegmented = require("@self/segmented"),
	HzChip = require("@self/chip"),
	HzTag = require("@self/tag"),
	HzSwitch = require("@self/switch"),
	HzField = require("@self/field"),
	icons = require("@self/icons"),
	tone = require("@self/tone"),
	control = require("@self/control"),
	tokens = require("@self/tokens"),
	-- Structure (CONTRACT.md order).
	HzListGroup = require("@self/list").HzListGroup,
	HzRow = require("@self/list").HzRow,
	HzCard = require("@self/card"),
	HzSectionLabel = require("@self/section_label"),
	HzLargeTitle = require("@self/large_title"),
	HzNavBar = require("@self/nav_bar"),
	HzTabBar = require("@self/tab_bar"),
	-- Composite (CONTRACT.md order).
	HzSheet = require("@self/sheet"),
	HzToast = require("@self/toast"),
	HzComposer = require("@self/composer"),
	HzActionBar = require("@self/action_bar"),
	HzCodeBlock = require("@self/code_block"),
	-- Display (ZgxDisplay; CONTRACT.md order).
	HzBadge = require("@self/badge"),
	HzAvatar = require("@self/avatar").HzAvatar,
	HzAvatarStack = require("@self/avatar").HzAvatarStack,
	HzFileIcon = require("@self/file_icon"),
	HzStatusPill = require("@self/status_pill"),
	HzResourceChip = require("@self/resource_chip"),
	HzAttachmentChip = require("@self/attachment_chip"),
	HzProgressBar = require("@self/progress_bar"),
	HzProgressRing = require("@self/progress_bar").Ring,
	HzStat = require("@self/stat"),
	HzDeltaPill = require("@self/delta_pill"),
	HzSparkline = require("@self/sparkline"),
	HzCaret = require("@self/caret"),
	-- end Display
	-- Navigation (ZgxNavigation.NavBars): HzTray, HzToolbar, HzSidebar.
	HzTray = require("@self/tray"),
	HzToolbar = require("@self/toolbar").HzToolbar,
	HzToolbarSeparator = require("@self/toolbar").HzToolbarSeparator,
	HzToolbarSearch = require("@self/toolbar").HzToolbarSearch,
	HzSidebar = require("@self/sidebar"),
	-- end Navigation (NavBars)
	-- Navigation (ZgxNavigation.NavTabs): HzTabs, HzTabPanel, HzBreadcrumbs.
	HzTabs = require("@self/tabs").HzTabs,
	HzTabPanel = require("@self/tabs").HzTabPanel,
	HzBreadcrumbs = require("@self/breadcrumbs"),
	-- end Navigation (NavTabs)
	-- Shell (ZgxShell): HorizonDesktop Shell/ and HzGroove.
	HzAppFrame = require("@self/app_frame"),
	HzTitleBar = require("@self/title_bar"),
	HzRunControl = require("@self/run_control"),
	HzDockBar = require("@self/dock").HzDockBar,
	HzDockPanel = require("@self/dock").HzDockPanel,
	HzGroove = require("@self/groove"),
	HzSplitPane = require("@self/split_pane"),
	HzEditorTabs = require("@self/editor_tabs"),
	HzPathBar = require("@self/path_bar"),
	HzStatusBar = require("@self/status_bar"),
	HzStatusBarItem = require("@self/status_bar").Item,
	HzCodeEditor = require("@self/code_editor"),
	HzTerminal = require("@self/terminal"),
	HzProblemsList = require("@self/problems_list"),
	HzSettingsLayout = require("@self/settings_layout"),
	-- end Shell
	-- Navigation (ZgxNavigation.NavSteps): HzAccordion, HzStepper, HzProgressSteps, HzEmptyState.
	HzAccordion = require("@self/accordion"),
	HzStepper = require("@self/stepper"),
	HzProgressSteps = require("@self/progress_steps"),
	HzEmptyState = require("@self/empty_state"),
	-- end Navigation (NavSteps)
	-- Navigation (ZgxNavigation.NavLists): HzTree, HzTrackList, HzSessionList.
	HzTree = require("@self/tree"),
	HzTrackList = require("@self/track_list"),
	HzSessionList = require("@self/session_list"),
	-- end Navigation (NavLists)
	-- Feedback/Data (ZgxFeedbackData).
	HzBanner = require("@self/banner"),
	HzInlineAlert = require("@self/inline_alert"),
	HzErrorCard = require("@self/error_card"),
	HzPropertyGrid = require("@self/property_grid"),
	HzTimeline = require("@self/timeline"),
	HzStatusDot = require("@self/status_dot"),
	HzDataGrid = require("@self/data_grid"),
	HzResourceTable = require("@self/resource_table"),
	-- end Feedback/Data
	-- Agent components.
	-- Agent: Review (ZgxBig.ZgxReview).
	HzDiffReview = require("@self/diff_review"),
	HzWorkflowGraph = require("@self/workflow_graph"),
	HzInsightCarousel = require("@self/insight_carousel"),
	-- end Agent: Review
	-- Agent: cards (ZgxBig).
	HzQuestion = require("@self/question"),
	HzDecisionCard = require("@self/decision_card"),
	HzReviewFinding = require("@self/review_finding"),
	HzThreadMessages = require("@self/agent_thread").HzThreadMessages,
	HzReplyField = require("@self/agent_thread").HzReplyField,
	-- end Agent: cards
	-- Agent: Blueprint (ZgxBig.ZgxBlueprint).
	HzBlueprint = require("@self/blueprint"),
	-- end Agent: Blueprint
	-- Agent: chat and agent state (ZgxAgent).
	HzChatThread = require("@self/chat_thread"),
	HzChatMessage = require("@self/chat_message"),
	HzMarkdown = require("@self/markdown"),
	HzStreamedAnswer = require("@self/streamed_answer"),
	HzThoughtTrace = require("@self/thought_trace"),
	HzToolRun = require("@self/tool_run").HzToolRun,
	HzToolRunGroup = require("@self/tool_run").HzToolRunGroup,
	HzPermissionPrompt = require("@self/permission_prompt"),
	HzAgentStatus = require("@self/agent_status"),
	HzContextMeter = require("@self/context_meter"),
	HzTokenUsage = require("@self/token_usage"),
	HzPlanChecklist = require("@self/plan_checklist"),
	-- end Agent: chat and agent state
	-- end Agent components
	-- Inputs (ZgxInputs).
	HzCheckbox = require("@self/checkbox"),
	HzRadioGroup = require("@self/radio_group"),
	HzSlider = require("@self/slider"),
	HzSearchField = require("@self/search_field"),
	HzTextArea = require("@self/text_area"),
	HzNumberField = require("@self/number_field"),
	HzTagInput = require("@self/tag_input"),
	HzFormField = require("@self/form_field"),
	HzFileDrop = require("@self/file_drop"),
	HzParameterPanel = require("@self/parameter_panel"),
	HzLink = require("@self/link"),
	-- end Inputs
	-- Web inputs (ZgxWebInputs).
	HzCombobox = require("@self/combobox"),
	HzInlineEdit = require("@self/inline_edit"),
	HzInlineSuggestion = require("@self/inline_suggestion"),
	HzShortcutInput = require("@self/shortcut_input"),
	HzColorSwatchPicker = require("@self/color_swatch_picker"),
	HzPagination = require("@self/pagination"),
	HzCounter = require("@self/counter"),
	-- end Web inputs
	-- Overlays (ZgxOverlays).
	HzKbd = require("@self/kbd"),
	HzKey = require("@self/key"),
	HzSpinner = require("@self/spinner"),
	HzLiveDot = require("@self/live_dot"),
	HzTooltip = require("@self/tooltip"),
	HzPopover = require("@self/popover"),
	HzDialog = require("@self/dialog"),
	HzMenu = require("@self/menu"),
	HzDropdownMenu = require("@self/dropdown_menu"),
	hzDropdownMenu = require("@self/dropdown_menu").attach,
	hzContextMenu = require("@self/dropdown_menu").context,
	HzCommandPalette = require("@self/command_palette"),
	HzFuzzy = require("@self/fuzzy"),
	HzModelPicker = require("@self/model_picker"),
	HzSelect = require("@self/select"),
	HzSplitButton = require("@self/split_button"),
	HzButtonGroup = require("@self/button_group").HzButtonGroup,
	HzToggleButton = require("@self/button_group").HzToggleButton,
	-- end Overlays
	-- Web overlays (ZgxWebOverlays): web-only overlays, disclosure and busy states.
	HzConfirmPopover = require("@self/confirm_popover"),
	HzHoverCard = require("@self/hover_card"),
	HzSelectionToolbar = require("@self/selection_toolbar"),
	HzContextTray = require("@self/context_tray"),
	HzCollapsible = require("@self/collapsible"),
	HzLoader = require("@self/loader"),
	HzSkeleton = require("@self/skeleton"),
	-- end Web overlays
	-- Web data (ZgxWebData): data views, the minimap, the agent live view and the layout primitives.
	HzChangeTable = require("@self/change_table"),
	HzFilteredTable = require("@self/filtered_table"),
	HzMinimap = require("@self/minimap"),
	HzAgentLiveView = require("@self/agent_live_view"),
	HzStack = require("@self/stack").HzStack,
	HzInline = require("@self/stack").HzInline,
	HzDivider = require("@self/divider"),
	HzScrollArea = require("@self/scroll_area"),
	-- end Web data
	-- A2UI (ZgxA2uiCore): the A2UI 1.0 renderer (horizon/a2ui/API.md): sessions, the surface view, the
	-- component registry and the protocol core.
	HzA2uiSurface = require("@self/a2ui").HzA2uiSurface,
	a2ui = require("@self/a2ui"),
	-- end A2UI
	-- OpenUI (ZgxOpenUI): OpenUI Lang 1.0 (horizon/openui/API.md): sessions, the surface view and the
	-- parser and runtime, drawn with the A2UI renderers.
	HzOpenUISurface = require("@self/openui").HzOpenUISurface,
	openui = require("@self/openui"),
	-- end OpenUI
}
