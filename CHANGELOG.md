# Changelog

## Unreleased

### Added

- A2UI 1.0 renderer (`horizon/a2ui/`, API in `horizon/a2ui/API.md`): sessions (`a2ui.session`), the protocol core
  ported from horizon-gpui's `horizon-a2ui` (messages, validation, data model, bindings, `@call` functions, the
  restricted regex, checks, actions, agent calls), `HzA2uiSurface`, a renderer registry, and the Basic Catalog's 18
  components on horizon-zgx components. Conformance: 478 cases pass, 21 skipped with reasons
  (`tests/a2ui.test.luau`); stories `a2ui-basic-catalog-all` and `a2ui-contact-form` with web references.
- `HzField { secure = true }` (password fields); icons for the Basic Catalog's names (`home`, `mail`, `calendar`…).

## 0.3.0 — 2026-12-03

22 exports more, 145 in all: the web library's components with no HorizonDesktop counterpart, for zgx at
`b9e744d`.

### Added

- Inputs: `HzCombobox`, `HzInlineEdit`, `HzInlineSuggestion`, `HzShortcutInput`, `HzColorSwatchPicker`,
  `HzPagination`, `HzCounter`.
- Overlays, disclosure and busy states: `HzConfirmPopover`, `HzHoverCard`, `HzSelectionToolbar`, `HzContextTray`,
  `HzCollapsible`, `HzLoader`, `HzSkeleton`.
- Data and layout: `HzChangeTable`, `HzFilteredTable`, `HzMinimap`, `HzAgentLiveView`, `HzStack`, `HzInline`,
  `HzDivider`, `HzScrollArea`.
- `HzBadge`: `leading`, a node in the icon's place (the web Badge's children before the text, as the live view's
  LIVE dot).
