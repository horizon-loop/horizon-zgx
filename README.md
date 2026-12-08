# horizon-zgx

[HorizonUI](https://horizonui.dev/) for [zgx](https://github.com/zeronsh/zgx), Zeron's Rust and Luau UI framework:
Horizon's components as a Luau library, with the same names and behaviour as
[horizon-native](https://github.com/horizon-loop/horizon-native)'s and Horizon's desktop look (the web's density,
soft-depth materials, Inter and JetBrains Mono). The siblings are
[horizon-ui](https://github.com/horizon-loop/horizon-ui) (React, the source of truth for tokens and looks),
horizon-native (Compose and SwiftUI) and [horizon-gpui](https://github.com/horizon-loop/horizon-gpui) (Rust on GPUI).

**zgx revisions checked:** `b9e744dddf5f05affba571f0c69aa579c34e1e3a` (b9e744d, the revision Zeron's app pins).

## Components

The 148 exports of v0.4.5 (`horizon/init.luau`), by family. Props, behaviour and counterparts are in
[CONTRACT.md](CONTRACT.md); what zgx draws differently is in [docs/Gaps.md](docs/Gaps.md), and how each story scores
against the web in [docs/Fidelity.md](docs/Fidelity.md). The library also exports its helpers: `icons`, `tone`,
`control`, `tokens`, `a2ui` and `openui` (below).

### Foundation

| Component | Module | Web counterpart |
| --- | --- | --- |
| `HzTheme` | `theme.luau` | the `--color-hz-*` themes, dark and light |
| `hzDepth` | `depth.luau` | `hz-key`, `hz-tray`, `hz-well`, `bg-hz-groove`, `shadow-hz-1…4` |

### Controls

| Component | Module | Web counterpart |
| --- | --- | --- |
| `HzButton` | `button.luau` | `Button` |
| `HzIconButton` | `icon_button.luau` | `IconButton` |
| `HzSegmented` | `segmented.luau` | `SegmentedControl` |
| `HzChip` | `chip.luau` | none (`ToggleButton`'s look) |
| `HzTag` | `tag.luau` | `Badge` (soft) |
| `HzSwitch` | `switch.luau` | `Switch` |
| `HzField` | `field.luau` | `TextField` |

### Structure

| Component | Module | Web counterpart |
| --- | --- | --- |
| `HzListGroup`, `HzRow` | `list.luau` | none (`TrackList`'s look) |
| `HzCard` | `card.luau` | `Card` |
| `HzSectionLabel` | `section_label.luau` | `hz-caps` labels |
| `HzLargeTitle` | `large_title.luau` | `text-hz-2xl` titles |
| `HzNavBar` | `nav_bar.luau` | none (`TitleBar`'s parts) |
| `HzTabBar` | `tab_bar.luau` | none (`Tabs` pill, `Tray`) |

### Composite

| Component | Module | Web counterpart |
| --- | --- | --- |
| `HzSheet` | `sheet.luau` | `Sheet` |
| `HzToast` | `toast.luau` | `Toaster` / `toast` |
| `HzComposer` | `composer.luau` | `PromptComposer` |
| `HzActionBar` | `action_bar.luau` | `ActionBar` |
| `HzCodeBlock` | `code_block.luau` | `CodeBlock` |

### Display

| Component | Module | Web counterpart |
| --- | --- | --- |
| `HzBadge` | `badge.luau` | `Badge` |
| `HzAvatar`, `HzAvatarStack` | `avatar.luau` | `Avatar`, `AvatarStack` |
| `HzFileIcon` | `file_icon.luau` | `FileIcon` |
| `HzStatusPill` | `status_pill.luau` | `StatusPill` |
| `HzResourceChip` | `resource_chip.luau` | `ResourceChip` |
| `HzAttachmentChip` | `attachment_chip.luau` | `AttachmentChip` |
| `HzProgressBar`, `HzProgressRing` | `progress_bar.luau` | `ProgressBar`, `ProgressRing` |
| `HzStat` | `stat.luau` | `Stat` |
| `HzDeltaPill` | `delta_pill.luau` | `DeltaPill` |
| `HzSparkline` | `sparkline.luau` | `Sparkline` |
| `HzCaret` | `caret.luau` | `Caret` |

### Navigation

| Component | Module | Web counterpart |
| --- | --- | --- |
| `HzTray` | `tray.luau` | `Tray` |
| `HzToolbar`, `HzToolbarSeparator`, `HzToolbarSearch` | `toolbar.luau` | `Toolbar`, `ToolbarSeparator` |
| `HzSidebar` | `sidebar.luau` | `Sidebar` |
| `HzTabs`, `HzTabPanel` | `tabs.luau` | `Tabs`, `TabPanel` |
| `HzBreadcrumbs` | `breadcrumbs.luau` | `Breadcrumbs` |
| `HzAccordion` | `accordion.luau` | `Accordion` |
| `HzStepper` | `stepper.luau` | `Stepper` |
| `HzProgressSteps` | `progress_steps.luau` | `ProgressSteps` |
| `HzEmptyState` | `empty_state.luau` | `EmptyState` |
| `HzTree` | `tree.luau` | `Tree` |
| `HzTrackList` | `track_list.luau` | `TrackList` |
| `HzSessionList` | `session_list.luau` | `SessionList` |

### Shell

| Component | Module | Web counterpart |
| --- | --- | --- |
| `HzAppFrame` | `app_frame.luau` | `AppFrame` |
| `HzTitleBar` | `title_bar.luau` | `TitleBar` |
| `HzRunControl` | `run_control.luau` | `RunControl` |
| `HzSplitPane` | `split_pane.luau` | `SplitPane` |
| `HzDockBar`, `HzDockPanel` | `dock.luau` | `DockBar`, `DockPanel` |
| `HzEditorTabs` | `editor_tabs.luau` | `EditorTabs` |
| `HzPathBar` | `path_bar.luau` | `PathBar` |
| `HzStatusBar`, `HzStatusBarItem` | `status_bar.luau` | `StatusBar`, `StatusBarItem` |
| `HzGroove` | `groove.luau` | `bg-hz-groove` (native `HzGroove`) |
| `HzCodeEditor` | `code_editor.luau` | `CodeEditor` |
| `HzTerminal` | `terminal.luau` | `Terminal` |
| `HzProblemsList` | `problems_list.luau` | `ProblemsList` |
| `HzSettingsLayout` | `settings_layout.luau` | `SettingsLayout` |

### Feedback and data

| Component | Module | Web counterpart |
| --- | --- | --- |
| `HzBanner` | `banner.luau` | `Banner` |
| `HzInlineAlert` | `inline_alert.luau` | `InlineAlert` |
| `HzErrorCard` | `error_card.luau` | `ErrorCard` |
| `HzPropertyGrid` | `property_grid.luau` | `PropertyGrid` |
| `HzTimeline` | `timeline.luau` | `Timeline` |
| `HzStatusDot` | `status_dot.luau` | `StatusDot` |
| `HzDataGrid` | `data_grid.luau` | `DataGrid` |
| `HzResourceTable` | `resource_table.luau` | `ResourceTable` |

### Agent

| Component | Module | Web counterpart |
| --- | --- | --- |
| `HzChatThread` | `chat_thread.luau` | `ChatThread` |
| `HzChatMessage` | `chat_message.luau` | `ChatMessage` |
| `HzMarkdown` | `markdown.luau` | `Markdown` |
| `HzStreamedAnswer` | `streamed_answer.luau` | `StreamedAnswer` |
| `HzThoughtTrace` | `thought_trace.luau` | `ThoughtTrace` |
| `HzToolRun`, `HzToolRunGroup` | `tool_run.luau` | `ToolRun`, `ToolRunGroup` |
| `HzPermissionPrompt` | `permission_prompt.luau` | `PermissionPrompt` |
| `HzAgentStatus` | `agent_status.luau` | `AgentStatus` |
| `HzContextMeter` | `context_meter.luau` | `ContextMeter` |
| `HzTokenUsage` | `token_usage.luau` | `TokenUsage` |
| `HzPlanChecklist` | `plan_checklist.luau` | `PlanChecklist` |
| `HzQuestion` | `question.luau` | `Question` |
| `HzDecisionCard` | `decision_card.luau` | `DecisionCard` |
| `HzReviewFinding` | `review_finding.luau` | `ReviewFinding` |
| `HzThreadMessages`, `HzReplyField` | `agent_thread.luau` | `ThreadMessages`, `ReplyField` |
| `HzBlueprint` | `blueprint.luau` | `Blueprint` |
| `HzDiffReview` | `diff_review.luau` | `DiffReview` |
| `HzWorkflowGraph` | `workflow_graph.luau` | `WorkflowGraph` |
| `HzInsightCarousel` | `insight_carousel.luau` | `InsightCarousel` |

### Inputs

| Component | Module | Web counterpart |
| --- | --- | --- |
| `HzCheckbox` | `checkbox.luau` | `Checkbox` |
| `HzRadioGroup` | `radio_group.luau` | `RadioGroup`, `Radio` |
| `HzSlider` | `slider.luau` | `Slider` |
| `HzSearchField` | `search_field.luau` | `SearchField` |
| `HzTextArea` | `text_area.luau` | `TextArea` |
| `HzNumberField` | `number_field.luau` | `NumberField` |
| `HzTagInput` | `tag_input.luau` | `TagInput` |
| `HzFormField` | `form_field.luau` | `FormField` |
| `HzFileDrop` | `file_drop.luau` | `FileDrop` |
| `HzParameterPanel` | `parameter_panel.luau` | `ParameterPanel` |
| `HzLink` | `link.luau` | `Link` |
| `HzCombobox` | `combobox.luau` | `Combobox` |
| `HzInlineEdit` | `inline_edit.luau` | `InlineEdit` |
| `HzInlineSuggestion` | `inline_suggestion.luau` | `InlineSuggestion` |
| `HzShortcutInput` | `shortcut_input.luau` | `ShortcutInput` |
| `HzColorSwatchPicker` | `color_swatch_picker.luau` | `ColorSwatchPicker` |
| `HzPagination` | `pagination.luau` | `Pagination` |
| `HzCounter` | `counter.luau` | `Counter` |

### Overlays

| Component | Module | Web counterpart |
| --- | --- | --- |
| `HzKbd` | `kbd.luau` | `Kbd` |
| `HzKey` | `key.luau` | `Key` |
| `HzSpinner` | `spinner.luau` | `Spinner` |
| `HzLiveDot` | `live_dot.luau` | `hz-live-dot` |
| `HzTooltip` | `tooltip.luau` | `Tooltip` |
| `HzPopover` | `popover.luau` | `Popover` |
| `HzDialog` | `dialog.luau` | `Dialog` |
| `HzMenu` | `menu.luau` | `MenuPanel` |
| `HzDropdownMenu`, `hzDropdownMenu`, `hzContextMenu` | `dropdown_menu.luau` | `DropdownMenu` |
| `HzCommandPalette` | `command_palette.luau` | `CommandPalette` |
| `HzFuzzy` | `fuzzy.luau` | `lib/fuzzy.ts` |
| `HzModelPicker` | `model_picker.luau` | `ModelPicker` |
| `HzSelect` | `select.luau` | `Select` |
| `HzSplitButton` | `split_button.luau` | `SplitButton` |
| `HzButtonGroup`, `HzToggleButton` | `button_group.luau` | `ButtonGroup` |

### Web overlays, disclosure and busy states

| Component | Module | Web counterpart |
| --- | --- | --- |
| `HzConfirmPopover` | `confirm_popover.luau` | `ConfirmPopover` |
| `HzHoverCard` | `hover_card.luau` | `HoverCard` |
| `HzSelectionToolbar` | `selection_toolbar.luau` | `SelectionToolbar` |
| `HzContextTray` | `context_tray.luau` | `ContextTray` |
| `HzCollapsible` | `collapsible.luau` | `Collapsible` |
| `HzLoader` | `loader.luau` | `Loader` |
| `HzSkeleton` | `skeleton.luau` | `Skeleton` |

### Web data and layout

| Component | Module | Web counterpart |
| --- | --- | --- |
| `HzChangeTable` | `change_table.luau` | `ChangeTable` |
| `HzFilteredTable` | `filtered_table.luau` | `FilteredTable` |
| `HzMinimap` | `minimap.luau` | `Minimap` |
| `HzAgentLiveView` | `agent_live_view.luau` | `AgentLiveView` (and its `MockBrowser`) |
| `HzStack`, `HzInline` | `stack.luau` | `Stack`, `Inline` |
| `HzDivider` | `divider.luau` | `Divider` |
| `HzScrollArea` | `scroll_area.luau` | `ScrollArea` |

`Portal` and `VisuallyHidden` have no component: zgx's layers (`ui.popover`, `ui.modal`) put content above the
page, and its accessibility props (`label`, `aria_hidden`, `live`) name or announce what isn't shown.

## Install

The library is the `horizon/` folder and nothing else (no stories, fixtures or tests ship in it). Vendor it into
your app's script directory; in Zeron's app that is `apps/zgx/ui/horizon/`, a folder of its own, so merges with
upstream never conflict:

```sh
cp -R horizon-zgx/horizon zeron/apps/zgx/ui/horizon
```

Then add one line to the aliases of the app's `.luaurc` (`apps/zgx/ui/.luaurc`):

```json
"horizon": "./horizon"
```

and `require("@horizon")`. Every module requires its siblings with `@self/…`, so it also works as a package
(`zgx.json` `"packages": { "horizon": "../horizon" }`, or `ScriptHost::package`) or through the app's directory
(`require("@app/horizon")`, which plugins can override: prefer the alias).

### Fonts

The components set `font = "$horizon.font.sans"` / `"$horizon.font.mono"`, Inter and JetBrains Mono by default
(Horizon's desktop families, what the screenshots are scored with). The library never loads a font: the host
registers them. A host has two options:

1. **Bundle Inter and JetBrains Mono** (SIL OFL 1.1). In Zeron's app that is a few lines next to Geist's in
   `apps/zgx/src/main.rs`'s `fonts()`: `include_bytes!` of `Inter-Regular.ttf`, `-Medium`, `-SemiBold`, `-Bold`,
   `JetBrainsMono-Regular.ttf` and `-Medium`, with their OFL texts (`harness/fonts/` has them).
2. **Keep Geist:** `HzTheme.setup { fonts = "geist" }` binds `horizon.font.sans` and `horizon.font.mono` to Geist and
   Geist Mono, which Zeron's app bundles, and changes nothing else.

On macOS zgx draws glyphs with the system's font smoothing, so an app's text reads heavier than the web's
(`-webkit-font-smoothing: antialiased`). The harness turns it off for its own process (`AppleFontSmoothing = 0` in
the registration domain; docs/Gaps.md, Type); an app wanting the web's weight does the same at startup.

### App setup

A few things only the host or the app's top-level script can do:

- **Command palette hotkey:** `HzCommandPalette.hotkey(open)` declares the ⌘K / Ctrl+K `ui.command` that toggles
  `open` (a state). Call it at the app script's top level: zgx takes `ui.command` nowhere else.
- **Window chrome:** a script can't act on its window, so `HzTitleBar`'s drawn window buttons only call
  `on_minimize`, `on_maximize` and `on_close`; the host wires them to the window. With `lights = "native"`,
  `HzTitleBar.light_origin(index, size, height?, leading?)` gives where AppKit's close, minimise and zoom buttons go
  (centred on the drawn dots) for the host's `traffic_lights` in `zgx.json`.
- **Fonts:** bundle Inter and JetBrains Mono, or call `HzTheme.setup { fonts = "geist" }` (above).

## Use it

```lua
local horizon = require("@horizon")
horizon.HzTheme.setup() -- once, before mounting what uses the tokens

local notify = ui.state("notify", true)

return horizon.HzTheme { -- a subtree in Horizon's light theme
	theme = "light",
	horizon.HzCard {
		title = "Notifications",
		description = "Where we tell you about builds.",
		horizon.HzSwitch { is_on = notify, title = "Email me when a build fails" },
		actions = {
			horizon.HzButton { title = "Save", variant = "primary", action = function()
				print("saved", notify:peek())
			end },
		},
	},
}
```

`HzTheme.setup` declares every `horizon.*` token with Horizon's desktop values, following the window's dark or light
scheme; Horizon's colours don't change with the palette an app wears. Options: `wear = true` makes the window wear
`horizon-dark`/`horizon-light` (a standalone app); `fonts` picks the families (above); `themes` says where the theme
files are if not in the `horizon` package or `horizon/themes/`; `glass = true` frosts the floating panels (below);
`scale` sets the UI size (below).

**Scale.** `scale = "small" | "regular" | "large"` is the whole UI's size, after macOS's control sizes (the web's
`HorizonProvider` `scale`): `HzTheme.setup { scale = "small" }` for the app, `HzTheme.scale("large")` at run time
(it returns the shared state `horizon.scale`), or `HzTheme { scale = "small", child… }` for a subtree, with or
without a `theme`; the nearest wins and a nested `"regular"` restores regular. Regular is the sizes above,
unchanged. Small and large change geometry only: control and row heights per density and radii as the web's tables,
a menu's or list's tray padding (`horizon.tray_pad`: 4 small, 8 otherwise), the type steps xs to md (small: md
13/18; large: xs 12/16, sm 13/18, base 14/20, md 15/22), and every other padding, gap, icon and component height
×0.875 or ×1.125; colours, depth and motion stay. Popups opened inside carry it. `HzA2uiSurface { scale }` draws a
surface at a size; left out, it takes the enclosing one. What a component computes from tokens in a plain function
built in the same pass as an `HzTheme { scale }` above it reads the declared size, not the subtree's
(docs/Gaps.md, Scale): give such a subtree its scale from a component, or use `HzTheme.scale`.

**Glass (a prototype, off by default).** `HzTheme.setup { glass = true }`, or `HzTheme.glass(on)` at run time (it
returns the switch, the shared state `horizon.glass`, to bind a switch to), makes menus, dropdowns, context menus
and submenus, select, combobox and tag-input lists, popovers, tooltips, hover cards and the model picker frosted
glass, as macOS's menus are, and dialogs, sheets and the command palette too: each panel's fill goes translucent
(`horizon.glass.*`: a popup's solid fill at 50% in dark, 60% in light, over AppKit's material; a dialog's, sheet's
or the palette's at 80% and 84%, with no material behind) and zgx blurs what is behind it (AppKit's material
behind a popup on macOS, acrylic on Windows 11; elsewhere, and inside the window, the panel's `backdrop_blur`,
`horizon.blur.panel`). With the system's Reduce transparency on the panels stay solid. Off, every panel is as
before. `samples/ide` turns it on (Settings ▸ Appearance ▸ Glass panels); docs/Gaps.md says what zgx can't do yet.

**Window glass (a prototype, off by default).** For a window with the platform's glass behind it (zgx.json
`"glass": true`), `HzTheme.setup { window_glass = true }` or `HzTheme.window_glass(on)` makes the window's own
surfaces translucent over it: the canvas (under the title and status bars), the frame's panels, sidebars and docks
(`horizon.glass.canvas`, `.pane`: 60% dark, 65% light) and the editor area (`.editor`, solid by default); what lies
flush in a pane (a chat thread, a terminal, a problems list) paints nothing of its own. No backdrop blur: the window's
material blurs. Reduce transparency keeps them solid; `HzTheme.glass_alpha { pane, editor }` tunes them.

### In Zeron's app (Apollo)

- Zeron's main window runs a copy of `ui/` in its `.live/` folder, where a user template may override any file but
  the few the app protects (`account/`, `.luaurc`, the plugin and template screens). A template could therefore
  change `horizon/*` files; the app can protect the folder the way it protects `account/`.
- Plugins are lent `@ds` only, never `@horizon`.
- The library uses no network, no plugin APIs, no host calls (`ui.call`, `ui.invoke`), no zgx `ui.toast`, no
  `ui.load_font`; its shared state keys are `horizon.*`; nothing animates on mount or reload, and idle frames cost
  nothing (`harness/tests/rules.rs` checks the last three on every story).
- A2UI (below): the app owns the transport. Rust appends the agent's messages to a shared inbox
  (`apollo.a2ui.inbox`), an app-level effect drains it into `a2ui.session { id = "apollo.chat", … }` and calls
  `session:caught_up()` once drained; `on_send` hands outbound messages to a host action. The `id` makes the user's
  edits survive reloads (the session replays the inbox, applies its journal of edits, and sends nothing again).

## A2UI

`horizon.a2ui` renders [A2UI 1.0](https://a2ui.org/) surfaces an agent sends: a session applies the messages (the
protocol core, a Luau port of horizon-gpui's `horizon-a2ui`) and `HzA2uiSurface` draws a surface with horizon-zgx
components.

```lua
local session = horizon.a2ui.session { id = "chat", on_send = function(_, text) send_to_agent(text) end }
session:process(text_from_agent)
return horizon.HzA2uiSurface { session = session, surface = "main", w_full = true }
```

- **All 67 components** of the HorizonUI catalog (the Basic Catalog's 18 and HorizonUI's 49), mapped as horizon-ui's
  web renderer maps them, with the Basic Catalog's functions and checks.
- **Conformance:** the A2UI project's 14 core suites, the Basic Catalog's 43 examples, the specification's contact
  form, HorizonUI's seven fixtures and basic-catalog-all: 478 cases pass, 21 are skipped with reasons, none fail.
- **Reloads:** a session with an `id` keeps the user's edits and agent calls across zgx reloads.
- **Parity:** stories for basic-catalog-all, the contact form and the seven fixtures, scored against
  `@horizonloop/a2ui` drawing the same streams (horizon-gpui's beside).

API: [horizon/a2ui/API.md](horizon/a2ui/API.md). Support, the Apollo glue, the gaps and the parity table:
[docs/A2UI.md](docs/A2UI.md).

## OpenUI

`horizon.openui` draws [OpenUI Lang](https://www.openui.com/docs/openui-lang) 1.0 messages a model writes with
HorizonUI's component library: a session parses the reply as it streams in (a Luau port of horizon-gpui's
`horizon-openui`, from `@openuidev/lang-core` 1.3.0), evaluates it and keeps its state, and `HzOpenUISurface` draws it
with the A2UI renderers above.

```lua
local session = horizon.openui.session { on_action = function(_, text) send_to_agent(text) end }
session:update(reply_so_far, true) -- as it streams; once more with `false` when it ends
return horizon.HzOpenUISurface { session = session, w_full = true }
```

- **All 67 components** of HorizonUI's OpenUI library (horizon-ui `openui/library.json`), drawn by the same renderers
  as A2UI, components inside list items included (Tabs, Accordion items, Blueprint flows).
- **Conformance:** OpenUI's spec 1.0 cases (59 programs, 12 interaction cases) and HorizonUI's 36 fixtures, whole and
  streamed: all pass. A streamed chunk parses in well under a millisecond.
- **Reloads:** a session with an `id` keeps the user's edits across zgx reloads.
- **Parity:** `openui-<fixture>` stories within 1% of their A2UI stories, scored against horizon-ui's OpenUI renderer.

API: [horizon/openui/API.md](horizon/openui/API.md). Support, conformance, stream cost and parity:
[docs/OpenUI.md](docs/OpenUI.md).

## Layout

| Path | What |
| --- | --- |
| `horizon/` | the library (the only folder an app vendors): `init.luau`, `tokens.luau`, `icons.luau` and `themes/` (generated), `theme.luau` (HzTheme), `depth.luau` (hzDepth), `control.luau`, the components, `a2ui/` (the A2UI renderer), `openui/` (the OpenUI Lang renderer) |
| `gallery/` | every story in both themes (`zgx run gallery/gallery.luau`); `gallery/stories/` one module per component |
| `tests/` | the Luau behaviour tests (`zgx test .`) and their fixtures |
| `harness/` | a Rust crate on zgx at the pinned rev: the rule tests, and every story shot headless to PNGs (no window) |
| `tools/` | `generate.py` (tokens), `icons.py` (icons), `render-references.mjs` + `references/` (web references), `compare.py` (scores, sheets) |
| `docs/` | `Gaps.md`, `Fidelity.md`, `A2UI.md`, `OpenUI.md`, and `reference/`: the web references (2x PNGs) and `manifest.json` |

## Develop

Next to sibling checkouts of horizon-ui (with its `node_modules`) and horizon-native, which the generators read:

```sh
python3 tools/generate.py --check            # tokens and themes from ../horizon-ui (via ../horizon-native's maths)
python3 tools/icons.py --check               # icons from ../horizon-ui's lucide-react
python3 tools/a2ui_catalog.py --check        # horizon/a2ui's catalogs (Basic, ../horizon-ui's) and XID tables
uv run tools/a2ui_suites.py --check          # A2UI conformance suites and fixtures as Luau (needs PyYAML)
python3 tools/openui_suites.py --check       # ../horizon-ui's openui/ (spec 1.0 cases, fixtures, library) as Luau
zgx run gallery/gallery.luau                 # the gallery, every story dark and light
zgx lint horizon && zgx lint .               # the library alone, then with the gallery and tests
zgx test .                                   # behaviour tests (tests/*.test.luau)
cargo test --manifest-path harness/Cargo.toml   # rules (design lint, idle, reload, literals), composite, shots
python3 tools/compare.py                     # scores against docs/reference, sheets in shots/sheets
node tools/render-references.mjs [<story>…]  # regenerate the web references (needs ../horizon-ui's node_modules)
```

- **zgx CLI:** `cargo install --git https://github.com/zeronsh/zgx --rev b9e744dddf5f05affba571f0c69aa579c34e1e3a
  zgx-script --bin zgx --locked`.
- **Rust:** 1.95.0, zgx's `rust-version`, pinned in `rust-toolchain.toml`.
- **Tokens:** `tools/generate.py` reads horizon-ui's `src/tokens/tokens.json` and `src/styles/*.css`, the sources
  horizon-native's `tokens/generate.py --scale desktop` reads, and reuses that script's parsing and colour maths
  (`--native <horizon-native>`, `--web <horizon-ui>`; default the sibling checkouts). No value is typed by hand.
- **Rules:** `cargo test --manifest-path harness/Cargo.toml --test rules` mounts the whole gallery (every story,
  both themes) with `ui.theme.strict("error")`: no design-lint finding or warning, no frame wanted and no script run
  at rest, and a host reload that moves no node and fetches nothing. It also fails on a number but 0 and 1 in
  `horizon/` without an `hz-literal:` comment, and on any colour string (CONTRACT.md, Rules 3).
- **Shots:** `cargo test --manifest-path harness/Cargo.toml --test shots` writes `shots/zgx/<story>-<theme>.png`.
  `HZ_SHOTS_OUT` (default `shots/zgx`), `HZ_SHOTS_FILTER` (story ids, comma-separated), `HZ_SHOTS_SCALE` (default 2),
  `HZ_SHOTS_SIZE` (`small` or `large`: the UI size, `HzTheme.scale`; with an `HZ_SHOTS_OUT` of its own).
  The harness needs zgx's `[patch.crates-io]` block (in `harness/Cargo.toml`, copied from Zeron's) and a GPU: Metal
  on macOS, Vulkan on Linux (Mesa's llvmpipe in CI).
- **Scores:** horizon-native's metric (share of pixels whose largest channel difference exceeds 24/255) and bar (3%
  per story). Sheets show web | zgx | diff | horizon-gpui (its kitchensink counterpart, unscored; `--kitchensink
  <bin>` shoots them). A story over the bar needs a row in docs/Gaps.md's last table.
- **CI:** `.github/workflows/ci.yml` runs all of the above on macOS (Metal) and Linux (llvmpipe), with the sheets
  as an artifact; `release.yml` publishes a tag `v*` that matches CHANGELOG.md's top version and is on main.

## License

Apache-2.0 (see [LICENSE](LICENSE) and [NOTICE](NOTICE)). The fonts in `harness/fonts/` are the harness's, under the
SIL Open Font License 1.1. Changes are in [CHANGELOG.md](CHANGELOG.md).
