# Changelog

## 0.4.5 — 2026-12-09

### Added

- `horizon.openui`: OpenUI Lang 1.0 messages drawn with HorizonUI (horizon/openui/API.md, docs/OpenUI.md). A Luau port
  of horizon-gpui's `horizon-openui` (from `@openuidev/lang-core` 1.3.0): the streaming parser, evaluator, state,
  validation rules, queries and mutations through the app's `tools`, edit merge. `openui.session { on_action,
  on_errors, on_state, tools, id }` takes the reply as it streams (`session:update(text, streaming)`);
  `HzOpenUISurface` draws it with the A2UI renderers (the same views; components inside list items draw). A session
  with an `id` keeps the user's edits across reloads. `openui.library()` is HorizonUI's library (horizon-ui
  `openui/library.json`, generated into `horizon/openui/library_spec.luau`).
- Conformance: `tests/openui.test.luau` runs OpenUI's spec 1.0 cases (59 programs, 12 interaction cases) and
  HorizonUI's 36 fixtures, whole and streamed, from horizon-ui's `openui/` (`tools/openui_suites.py`, `--check`): all
  pass. HorizonUI's three runtime fixes (thesysdev/openui #1880, #1881, #1883) have tests.
- `tests/openui_stream.test.luau`: the largest fixture streamed one token per chunk; a chunk's parse must take less
  than a 60 Hz frame (it takes 0.15 ms median, 0.44 ms worst).
- Gallery: `openui-<fixture>` for HorizonUI's nine fixtures and `openui-streamed`; web references from horizon-ui's
  `HorizonOpenUIRenderer` (`tools/references/openui.tsx`).

### Changed

- A2UI Row: a row none of whose children has a weight lays out as the web's, a single-line field 190 wide (24 more
  with a leading icon, 28 with the clear button), as horizon-native and horizon-gpui do. Weighted rows are unchanged,
  and so are the A2UI fixture shots.

## 0.4.4 — 2026-12-07

### Added

- HzQuestion `more_text`, `more_placeholder` and `submit_label` (horizon-ui `Question` `moreText`,
  `morePlaceholder`, and `submitLabel` from horizon-ui 0.4.14): picking Tell me more opens a field under its row
  for what the user wants explained (placeholder "What should the agent explain?"), and Send reads "Ask" while Tell
  me more is the pick; otherwise it reads `submit_label` (default "Send answer"). Without them a question draws as
  before. The gallery story `question-tell-me-more` (horizon-ui's `TellMeMore`).
- A2UI Question: `moreText` (two-way, written back before `onSubmit` fires), `morePlaceholder` and `submitLabel`;
  the HorizonUI catalog copy has all three. `submitLabel` is added here ahead of horizon-ui's catalog.json
  (horizon-ui 0.4.14); regenerate `horizon/a2ui/catalogs.luau` from it then.

## 0.4.3 — 2026-12-06

### Added

- Scale: the UI size, `"small" | "regular" | "large"` (web `HorizonProvider` `scale`, after macOS's control sizes):
  `HzTheme.setup { scale }`, `HzTheme.scale(s)` at run time (shared state `horizon.scale`), `HzTheme { scale, … }` for
  a subtree (the nearest wins, popups included; with or without `theme`), `HzA2uiSurface { scale }`. Regular is
  unchanged. Small and large take the web's control and row heights per density, radii, tray padding and type steps,
  and scale every other padding, gap, icon and component height ×0.875 / ×1.125 (`tokens.scales`, generated;
  `tokens.declare_scale`). `horizon.tray_pad` (web `inset.tray-pad`) pads HzMenu, HzSelect, HzCombobox and HzTagInput
  lists, the command palette, HzActionBar and HzTray `md`. `control.metric(name)` reads a metric at the nearest
  scale (`control.points` goes through it). The gallery has a Size picker; the shots harness takes `HZ_SHOTS_SIZE`.

### Changed

- `horizon.size_compact.row` is 24 (was 22), as the web's compact row now is (regenerated).
- tools/generate.py reads the web's current DataGrid, SplitPane, Tabs, Question and StatusPill markup (their hit
  areas): the tokens it draws are the same.

## 0.4.2 — 2026-12-05

### Added

- Glass, a prototype (off by default): `HzTheme.setup { glass = true }` or `HzTheme.glass(on)` frosts the floating
  panels (menus, dropdowns, context menus and submenus, select, combobox and tag-input lists, popovers, tooltips,
  hover cards, the model picker) and dialogs, sheets and the command palette: translucent fills
  (`horizon.glass.*`, generated: popups' solid fill at 50% dark, 60% light over AppKit's material, measured; dialogs',
  sheets' and the palette's at 80% and 84%; fg and fg_muted asserted at 4.5:1 or more over a busy backdrop, through
  the material for popups) over zgx's blur (AppKit's material behind popups on macOS, `backdrop_blur` of
  `horizon.blur.panel` elsewhere). Solid under Reduce transparency. `hzDepth.glass(props, solid, fill)`,
  `hzDepth.glass_fill`, `hzDepth.glass_on()`. Tunable at run time: `HzTheme.glass_alpha { popup, window, blur }`
  (shared states `horizon.glass.alpha_popup`, `.alpha_window`, `.blur`; `false` is the generated value), open panels
  following; `hzDepth.glass_alpha(group)`, `hzDepth.glass_blur()`.
- Window glass, a prototype (off by default): `HzTheme.setup { window_glass = true }` or `HzTheme.window_glass(on)`,
  for a window with zgx's glass behind it: HzAppFrame's canvas and panels, HzSidebar and a standalone HzDockPanel go
  translucent (`horizon.glass.canvas`, `.pane`, the editor area `.editor`, solid by default), HzChatThread,
  HzTerminal and HzProblemsList paint nothing of their own (`hzDepth.pane_clear`); contrast modelled over AppKit's
  HUD window material, measured. `HzTheme.glass_alpha` takes `pane` and `editor`. The glass blur's default is 6 (20
  smeared a light window to white); a popover's panel blurs only while it is open.
- `samples/ide`: Settings ▸ Appearance ▸ Glass panels (on by default in the sample), a glass window
  (zgx.json `"glass": true`, window glass on), and the glass controls (⌥⌘G): live sliders for the popups', dialogs',
  panes' and editor's translucency and the blur, muted text's contrast, Copy values for tools/generate.py.

## 0.4.1 — 2026-12-05

### Added

- `samples/ide`: the IDE from horizonui.dev's hero as a zgx app (tree, editable tabs, panels, a scripted Apollo
  streaming A2UI surfaces and answering their actions, Review changes, ⌘K, settings, themes), with its tests and an
  idle check (`harness/tests/ide_sample.rs`).
- HzDockPanel `scrolls = false`: a body its children fill (a chat thread, a terminal), where the scrolling body left
  them as tall as their content.
- HzTerminal `follow`: keeps the newest output in view while at the bottom.
- HzEditorTabs `on_reorder(from, to)`: tabs drag to a new place (zgx's `ui.each` `reorder`).
- HzSheet `width` (the web's), for left and right sheets.
- `hzDepth.panel(kind, props)`: a material for the panel zgx anchors (`ui.popover`'s own props); `HzMenu.popover`,
  and `panel = true` on HzMenu, HzSelect.List and HzCombobox.List for a tray built in such a panel.

### Fixed

- A2UI: a basic TextField or ChoicePicker inside a HorizonUI FormField lost the form field's label (its accessible
  name), validation and `required`: its own field context replaced the form field's.
- Menus, select lists and suggestion lists (HzDropdownMenu, hzContextMenu, submenus, HzSplitButton, HzRunControl,
  HzSelect, HzCombobox, HzTagInput) showed square dark corners and a dark band in the running app: zgx shows the
  panel in an OS window of its own, and the library drew the tray inside a clear panel, so the window's corners held
  the tray's shadow, cut at the window's edge, and its first frame lacked the tray's fill. zgx's panel now wears the
  tray itself (docs/Gaps.md, "A tray in a popup window is flat"); the headless shots, drawing panels in the window,
  never showed it.
- HzMenu radio rows drew no dot (`bg = "currentColor"` paints nothing in zgx), so HzRunControl's menu didn't mark
  the current configuration.

### Changed

- A2UI DateTimeInput shows the locale's short date and time as Chromium's input does (`24.12.2026`,
  `12/24/2026, 02:30 PM`; was ISO), reads that form or ISO back and writes ISO (`horizon/a2ui/locale.luau`). The
  locale is the shared `horizon.a2ui.locale` (the host sets it, to the system's locale in an app), else the app's
  `ui.locale`, else en-US. The harness and tools/render-references.mjs pin de-DE.

## 0.4.0 — 2026-12-03

An A2UI 1.0 renderer: agents draw HorizonUI surfaces in zgx. One export more, 146 in all (`HzA2uiSurface`, and the
`a2ui` namespace beside the helpers), for zgx at `b9e744d`. What it covers, the Apollo glue and its parity with the
web renderer: [docs/A2UI.md](docs/A2UI.md).

### Added

- A2UI 1.0 renderer (`horizon/a2ui/`, API in `horizon/a2ui/API.md`): sessions (`a2ui.session`), the protocol core
  ported from horizon-gpui's `horizon-a2ui` (messages, validation, data model, bindings, `@call` functions, the
  restricted regex, checks, actions, agent calls), `HzA2uiSurface` and a renderer registry. Conformance: 478 cases
  pass, 21 skipped with reasons, none fail (`tests/a2ui.test.luau`).
- Renderers for all 67 components of the HorizonUI catalog: the Basic Catalog's 18 and HorizonUI's 49 (controls,
  display, structure, agents: `render/horizon/`), following horizon-ui's web renderer (`packages/a2ui/src/views.tsx`):
  its prop mapping and defaults, two-way values written back before an action fires, item metadata (`itemId`,
  `nodeId`, `rowId`, `findingId`, `fileIndex`/`hunkId`/`decision`, `text`).
- Reloads keep the user's edits: a session with an `id` journals its data model writes and agent calls in `ui.state`
  and replays them in place after a reload, sending nothing again; `session:caught_up()` ends a replay.
- Stories with web references (`@horizonloop/a2ui` drawing the same streams): `a2ui-basic-catalog-all`,
  `a2ui-contact-form` and HorizonUI's seven fixtures (`a2ui-approval-card`, `a2ui-run-summary`, `a2ui-settings-form`,
  `a2ui-diff-review`, `a2ui-blueprint`, `a2ui-question`, `a2ui-review-finding`) at the web parity page's width (760,
  24 padding), each beside horizon-gpui's `A2UI/*` story in the sheets.
- `HzSegmented`: `disabled`, for the control (a value, state or function) and per option: dimmed, unfocusable, no
  choice (web ToggleGroup).
- `HzSelect`, `HzTagInput`: `required` (default the enclosing HzFormField's): drawn nothing, as the web's
  `aria-required`; the accessible description says "Required" (`well.required`).
- `HzNumberField`: `mono` (the number in the mono face, as HzField's).
- `HzIconButton`: `icon` is optional; without one the square draws empty (the web's IconButton without a glyph), so
  an A2UI IconButton naming an icon the set lacks draws no stand-in circle.
- `a2ui.json`: `J.orders`, `J.pointer_key` and `J.from_plain(t, null, orders)`; snapshot nodes carry `orders` and
  renderers get `ctx:json(name)`, so ToolRun lists its `args` in the order the agent sent them (nested objects too).
- `HzCodeBlock`: `on_insert`, `on_apply` and `applied` (the web CodeBlock's buttons).
- `HzField { secure = true }` (password fields); icons for the Basic Catalog's names (`home`, `mail`, `calendar`…).

### Changed

- `HzPermissionPrompt` without a `description` keeps its row 0 tall (the web's empty `div`), where it drew an empty
  text line.
- `horizon/icons.luau` holds the whole HorizonUI icon set an A2UI `icon` prop may name (201 icons, 52 more); the
  A2UI name table maps web `File` to `filePlain` (Lucide file), as the web draws it.
- The harness mounts stories in a 1200×1200 window (was 900 tall), so stories up to 1030 tall shoot whole.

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