- `HzTooltip.card(node, { side?, align?, offset?, delay? })`: `align` (default centred), `offset` (default 6) and
  `delay` (ms, default the tooltip's); `HzHoverCard` is the finished card.
- A story, web reference and test for every new component. `Portal` and `VisuallyHidden` have no component (README).

### Changed

- `HzCounter` replaces the three copies of the count bubble: `HzTabs`' counts, `HzDockBar`'s badges and
  `HzProblemsList`'s counts draw through `HzCounter.render` (`count_bubble.luau` is gone).
- The disclosure behind `HzErrorCard` (`link`) and `HzPropertyGrid` (`caps`) gains the web Collapsible's `default`
  variant (a settings-row header), `meta` text at the header's end and `region`, whose space eases open and shut
  (`horizon.duration.3`, nothing moving on mount, reload or under reduced motion); `HzCollapsible` draws through it.
- Every web reference re-rendered in one run, so `docs/reference/manifest.json` lists every story.

## 0.2.0 — 2026-12-03

101 exports more, 122 in all: HorizonDesktop's Shell, Navigation, Display, Feedback and data, Agent,
Inputs and Overlays families, for zgx at `b9e744d`.

### Added

- Display: `HzBadge`, `HzAvatar`, `HzAvatarStack`, `HzFileIcon`, `HzStatusPill`, `HzResourceChip`, `HzAttachmentChip`, `HzProgressBar`, `HzProgressRing`, `HzStat`, `HzDeltaPill`, `HzSparkline`, `HzCaret`.
- Navigation: `HzTray`, `HzToolbar`, `HzToolbarSeparator`, `HzToolbarSearch`, `HzSidebar`, `HzTabs`, `HzTabPanel`, `HzBreadcrumbs`, `HzAccordion`, `HzStepper`, `HzProgressSteps`, `HzEmptyState`, `HzTree`, `HzTrackList`, `HzSessionList`.
- Shell: `HzAppFrame`, `HzTitleBar`, `HzRunControl`, `HzSplitPane`, `HzDockBar`, `HzDockPanel`, `HzEditorTabs`, `HzPathBar`, `HzStatusBar`, `HzStatusBarItem`, `HzGroove`, `HzCodeEditor`, `HzTerminal`, `HzProblemsList`, `HzSettingsLayout`.
- Feedback and data: `HzBanner`, `HzInlineAlert`, `HzErrorCard`, `HzPropertyGrid`, `HzTimeline`, `HzStatusDot`, `HzDataGrid`, `HzResourceTable`.
- Agent: `HzChatThread`, `HzChatMessage`, `HzMarkdown`, `HzStreamedAnswer`, `HzThoughtTrace`, `HzToolRun`, `HzToolRunGroup`, `HzPermissionPrompt`, `HzAgentStatus`, `HzContextMeter`, `HzTokenUsage`, `HzPlanChecklist`, `HzQuestion`, `HzDecisionCard`, `HzReviewFinding`, `HzThreadMessages`, `HzReplyField`, `HzBlueprint`, `HzDiffReview`, `HzWorkflowGraph`, `HzInsightCarousel`.
- Inputs: `HzCheckbox`, `HzRadioGroup`, `HzSlider`, `HzSearchField`, `HzTextArea`, `HzNumberField`, `HzTagInput`, `HzFormField`, `HzFileDrop`, `HzParameterPanel`, `HzLink`.
- Overlays: `HzKbd`, `HzKey`, `HzSpinner`, `HzLiveDot`, `HzTooltip`, `HzPopover`, `HzDialog`, `HzMenu`, `HzDropdownMenu`, `hzDropdownMenu`, `hzContextMenu`, `HzCommandPalette`, `HzFuzzy`, `HzModelPicker`, `HzSelect`, `HzSplitButton`, `HzButtonGroup`, `HzToggleButton`.
- `HzButton`: `tall` and `px` (the agent cards' narrow buttons), `label` and `id`.
- `HzField`: `validation` (a 2-point ring, or its `HzFormField`'s), `clearable` with `on_clear`, `mono`, `trailing`
  and `empty_trailing`.
- `horizon.font.metrics.*` (generated from the fonts) and `control.text` / `control.rich`, which set every library
  text on Chromium's baseline: Blink rounds ascent and descent to whole pixels and floors the half-leading, zgx
  centres the exact metrics, up to a point apart (docs/Gaps.md, Type). `caret.top` uses the same rounding.
- A story, web reference and test for every new component; shots are taken with reduced motion, as the references
  are, so nothing loops in them.

### Changed

- **Every web reference changed:** the references were drawn without HorizonProvider's `hz-root` class, so most of
  their text was the system font rather than Inter. They now render inside `hz-root` (Inter, antialiased), which
  is what took most stories under the bar (docs/Fidelity.md).
- The harness turns macOS font smoothing off for its own process (`AppleFontSmoothing = 0`, never written to disk),
  as the web's `-webkit-font-smoothing: antialiased` does; an app on macOS still draws heavier text (docs/Gaps.md).
- Parts that must keep their content set `shrink = 0` (zgx squeezes flex children below their content where CSS
  doesn't): `HzToolRun`'s open header, `HzPermissionPrompt`'s card.

## 0.1.0 — 2026-12-02

The first release: HorizonUI's 20 components for zgx at `b9e744d`, as a Luau library to vendor into an app's
`ui/horizon/`.

### Added

- `HzTheme` (Horizon's dark and light themes, desktop-scale tokens generated from horizon-ui) and `hzDepth` (the
  soft-depth materials: keycap, tray, well, groove, raised, sunken, card, popover, dialog).
- Controls: `HzButton`, `HzIconButton`, `HzSegmented`, `HzChip`, `HzTag`, `HzSwitch`, `HzField`.
- Structure: `HzListGroup` and `HzRow`, `HzCard`, `HzSectionLabel`, `HzLargeTitle`, `HzNavBar`, `HzTabBar`.
- Composite: `HzSheet`, `HzToast` (with a keyed stack), `HzComposer`, `HzActionBar`, `HzCodeBlock` (syntax colours
  and native diff lines; long lines scroll sideways).
- Horizon's icons, generated from horizon-ui's lucide-react.
- Inter and JetBrains Mono by default, or Geist with `HzTheme.setup { fonts = "geist" }`; the host loads the fonts.
- A gallery of every story in both themes, Luau behaviour tests, and a headless harness: rule tests (no design-lint
  finding, nothing running at rest, a reload that moves and fetches nothing, no typed-in colour or size) and
  screenshots scored against the web references (docs/Fidelity.md; what zgx draws differently in docs/Gaps.md).
- CI on macOS (Metal) and Linux (llvmpipe), and releases from tags.
