# Gaps

Where horizon-zgx can't draw or do what HorizonUI's web components do exactly, at zgx
`b9e744dddf5f05affba571f0c69aa579c34e1e3a`, and what it does instead. Each entry: the effect, the zgx limit, the
approximation, and the change to propose upstream (zgx is never patched here).

`tools/compare.py` accepts a story over the 3% bar only when the table at the end has a row for it (its id in
backticks in the first cell) with the cause.

## Materials (hzDepth)

### Gradient fills take no theme tokens

- **Web:** keycaps, trays and the ink/accent fills are `linear-gradient(180deg, top, bottom)` of theme colours
  (`--hz-gradient-*`).
- **zgx:** `gradient` stops are literal colours only (`zgx-script` `node.rs`, `color_of`): a `"$token"` stop is an
  error, so a gradient can't follow the theme or a `theme =` scope.
- **Here:** a two-line fill shader (`depth.luau`, `VERTICAL`) paints the gradient from `shader_params`, which do take
  theme colours, interpolated premultiplied as CSS does. Exact (the `depth` story scores 0.00% in both themes).
  Static: no clock, nothing repaints while idle. Its pipeline compiles once, off the frame; until it is ready (70 to
  360 ms on macOS, once per run) the box shows its `bg`.
- **Upstream:** let `gradient` stops be theme tokens, bound like `bg`.

### Only one theme colour binds per fill shader, unless it is driven

- **zgx:** a node's `shader_params` with theme colours in more than one row keeps only the last row's binding: the
  style bindings treat every `Field::ShaderParam(slot)` as the same field (`zgx/src/theme/bind.rs`, `Field::same`
  compares the variant, not the slot), so each new row replaces the one before. The other rows stay at zero.
- **Here:** the gradient recipes set `shader_clock = false`, which gives the fill a drive with its clock off; a
  driven fill resolves every row itself (`shader_drive::attach_themed`). No timer runs (checked: no frame wanted and
  no script calls after settling).
- **Upstream:** `Field::same` should compare a `ShaderParam`'s slot.

### A tray in a popup window is flat

- **Web:** an open menu, select list or suggestion list is the `hz-tray` gradient (`--hz-gradient-tray`).
- **zgx:** a menu, popover, tooltip or hover card shows in an OS window of its own, as big as its panel and the
  panel's own shadow (a child's shadow is cut at the panel's edge). Its renderer draws a static fill shader only from
  the frame after the popup opens, and a still popup draws no other: the gradient is missing until the pointer moves
  over it.
- **Here:** zgx's panel itself wears the tray (`hzDepth.panel`): its corner, shadow and lit edge, and a flat fill of
  the gradient's bottom stop (`$horizon.gradient.tray.bottom`, 3 to 4% darker than the top stop); the menu or list
  inside paints nothing of its own (`panel = true`). Mocks and stories, drawn in the window, keep the gradient.
- **Upstream:** draw a fill shader in a popup's first frame (or repaint once its pipeline is ready).

### Glass (the prototype) is partly zgx's to draw

- **Web:** no glass: every panel is solid. The prototype (`HzTheme.setup { glass = true }`, README) is this
  library's own, off by default.
- **zgx:** a popup whose panel fill is translucent gets AppKit's material behind it on macOS (Menu for a menu,
  Popover otherwise) and acrylic on Windows 11; on Linux and Windows 10 the panel's `backdrop_blur` blurs only its
  own window's last pixels under it (past the window's edge that window's edge goes on, blurred).
  `WindowCapabilities::popup_blur_behind` says which, but scripts can't read it, so the library can't draw popups
  solid where the system has no blur. On macOS a popup's `backdrop_blur` blurs nothing (its window is clear; the
  material does the work). zgx's modal backdrop takes no blur: a glass dialog or sheet blurs the scrimmed window
  under it, the scrim itself stays sharp. While a backdrop blur shows (a glass dialog), zgx draws the window's frames
  whole (no kept frames, zgx ROADMAP).
- **Here:** `hzDepth.glass` swaps each panel's fill for its `horizon.glass.*` token and sets `backdrop_blur`
  (`horizon.blur.panel`), both functions of the switch and of `ui.prefers.reduced_transparency`, so open panels
  follow a change. Popups' fills are light (50% dark, 60% light), as AppKit's material under them already holds
  most of the panel's tint (measured: it passes about a third of what is behind, tools/generate.py
  `APPKIT_MATERIAL`); in-window panels, with only zgx's blur, hold 80% and 84%. Dark glass over a dark window still
  reads nearly solid: AppKit's dark material over dark content is itself dark, as macOS's own menus are there.
  The command palette's in-window tray is a fill shader, whose stops take no function: it picks glass (the flat
  tray, `horizon.glass.palette`) as it opens, not while it is open. The data grid's sticky header keeps its solid
  look: its rows scroll in a viewport below it, never under it, so a blur there would have nothing to show.
  Tuned at run time (`HzTheme.glass_alpha`), a fill is the solid token at that alpha, built from
  `ui.theme.get` (zgx's colour props take no `alpha(…)` expression): the window's theme, not a `theme =` scope's,
  so a tuned panel inside a scope of the other scheme takes the window's colour. Untuned, the tokens apply.
  The blur is kept small (`horizon.blur.panel` 6): a wide blur of a light window averages it to white and the panel
  reads solid. zgx draws every frame of a window whole while any node in it has a backdrop blur, hidden or not, so
  a popover's panel blurs only while it is open. Window glass sets no backdrop blur (the window's material blurs):
  its panes cost nothing more to draw. zgx-run's window glass is `Glass::default()`, AppKit's HUD window material
  (no other material from zgx.json); a panel lies on the canvas, so their alphas stack (60% each: the panel 84%).
- **Upstream:** scripts reading `popup_blur_behind`; a blur on the modal backdrop; `shader_params` taking functions.

### Hover and press can't restyle a fill shader

- **Web:** `hz-key` tints its face on hover (the hover colour over the key gradient) and sinks on press (key-down
  fill, inner shadow, 1px lower) through `:hover` and `:active`.
- **zgx:** `hover` and `active` take plain styles, and `shader_params` isn't one of them ("unknown style"); nor does
  `shader_params` take a function to follow state (`zgx-script` `node.rs:697`: "takes a list of up to four vec4s";
  only `layer_params` does).
- **Here:** the `key` recipe is the rest look. An interactive keycap is `hzDepth.live_key(props, state)`: the key
  gradient stays a static fill shader and a face laid over it as the first child follows the key's hover, press and
  `selected` state: `$horizon.color.hover` over the gradient (the web's `linear-gradient(hover, hover), key`
  layering, so the same colours), the flat `key_down` fill while down; the face carries the inset shadows so the lit
  edge and the key-down well stay on top, and the key takes `key_down`'s outer shadows and `y` while down.
- **Upstream:** allow `shader_params` in interaction styles, or as a function as `layer_params` is.

### Outer and inset shadows are separate properties

- **Web:** one `box-shadow` list mixes outer and `inset` layers (`--hz-shadow-key`: ring, drop, lit top edge).
- **zgx:** `shadow` draws outer layers and `inset_shadow` inner ones; a shadow token holds one kind.
- **Here:** `tools/generate.py` splits each web shadow into `horizon.shadow.<name>` (outer layers) and
  `horizon.inset.<name>` (inset layers), `none` where a shadow has none of that kind; a recipe sets both. The lit top
  edge (`inset 0 1px 0`) and wells draw natively, cut to the corners as CSS's are; keycap drops are a stacked
  `shadow` list. Exact in the `depth` story.

### Only top-to-bottom two-stop gradients are mapped

- Every web gradient token is one (`tools/generate.py` asserts it), so nothing is lost today. A new token with
  another angle or more stops fails generation until the fill shader learns it.

## Type

### Fonts are the host's

- **Web:** Inter and JetBrains Mono (variable builds), the desktop tokens' families; horizon-native's desktop
  library bundles their static builds.
- **zgx:** a library can't load fonts without `ui.load_font`, which is the host's to call (a plugin needs a grant).
- **Here:** `horizon.font.sans` and `horizon.font.mono` default to Inter and JetBrains Mono. The harness installs
  both families (and Geist), so **shots are scored with Inter and JetBrains Mono**. A host without them either
  bundles them (OFL) or calls `HzTheme.setup { fonts = "geist" }`, which binds the two tokens to Geist and Geist Mono
  and nothing else. Apollo today bundles only Geist; see README.
- Font features: the web root asks for OpenType features its own bundled Inter subset lacks, so the web renders
  without them; none are set here either. The web's `Inter Variable` has a weight axis only (no optical size), so its
  advances are the static Inter's: "InvoiceService.kt" at `text.base` is 105.6 points in both (harfbuzz agrees).

### macOS draws text heavier than the web (font smoothing)

- **Web:** Horizon's root sets `-webkit-font-smoothing: antialiased`, so Chromium on macOS draws glyphs without
  stroke thickening.
- **zgx:** on macOS its Core Text glyphs follow the system's font smoothing (`AppleFontSmoothing`, thickened unless
  it is 0), with no per-text setting; elsewhere it draws with swash, which never thickens.
- **Here:** the harness registers `AppleFontSmoothing = 0` for its own process (NSUserDefaults' registration domain:
  never written to disk, and a value the user set wins), which took the shots' ink from 1.16–1.32× the web's to
  about 1.0×. **An app on macOS draws heavier text than the web** unless it does the same; the library can't.
- **Upstream:** a per-text smoothing setting (CSS's `-webkit-font-smoothing: antialiased`), or a window-level one.

### Baselines: Chromium's rounding, applied by the library

- **Web:** Blink rounds a font's ascent and descent to whole pixels and floors the half-leading, so a line's baseline
  sits on a whole point.
- **zgx:** cosmic-text centres the exact metrics in the line, so glyphs land up to a point off Chromium's (half a
  point at most steps).
- **Here:** `tools/generate.py` writes the faces' metrics (`horizon.font.metrics.*`, Inter and JetBrains Mono, or
  Geist) and `control.text` / `control.rich` (`control.luau`) move each text's glyphs by the difference (`y`: the
  glyphs move, the layout doesn't); every library text goes through them, and `caret.top` uses the same rounding.
  Measured against Chromium for every text step of both faces, the model lands on the same device rows.
- **Not applied:** `ui.input` and `ui.textarea` (zgx places their text; inputs keep its baseline), nodes with no line
  height of their own (code gutters, review-finding's line numbers, "Tab to accept"), and review-finding's narrow
  layout, which keeps the wide layout's shift.
- **Upstream:** a line-box mode matching CSS's rounding, or the baseline offset exposed per text.

### Chromium grows line boxes zgx doesn't

- **Web:** a line holding an inline block (the streamed answer's caret, the caret story's bar) or a run in another
  font grows its line box to fit that box's or font's metrics, pushing the lines below down.
- **zgx:** a line is its text's line height; an inline node or a run in another face doesn't grow it.
- **Here:** `streamed-answer` and `caret` sit two device pixels high from that line on (shifted down they score 1.3%
  and 1.8%); their rows below. Not corrected: the growth depends on the line's content, not a token.

### Flex children squeeze below their content

- **Web:** a CSS flex item's automatic minimum size is its content, so a header or card doesn't shrink below it.
- **zgx:** flex children shrink below their content when a column runs short (the open HzToolRun header, 36 points,
  was squeezed to about 24; HzPermissionPrompt's card lost its bottom padding).
- **Here:** the rule: a fixed-height part or a box that must keep its content sets `shrink = 0`.
- **Upstream:** CSS's `min-height: auto` for flex items.

## Scale

- **Scaled spacing is per token, not per unit.** The web's small and large scales change Tailwind's spacing unit
  (3.5 or 4.5 px a step), so every `p-*`, `gap-*` and `size-*` follows exactly. zgx has no unit: `tokens.scales`
  scales each padding, gap, icon and component-height token ×0.875 / ×1.125 to whole points (half points where the
  regular value has a half), so a value can sit up to half a point off the web's. What the library draws with a
  literal number (`-- hz-literal`) does not scale; nor do layout widths (dialogs, sheets, panes, the frame), times,
  line heights tied to a type step other than xs-md, or glyph text sizes, as on the web.
- **A subtree's scale and computed sizes.** `HzTheme { scale }` overrides the tokens in its subtree (zgx's `theme`
  scope), which every style naming a token follows, popups included. What a component computes from tokens
  (`control.metric`, `control.points`: menu row tops, nested radii, list heights) reads `ui.theme.get`, which is the
  declared value, so the subtree's scale also goes down as a context (`horizon.scale`) that `control.metric` reads;
  zgx only answers `ui.use_context` inside a component's build, so a plain function built in the same pass as the
  `HzTheme` above it computes at the declared size. `HzTheme.setup { scale }` / `HzTheme.scale` (redeclaring the
  tokens) have no such limit. Upstream: `ui.theme.get` reading the scope it is called in.

## Structure

- **Caps:** zgx text has no `text-transform`; `HzSectionLabel` upper-cases its text itself (the web's `hz-caps`
  `uppercase`) and names the heading with the text as given.
- **Card lift:** an interactive `HzCard` lifts on hover (one shadow level, a point up) through zgx's `hover`
  styles, which switch at once: the web eases it with `hz-transition`. Upstream: transitions on interaction styles.
- **Hairlines:** the web's `hz-hairline-t` (an inset box-shadow) is a 1-point `line` box along the top of the row's
  text column, the card's footer or the code block's hunk header; `ring-1` (flat card) is a 1-point `outline` outside
  the edge.
- **Tab thumb:** the thumb's place is the selected index times the measured tab width. zgx's `ui.tween` binding eases
  its state's own number and can't be scaled by a measured width, and any change of the state it follows eases (the
  tabs' first measurement, again after a reload, would slide it in). So `HzTabBar` eases the index alone
  (`anime.animate` on a state, on a change of selection) and a function multiplies it by the width: one script call a
  frame while it slides, none at rest. Upstream: a `ui.tween` that follows a function, or `ui.map` over a binding.

## Controls

- **Fill shaders ignore `opacity`:** a disabled control dims to the web's 45% (`lib/disabled.ts`), but a node's
  `opacity` doesn't reach its own fill shader (the ink, accent, ai and key gradients), which stayed at full
  strength. A button or switch that can be disabled paints as one `layer`, which the dimming fades whole.
  Upstream: apply `opacity` to `bg_shader` fills.
- **The ai fill** (`bg-hz-ai`, a 110° three-stop gradient of `ai-1`, `ai-2` at 55%, `ai-3`): `gradient` takes no
  theme colours, so `button.luau` draws CSS's angled gradient line in a fill shader of its own (premultiplied, as
  `depth.luau`'s vertical one). Exact in `button-variants`.
- **Loading:** `HzButton { is_loading }` shows the web Spinner (its arc turns once per 0.8 s, still under reduced
  motion) in the leading icon's place and ignores clicks; the web's shimmer sweep over the face (`hz-animate-shimmer`)
  is not drawn. Nothing turns while `is_loading` is off.
- **Focus inside a field:** zgx has no `:focus-within`, so `HzField`'s well follows its input's `on_focus` /
  `on_blur` (and its own hover) to lift to the surface with `shadow-hz-focus`, as `hz-field` does.
- **Switch:** the off track's `ring-1 ring-hz-line-strong` is a 1-point outline at the edge (a shadow list mixing a
  ring with the well token isn't a token, and the design lint refuses a literal), so keyboard focus, which draws its
  own outline, hides it while focused. The on fill is a layer over the well that fades in (`horizon.duration.1`): a
  fill shader's colours can't change with state. The key slides with `horizon.duration.3` and the web's spring
  easing (`horizon.ease.spring`), not a physical spring.
- **Tooltip:** `HzIconButton`'s label is an `HzTooltip` below it, as the web's (Overlays, below).

## Composite

- **Sheet scrim and motion.** zgx's `ui.modal` dims with the `backdrop` token; HzSheet scopes it to
  `horizon.color.scrim`. The web scrim's `backdrop-blur-[2px]` isn't drawn (zgx's modal backdrop takes no blur), and
  the backdrop appears at once rather than fading. A modal's panel takes no percentage of the window and is held
  32 points short of its height unless told it, so a side sheet's `h`/`max_h` follow `ui.window.size`
  (lint `window-size-layout` allowed there). Upstream: `h = "100%"` on a modal panel meaning the window's.
- **Busy composer ring.** The web's `hz-ai-ring` is a 110° gradient line (ai_1, ai_2, ai_3) at 80%; zgx borders take
  one colour, so the ring is ai_2 at 80% (`horizon.depth.ai_ring`) with the `ai_glow` shadow. The web's ring pulse
  and shimmering "is working" line don't move here (nothing loops). The ai toast's edge bar is ai_2, the gradient's
  middle (a 2-point strip of it). Upstream: theme tokens as `gradient` stops (Materials, above).
- **Composer text height.** The text grows with its wrapped height (`text_metrics`), 1 to `horizon.composer.rows`
  lines; the web's mention button (no native counterpart) isn't offered.
- **Toasts.** A replaced toast (`show` with its id) is a new row: it fades in again where the web updates in place.
  A paused toast (pointer over it) keeps what is left of its time on the wall clock (`ui.now`), which tests' frames
  don't move, so in `zgx test` it resumes with its time all but whole.
- **Code block.** File-type monograms (the web's `KT` chip for `.kt`) aren't drawn: the header shows the `icon` glyph
  (`file`, Lucide `file-code` in icons.luau, where the web's plain kind draws `file`). Long lines scroll sideways, the
  diff tints spanning the row: zgx's `scroll_x` content is as wide as its longest line, not the viewport, so a short
  block's tints would stop at its text. The body is two layers of rows at the same heights: the tints (and hunk
  fills) span the body's width and stay put, the text over them scrolls; at any scroll offset a tint fills the row
  as the web's `min-w-max` rows do. Upstream: a `min_w` of the viewport for scroll content.

## Shell

<!-- ZgxShell: HorizonDesktop Shell/ (HzAppFrame … HzTerminal) and HzGroove. -->

- **Window chrome is the host's.** The native `hzWindowChrome()` moves AppKit's traffic lights into the title bar
  row; a zgx script can't touch its window's buttons. A host sets `titlebar` and `traffic_lights` (zgx.json /
  `WindowOptions`), `HzTitleBar { lights = "native" }` leaves their room, and `HzTitleBar.light_origin(index, size)`
  (the native `HzTrafficLightLayout.origin`) says where they go. The bar drags the window with `window_drag`
  (double click as the system's title bar). The drawn Windows/Linux buttons can't act on the window (zgx has no
  script call to minimise, maximise or close it), so they call `on_minimize`, `on_maximize`, `on_close`. Upstream:
  `ui.window` actions.
- **No pulses.** The run control's status dot and the working Ask Apollo key ring-pulse on the web
  (`hz-animate-ring-pulse`, a loop); a loop keeps a clock running (Rules 5), so they are drawn at rest, as the
  references (reduced motion) show them. The status item's `shimmers` (the web's `hz-ai-shimmer`, an animated
  gradient) is flat `ai_text_2`: `text_gradient` takes no theme colours.
- **Editor tabs.** ⌘W closes the active tab while focus is in the strip; a window-wide key is a `ui.command`, the
  app's to declare. A tab scrolls into view as keyboard focus reaches it (zgx scrolls to focus); an `active` changed
  from outside doesn't scroll it. The 20-point end fades are `fade_x` with `fade_overflow` (only where clipped).
- **Split pane.** zgx has no `separator` role: the divider is a `slider` (value, min, max, step; screen readers move
  it). It takes focus from the keyboard only (`focus_on_press = false`), so the line shows on hover, drag and
  keyboard focus as the web's `focus-visible` does. Collapse and keyboard steps ease the size (`anime` on it,
  `horizon.duration.2`); a drag never does.
- **App frame focus.** zgx has no focus-within: each region hears F6 through its own `on_key` (keys bubble from the
  focused node) and moves to the next region with something focusable (`el:focus()`); a closing panel's focus goes
  to its stripe's first button rather than the panel's own item.
- **Insets take points.** zgx doesn't resolve a token string in `left`/`right`/`top`/`bottom` of an absolute node
  (the node lays out as if the inset were unset); the shell resolves the `space` token to points
  (`control.points`) there. Upstream: theme tokens in insets, as in padding.
- **Glow under a clear box.** zgx paints an outer `shadow` under its own box too, where CSS clips it away, so the
  working Ask Apollo key's `ai_glow` wrapper would tint the key's face; it takes the bar's `canvas` while it glows.
  On another fill the key's face shows canvas under it. Upstream: clip outer shadows to outside the box.

- **Code editor caret.** The web blinks the caret (`hz-animate-caret`, 1.05 s, unless motion is reduced); a blinking
  caret keeps a clock running while the editor sits idle (Rules 5), so HzCodeEditor's caret is static, as the
  web's under reduced motion (and the references, rendered that way).
- **Code editor rows.** As the code block's: zgx's `scroll_x` content is as wide as its longest line, so the row
  fills (caret row, selection, diff tints) are a layer of their own spanning the editor and staying put, the gutter
  and code scrolling sideways over them. The gutter scrolls sideways with the code, as the web's grid does.
- **Breakpoints are a list.** zgx state tables take no integer keys, so `breakpoints` is a state of line numbers (the
  web's `number[]`), not the native's `Set<Int>` as a set table.
- **Terminal is a styled view.** zgx's native `ui.terminal` element draws a live `ui.term` session, which spawns a
  shell process: a host power a UI library may not use (Rules 4), and headless it shows a placeholder. HzTerminal is
  the native's `HzTerminal`, a read-only view of lines; the web's input line, session tabs and `ansi` parsing aren't
  offered, as the native has none of them.
- **Problems groups open and close at once.** The web's file groups slide (`hz-collapsible-motion`, a height
  animation of the measured content); zgx animates no `auto` height, so a group's rows come and go at once (the
  chevron still turns, eased, as the web's). Rows are a keyed `ui.each`, so the others keep their elements.
- **The lightbulb's Tab stop.** The web's quick-fix button is `tabIndex={-1}` and faded in (`opacity-0`, shown on
  `group-hover`/`group-focus-within`); zgx has no way to take a button out of the Tab order, so HzProblemsList mounts
  it only while it shows (hover, or the row's keyboard focus): then Tab can reach it. Right on the row puts the
  keyboard on it as the native does (the tree keeps focus and the lightbulb draws the ring; Enter applies), rather
  than moving DOM focus as the web does.
- **Keyboard rows aren't scrolled into view.** The problems tree (and HzSettingsLayout's HzTree) holds focus as one
  node, as the native's `focusable` list does; the keyboard's row is state, not a focused element, so moving it
  past the viewport doesn't scroll the list (the web focuses each row, which the browser scrolls to).
- **Down from the settings search.** The web focuses the first tree row; HzTree is one focusable node whose
  selection follows the keyboard, so Down focuses the tree and the next Down selects (from the first row when the
  selection isn't among the results).

## Navigation: Tray, Toolbar, Sidebar

<!-- ZgxNavigation.NavBars: HzTray, HzToolbar/HzToolbarSeparator/HzToolbarSearch, HzSidebar. -->

- **Sidebar width change.** The web eases the sidebar's width over `--hz-dur-3` as it collapses (the native over
  0.2 s). Here the width changes at once: the rail and the wide sidebar are different row sets (the rail drops rows
  without icons and nested rows, and each row is built again with its tooltip, which zgx takes as a string, not a
  function), so a width tween would show the rail's rows in a sliding box. Upstream: a `tooltip` that follows state.
- **Rail tooltips.** The collapsed rows take `HzTooltip.props(label, { side = "right" })` (the native's
  `.trailing`), drawn by zgx's tooltip; each row is built again as the sidebar collapses, since a tooltip takes no
  function of state.
- **Space on a plain focusable row.** zgx clicks a focusable non-button node on Return only; the sidebar rows and
  the toolbar search take Space in their `on_key`, as the native and the web do.
- **The hover highlight's glide.** The web's `useGlide` moves one highlight element; here each row has its own and
  `layout_id` hands the box from row to row (off under reduced motion). No story pins it: the web Sidebar has no
  prop to pin hover, so the reference can't show it; `tests/navigation_bars.test.luau` covers it.

## Navigation: Tabs, Breadcrumbs

<!-- ZgxNavigation.NavTabs: HzTabs/HzTabPanel, HzBreadcrumbs. -->

- **Tab indicator.** The web measures the active tab's box (`useSlidingBox`) and eases `left`/`width`. A zgx ref
  gives a node's size but not its place, so the indicator's `x` is the sum of the slots before the selected tab
  (trigger and close button) and the gaps, its width the selected trigger's: both computeds eased with `ui.tween`
  (`horizon.duration.3`, `horizon.ease.out`), shown only once measured, as `HzSegmented`'s thumb, so it never slides
  in on mount or reload. Upstream: `x`/`y` on a ref.
- **Panel fade.** The web's `TabPanel` plays `hz-animate-fade-in` as it shows; here a panel shows at once (a fade
  would also play as the tabs mount, Rules 5).
- **Landmark and current page.** zgx has no `navigation` role or `aria-current`: the breadcrumbs are a `group` named
  "Breadcrumb", and the last crumb is named "<label>, current page" (the native's accessibility value).
- **Fold button tooltip.** The web's "More path segments" button sets `tooltip={false}`; `HzIconButton`'s label is
  always zgx's `tooltip`, so it shows one on hover.
- **Rows are data.** `ui.each` keeps its list as state, which holds no functions, so the breadcrumb rows are indices
  into `items` (the actions stay there) and the tab rows are the items themselves (`items` may be a state of them).

## Navigation: Accordion, Stepper, ProgressSteps, EmptyState

<!-- ZgxNavigation.NavSteps: HzAccordion, HzStepper, HzProgressSteps, HzEmptyState. -->

- **Accordion motion.** The web opens over `--hz-dur-3` and shuts over `--hz-dur-2` (`hz-collapsible-motion`). Here
  the content's place is a `layout = "height"` box with `layout_clip`, the content a `presence` whose leaving copy
  stays (an `exit` that changes nothing) while the space shuts over it, so it is cut as on the web. zgx's
  `layout_duration` is one number, not a function of state, so both ways take `horizon.duration.3`. Nothing moves
  on mount or reload; reduced motion opens and shuts at once. Upstream: a `layout_duration` that follows state.
- **Spinner.** HzProgressSteps' active node draws the web Spinner's arc still: the web turns it forever, and nothing
  here may run while idle (Rules 5); the arc is the web's at rest (the references are rendered with reduced
  motion, where it rests at the same angle).
- **Mount slide-ups.** The web's EmptyState and the Stepper's first card play `hz-animate-slide-up` as they mount;
  here only a change of step slides the new card up (a `presence` `enter`), nothing plays on mount.
- **`expanded` isn't in the test tree.** zgx's `app:tree()` prints `checked`, `disabled`, `pressed` but not
  `expanded`, so the accordion tests check the open values and the content shown, not the header's state.

## Navigation: Tree, TrackList, SessionList

<!-- ZgxNavigation.NavLists: HzTree, HzTrackList, HzSessionList. -->

- **A group opens at once.** The web's Tree wraps each group's rows in a Radix Collapsible that grows open over
  `--hz-dur-3` and shuts over `--hz-dur-2` (`hz-collapsible-motion`). Here the visible rows are one flat keyed
  `ui.each` (what keeps every other row's element as a group opens), so a group's rows are inserted and removed in
  place at once; the chevron turns with `horizon.duration.1` as the web's `hz-transition` does. An `each` `enter`
  growing the new rows would also play on rows a reload or a changed `nodes` list brings, and nothing may move on
  mount or reload (Rules 5). Upstream: an `each` `enter` that plays only for rows a write inserts.
- **The list holds focus, not the row.** The web's rows are roving tab stops (`tabIndex`, `useRoving`); the native's
  lists are one focusable view drawing the ring on the current row. zgx's `focus_group` would move real focus among
  focusable rows, but not by the tree's rules (Right enters, Left goes to the parent, selection follows focus,
  typeahead), so the three lists follow the native: the list is the one Tab stop, its `on_key` applies the
  native's rules (`HzTree.Keyboard`, `roving.luau`), and the keyboard's row draws `control.ring` itself. Assistive
  technology hears the list and each row's `role`, name and `selected` state; the current row isn't announced as
  focus moves. Upstream: an `active_descendant` (ARIA's `aria-activedescendant`) for a focused container.
- **Tab focus and click focus.** zgx's `on_focus` doesn't say whether a key or a press moved focus, so a list
  shows its ring as it takes focus and a click on a row clears it in the same frame (the web's `:focus-visible`).
- **The glide.** The web measures the hovered row and eases one highlight's `transform` and `height`
  (`useGlide`). Here each row shows the `key` material under itself while it is the lit row, all sharing one
  `layout_id`, so the new one starts at the last one's box and moves to its own over `horizon.duration.2` with
  `horizon.ease.out` (a hidden highlight appears in place; reduced motion turns the move off).
- **Deleted rows.** The web strikes the whole row (`line-through` on the row: label, meta, badge); here, as the
  native, only the label (a `ui.rich` of `strike` spans).
- **The working session's dot.** HzStatusDot draws no pulse (Feedback and data, below: the web's ring is a loop,
  and idle costs nothing here), so a thinking or acting session's dot is the steady tone dot, as the reference
  (shot with reduced motion) shows it.

## Display: badges, avatars, chips, metrics, caret

<!-- ZgxDisplay: HzBadge, HzAvatar, HzAvatarStack, HzFileIcon, HzStatusPill, HzResourceChip, HzAttachmentChip,
HzProgressBar, HzStat, HzDeltaPill, HzSparkline, HzCaret. -->

- **No pictures from the network.** The web Avatar's `src` and ResourceChip's `avatarUrl` load remote images; the
  library fetches nothing (Rules 4), so avatars draw initials (or the Bot glyph) and chips their monogram.
- **Mount animations.** The web Sparkline draws its line in over 600 ms as it mounts and AttachmentChip pops in
  (`hz-animate-pop-in`); nothing animates on mount here (Rules 5). HzSparkline's `animate` draws a fixed-width line
  in when its data (a state) changes; a chip appears at once.
- **StatusPill's `ai` text.** The web's `hz-ai-shimmer` is a gradient clipped to the text, swept forever; zgx text
  takes one colour and nothing may loop at rest, so the label is `ai_text_2`, the gradient's middle. Upstream:
  gradient text fills (theme tokens as stops).
- **Icon strokes.** StatusPill's icons are drawn at `strokeWidth={1.8}` on the web; `icons.luau` holds each glyph at
  the web Icon's 1.6, so they are 0.2 lighter.
- **Sparklines are SVG, not a canvas.** A canvas resolves its `"$token"` colours in the app's theme, not a `theme =`
  scope around it (a light story drew the dark scheme's greens), while an SVG's `tint` follows the scope. So
  HzSparkline draws its area, line and dot as SVG markup rebuilt from the data and width, each layer tinted with
  its tone (opacities in the markup); the AI line is `ai_1` with `ai_2` and `ai_3` laid over it fading in along x,
  which composes to the web's three-stop gradient. Upstream: canvas tokens resolved in the canvas's scope.
- **Indeterminate sweep and syncing turn.** HzProgressBar's indeterminate fill and HzStatusPill's syncing icon move
  as long as they show (they say work is under way, as HzButton's spinner); they rest under reduced motion, and
  no gallery story shows them (the gallery must idle).
- **No progress role.** zgx has no `progressbar` role (and `value`/`min`/`max` belong to sliders), so HzProgressBar
  is an image named with its reading ("Upload, 62 percent", "Progress, in progress"), what the desktop's
  accessibility value says. Upstream: a `progressbar` role, or `ui.progress` taking its fill's shape.
- **The caret's line.** The web's caret is an inline-block on the text's line; zgx's text runs take no inline
  boxes, and a row aligned on the baseline puts a box without text at the text box's bottom, not its baseline. So
  HzCaret is a line box of its text's step beside the text, the bar placed from Inter's ascent and descent as
  Chrome places a baseline (`horizon.caret.top.*`, generated from harness/fonts/Inter-Regular.ttf, as
  horizon-native's HzCSSLineMetrics); with `fonts = "geist"` it sits up to a point off. Upstream: a box's baseline
  in row alignment, or inline boxes in text.
- **Initials.** Words split on what isn't an ASCII letter or digit, any non-ASCII byte counting as a letter (Luau
  patterns are bytes), and only ASCII letters are upper-cased; the web splits and upper-cases Unicode letters.

## Agent cards: Question, DecisionCard, ReviewFinding (ZgxBig)

- **Narrow layout.** The web's `@container` / `@max-[32rem]` classes are zgx container queries on the card's outer
  box (`container = true`, `queries` at `max_width` 511.5), so the narrow layout follows the column the card is in,
  as the web's does, with no script. A query restyles a node but can't swap a component's size, so the controls that
  change size (Send answer, Confirm, the finding's actions) are built twice, one shown wide and one narrow.
- **AI text.** "★ Recommended" (`text-hz-ai`, a 110° gradient of ai_text_1/2/3 clipped to the glyphs): zgx's
  `text_gradient` takes literal colours only, so the text paints through a layer shader (`agent_thread.luau`
  `AI_TEXT`) recolouring its glyph coverage along the same gradient line from theme tokens (`layer_params`, driven
  with its clock off so every row binds; Materials, above). Static.
- **Strike colour.** zgx strikes a run through in its own colour: a settled finding's title (web
  `decoration-hz-fg-subtle`) is struck in its fg_muted, a removed fix line (`decoration-hz-danger/60`) in each
  token's syntax colour. Upstream: a span `strike_color`.
- **Narrow code fade.** The web fades a narrow card's code at its right edge (`mask-image: linear-gradient(90deg,
  #000 85%, transparent)`); zgx's `mask_gradient` takes literal colours, which the library may not hold (Rules 3),
  so the narrow code ends at the block's edge unfaded. Upstream: theme tokens (or a plain alpha ramp) in
  `mask_gradient`.
- **Announcements.** The web announces "Fix applied", "Finding dismissed", "Finding reopened" and "Copied" through a
  visually hidden `role="status"` (native: `AccessibilityNotification.Announcement`); zgx has no hidden live region
  or announcement call a library may make, so the state change is read from the controls themselves (the settled
  row's label, Copy's label turning "Copied").
- **Focus after an action.** The web moves focus back to the card after Apply fix, Dismiss, Reopen and opening
  another finding (`refocus`); here focus stays where the press left it (the row or button, which may leave with
  the card). The reply field takes focus as it opens (`auto_focus`, `el:focus()` on mount).

## Agent: Review — DiffReview, WorkflowGraph, InsightCarousel (ZgxBig.ZgxReview)

- **Strike colour.** The web strikes a removed line's text (after its indentation) and a rejected receipt in
  `decoration-hz-danger/60`; zgx's `strike` takes the text's own colour, so the line is each token's syntax colour.
  Upstream: a strike colour on spans.
- **Focus within.** The web shows a hunk's Reject / Accept on `group-hover` and `group-focus-within`; zgx has no
  focus-within style, so the hunk keeps a state from the `on_focus`/`on_blur` its buttons and rows send up.
- **Running edges and shots.** The web flows the dashes into a running node forever (`hz-animate-flow`) unless
  motion is reduced; here an `anime` loop moves the dash offset while a node runs and motion isn't reduced, and the
  harness (shots and rules) runs under reduced motion, as the web references are shot, so the gallery idles.
- **The AI ring.** A running node's `hz-ai-ring` is a 1px ai_1 → ai_2 → ai_3 gradient border at 80%; zgx borders take
  one colour, so it is `depth.ai_ring` (ai_2 at 80%), as HzComposer's busy ring.
- **The node's status dot** sits on the middle of the label's line, where the web sets an inline 8px dot on its
  baseline (under a point higher). The dot grid is drawn as canvas circles at the web's tile centres.
- **No edge fades.** The web fades the graph's clipped sides while it scrolls sideways (a mask on the scroller); here
  a wide graph just clips at the well's edge.
- **Carousel dots** change width at once (the web's `hz-transition` eases them); the page itself rises in.

## Feedback and data: Banner, InlineAlert, ErrorCard, PropertyGrid, Timeline, StatusDot, DataGrid, ResourceTable (ZgxFeedbackData)

- **Live loops.** The web pulses a ring around live StatusDots (running, ai, syncing) and Timeline's active node
  (`hz-animate-ring-pulse`, infinite), sweeps DataGrid's loading skeletons (`hz-animate-skeleton`, infinite) and
  shimmers a syncing ResourceTable row once as it appears. Idle costs nothing and nothing animates on mount here: no
  ring is drawn, skeleton bars are the flat `hover_2`, no shimmer. (The web references are shot with reduced motion,
  where the ring and shimmer don't show either.) Upstream: nothing; a host wanting the pulse opts in.
- **Mount animations.** DataGrid's rows fade in (`hz-animate-fade-in`) and Timeline's events slide up
  (`hz-animate-slide-up`) as they mount; nothing animates on mount here (CONTRACT.md, rule 5). Timeline's live list
  has no `enter` either: zgx's `each` with `enter`/`exit` builds rows by its motion path, which neither rebuilds a
  two-parameter row nor gives a three-parameter row its item state, so an event's status change would not show.
  Upstream: give `each` rows with motion the same live-row path.
- **Disclosure height.** ErrorCard's stack trace and PropertyGrid's groups open and close with the web's height
  transition (`hz-collapsible-motion`); here the chevron turns (`horizon.duration.1`) and the content shows at once.
  Upstream: animate `h` to and from `auto`.
- **Separator role.** DataGrid's resize handle is `role="separator"` on the web; zgx has no separator role (a slider
  needs a finite range), so it is a labelled focusable ("Resize Test") that Left/Right step.
- **Grid rows are options.** The rows are `role = "option"`, not `row`: `ui.list { keyboard = true }` moves focus
  only onto rows that are options or list items (`compose_virtual_keyboard.rs`), and any other row sits in an item
  of the list's own that takes the keys. Upstream: let a `row` (grid row) take the list's focus itself.
- **Sideways overflow is measured.** zgx's `scroll_x` sizes its content by the content alone (no `100%`, no `grow`
  reaches it), so the grid's content width is `max(viewport, columns' minimum)` from a ref on the viewport: on the
  first layout the rows are the minimum wide for a frame. Upstream: let a `scroll_x` child fill the viewport
  (`min_w = "100%"`).
- **Header blur.** The sticky header is the panel at 90% (`horizon.depth.grid_header`) without the web's
  `backdrop-blur-sm` over rows scrolling under it (it never shows in the stories).
- **Negative margins.** The web's `-mx-1.5` on a sortable header and `-ml-1.5` on an editable property are
  transforms here (`x`), as HzToast's are: the design lint refuses a negative margin token.

## Overlays: Dialog, Popover, Tooltip, Menu, DropdownMenu, CommandPalette, ModelPicker, Select, SplitButton, ButtonGroup (ZgxOverlays)

- **Opening motion.** The web's `hz-overlay-motion` (pop in over `--hz-dur-2`, out over `--hz-dur-1`) and the
  dialog scrim's fade are zgx's own: its modal and popover panels appear as zgx draws them (no script-driven
  motion on open), and the scrim's `backdrop-blur-[2px]` isn't drawn (as HzSheet's, Composite above).
- **Tooltips can't be pinned open.** zgx's `tooltip` opens on hover and keyboard focus only: the native
  `isPresented`/`isEnabled` binding has no zgx equivalent beyond leaving the tooltip off (`is_enabled = false`).
  Mocks and stories show `HzTooltip.Bubble` alone. Hover cards (the web's HoverCard) are `HzTooltip.card(node)`,
  zgx's interactive tooltip.
- **`build` needs a state `open`.** zgx's popover `build` reads `open` as a state (`built_on_open` calls
  `open:get()`), so a function there fails; HzMenu keeps a state per submenu in step with the open one.
  Upstream: wrap a function `open` as the modal path does.
- **Submenu placement.** A submenu opens beside its row, 4 off (Radix `sideOffset`), its top at the row's: zgx's
  placement has no `alignOffset`, so the web's `-8` (rows lining up across the trays' padding) isn't applied.
  It opens as the pointer reaches its row, without Radix's 100 ms rest.
- **Context menus.** `hzContextMenu` hears zgx's `context_menu` (secondary click, Shift-F10, the Menu key) and
  draws its own HzMenu in a popover anchored to an empty box at the pointer: zgx's own context menu takes
  `context_menu_style` as plain values, which the design lint refuses.
- **⌘K.** zgx takes `ui.command` only at a script's top level, so the palette's hotkey is
  `HzCommandPalette.hotkey(open)`, which the app calls there (the web registers it from the component).
- **Attached groups.** The `-ml-px` overlap of an attached HzButtonGroup is a transform (`x`, a point per
  place): the row keeps those points at its end. The hovered or focused button isn't raised over its
  neighbours (zgx's interaction styles take no `z`).
- **Initial focus.** HzDialog opens with its panel focused (never the close button); the web's first field
  takes focus itself where a field sets `autofocus`.
- **Select height.** The list is as tall as its options, at most the window (zgx's popover), not the web's
  available-height scroll with the highlight kept in view.

## Agent: Blueprint (ZgxBig.ZgxBlueprint)

- **Edges, grid and legend are tinted SVG, not a canvas.** A canvas resolves its `"$token"` colours in the app's
  theme, not a `theme =` scope (a light story drew the dark scheme's `line_strong`; Display, above), so the edges are
  three SVG layers in `currentColor`, each tinted (off: `line_strong`; past and next: accent, next at the web's 45%
  stroke opacity; current: accent), their markup rebuilt from the layout's path data (`blueprintLayout.ts`'s
  `roundedPath`, the same `d`) as the step changes. The dot grid is an SVG pattern (a 1-radius dot mid-tile every 16
  at 80%), the legend's samples small SVG lines (horizon-native's dashes: async 3 3, dependency 2-point dots).
  Upstream: canvas tokens resolved in the canvas's scope.
- **The current edge's glow** is a `drop_shadow` on its own layer (`depth.bp_glow`, the web's `drop-shadow(0 0 4px
  accent 70%)`), so the current edge draws over the others where the web draws edges in layout order.
- **Marching dashes.** The current edge's dashes march (offset −10 a 0.8 s, motion.css `hz-flow`) through an
  `anime.animate` of a state the current layer's markup reads: its SVG is rebuilt every frame while it marches (the
  web animates `stroke-dashoffset` in the compositor). It runs only while a step is current and reduced motion is
  off; its effect cancels it as either changes or the Blueprint goes, and the gallery (reduced motion) idles.
  Upstream: an animatable dash offset on a path, or a `ui.loop` binding a canvas or SVG can read.
- **The current step's ring.** CSS clips a box-shadow under its box; zgx fills a shadowed box with no fill, so the
  ring and halo (`depth.bp_ring`) are a shadowed surface box laid under the node: an external (clear) node's lit
  interior shows the surface, not the canvas under it.
- **Dashed borders.** Groups past the first level, external nodes and ports take `border_dash = { 4, 4 }`; Chromium
  spaces a 1px dashed border by its own rule, so the dashes fall a point or two apart from the web's (within the
  bar).
- **Chips centred on their point.** zgx has no `translate(-50%)`: an edge chip sits centred in a 400-wide box (no
  pointer, no accessibility) placed on the chip's point.
- **Tab stops.** The web keeps a single roving Tab stop over nodes and group labels; here each node and label is
  focusable, so Tab visits each in turn. Arrow keys move between them as the web's do (nearest ahead, twice the
  distance across), and the focused one is revealed.
- **Full screen** is the same diagram, its bindings shared, on a `ui.modal` 24 in from the window's edges (the
  native presents a sheet; zgx has no element full-screen API). Escape closes it.
- **Pinch** zooms through `on_pinch` (macOS trackpads); touch pointers' two-finger pinch on other platforms isn't
  heard.

## Inputs (ZgxInputs)

- **Choice marks:** the web draws the checkbox's tick and dash in (a stroke dash offset over 180 ms); zgx's `svg` has
  no stroke animation, so they fade in over `horizon.duration.2`. The ink fill is a layer over the well that fades
  (a fill shader's colours can't follow state, Materials above). The radio's dot scales in with `horizon.ease.spring`.
  zgx's `checked` is a boolean, so an indeterminate checkbox reads as checked, not "mixed", to assistive technology.
- **Slider:** custom thumbs (`role = "slider"`, `keyboard = true`), not zgx's `ui.slider` (its thumb and rail can't take
  the keycap and well looks). The value bubble shows while dragging and after keyboard focus (a thumb focused without
  a press): zgx has no `:focus-visible` event. The 110% grow switches at once (interaction styles take no transition).
- **Tag input suggestions** open in a popover at the input's caret (`at_caret`), the one zgx popover that leaves focus
  in the field, not under the well's left edge; new chips don't pop in.
- **File drop:** drops are zgx's own (`on_file_drop`, `on_file_hover`), browsing is `ui.open_files` (filters from
  `accept`'s extensions; media types like `image/*` are dropped). The dashed border is `border_dash = { 3, 3 }`
  (Chromium's 1px dashes); the `dragging` pop-in isn't drawn; zgx has no progressbar role, so the bar is a `status`
  read as its percentage.
- **Number field:** the well is the `spinbutton` (value, min, max, step for assistive technology) holding a textbox.
- **Link:** the text is a `ui.rich` link span (`href` opens through the system, Open/Copy Link menu); its keyboard
  focus look is zgx's link focus, not `hz-focus-ring`.
- **Text area:** a press on the well's padding doesn't focus the text (zgx has no `focusField` equivalent short of a
  ref focus on every press).

## Agent: chat and agent state (ZgxAgent)

- **Markdown parser.** HzMarkdown ports the web's own Markdown-lite parser (as the desktop's does), not zgx's
  CommonMark `ui.markdown`: the same blocks, spans, safe-URL rule (R85) and streaming fix-up on every platform. Its
  blocks are a keyed `ui.each` by place, so a streamed chunk builds only the block it lands in (tested: the blocks
  before it keep their nodes); the text is parsed again per chunk in Luau (no incremental parser), which is linear in
  the reply.
- **Spans take values.** A `ui.span`'s `font`, `text_size` and `weight` don't resolve `"$…"` tokens (a token there
  reads as a family name), so inline code and bold resolve `horizon.font.mono`, `text.sm.size` and `weight.semibold`
  with `ui.theme.get` as they are built: a `HzTheme.setup { fonts = … }` after mounting reaches them on the next
  build. Upstream: tokens in span styles.
- **Stream tail.** The web's `hz-stream-tail` masks the last 3.5em of the text from opaque to clear; zgx has no mask
  on a run of text, so the last seven characters step down in alpha (`horizon.depth.tail.*`, `.tail_muted.*`), the
  caret solid after them. The inline caret is an 18-square icon span with the 2 × 16 bar at its left (zgx centres a
  span's icon on the line: about a point lower than the web's baseline-hung bar); the waiting caret (no text yet) is
  HzCaret, which blinks.
- **AI shimmer.** `hz-ai-shimmer` (a moving gradient clipped to text) is one colour here, halfway between fg_muted and
  ai_text_1 (`horizon.depth.shimmer`): `text_gradient` stops take no theme colours (Materials, above). The thought
  trace's sparkle turns and the agent avatar's ring pulses (two `ui.loop`s in Rust) only while live, and rest under
  reduced motion or static rendering.
- **Entrances.** The web's slide-up, pop-in and drawn check on a step or message as it mounts or changes aren't
  drawn (nothing animates on mount); disclosures (thought trace, tool runs) show and hide at once, their chevrons
  turning over `horizon.duration.1`.
- **Message actions.** Copy / Retry / rating show while the pointer is over the assistant's turn; zgx has no
  `:focus-within`, so they don't appear for keyboard focus alone (they stay focusable).
- **Context meter card.** The compact meter opens the full one in zgx's interactive tooltip (hover after
  `horizon.tooltip.delay`, or focus); a tooltip can't be pinned open, so the native's `is_presented` isn't offered.
- **Chat thread.** It follows new content with the scroll view's `follow`; "Jump to latest" sets the offset at once
  (the web scrolls smoothly).

## Web overlays: ConfirmPopover, HoverCard, SelectionToolbar, ContextTray, Collapsible, Loader, Skeleton (ZgxWebOverlays)

- **Entry motion.** The web pops the confirm popover and hover card in (`hz-overlay-motion`), the selection
  toolbar in (`hz-animate-pop-in`) and the context tray's cards in one after another (40 ms apart): here they
  appear as zgx draws them, since nothing animates on mount (and zgx's popover and tooltip take no script motion;
  Overlays, above).
- **Hover card.** Built on zgx's interactive tooltip: it leaves after zgx's own grace for crossing between trigger
  and card, not Radix's `closeDelay` of 150 ms, and it can't be held open from outside (the web's `open`), as
  tooltips can't (Overlays, above). Its trigger must take the pointer (a button, a chip with an `action`): a bare
  text doesn't, and never shows it.
- **Collapsible.** One duration both ways (`horizon.duration.3`): the web shuts faster (`hz-collapse` over
  `--hz-dur-2`), but zgx's `layout_duration` is one number (as HzAccordion's, Navigation above).
- **Context tray.** The web reveals Pin and Remove on `:hover` and `:focus-within` with a transition; zgx has no
  focus-within style and its interaction styles take no transition, so each card follows its own hover
  (`on_hover`) and its buttons' focus (`on_focus`/`on_blur`), and shows or hides them, lifts and deepens its shadow
  at once.
- **Busy text and the skeleton sweep.** `text_gradient` and `gradient` take no theme colours (Materials, above), so
  the loader's label and the skeleton are shaders over theme tokens: the label a layer shader recolouring its
  glyphs (`hz-shimmer-text` / `hz-ai-shimmer`'s stops, sizes and periods), the skeleton a fill shader
  (`hz-animate-skeleton`'s). Their rest poses (the gallery's, reduced motion's) are the web's exactly (the stories
  score 0.3% and 0.00%); moving, the skeleton's CSS `ease-in-out` is a smoothstep (the shader has no cubic-bezier
  solver), and both run phase-shifted so their clock's time 0 is the rest pose. The skeleton draws nothing until its
  shader is ready (once per run, 70 to 360 ms on macOS): its fill is translucent, and a `bg` under it would double it.
- **Loader stagger.** Each bar and dot owns its loop (`anime.animate` with the web's `animation-delay` as `delay`,
  `loop`, `alternate`), cancelled with it; zgx's `ui.loop` takes no delay.

## Web inputs: Combobox, InlineEdit, InlineSuggestion, ShortcutInput, ColorSwatchPicker, Pagination, Counter (ZgxWebInputs)

- **Combobox tray placement.** The tray is zgx's `at_caret` popover (the one popover that leaves focus in the
  field), so it opens at the input's caret rather than under the well's left edge; a tray long enough to scroll is the
  well's width (a zgx `scroll` takes no width from its content). The `combobox-open` story shows the tray alone
  (`HzCombobox.List`) under a closed combobox.
- **No textbox or navigation role.** zgx's roles have neither: HzShortcutInput is a focusable `group` named by its
  label (holding the keys' label or the placeholder), HzPagination a `group` labelled "Pagination". The recorder
  takes every key with `capture_keys`; a modifier pressed alone reaches no `on_key`, so the held modifiers come from
  `ui.modifiers`.
- **Recording pulse.** The web's `hz-ring-pulse` box shadow (0 to 6 spread) is an accent layer behind the well
  scaled out by `6` a side and faded (three `ui.loop`s), at rest under reduced motion or `horizon.static`.
- **Inline edit width.** The web sizes the input in `ch`; here a hidden run of zeros in the field's own font
  (`max(length, 6) + 2` of them) sizes it, which is the same measure.
- **Inline suggestion.** The AI ring is the 1-point `depth.ai_ring` border (as the composer's), the ghost bar the AI
  gradient shader; the key-hint tray shows at once (the web pops it in). Ghost lines are italic: Chromium has no
  JetBrains Mono italic and slants the upright face, zgx draws the italic face the system offers (or its own
  synthesis), so their glyphs differ (below).

## Web data: ChangeTable, FilteredTable, Minimap, AgentLiveView, Stack, Inline, Divider, ScrollArea (ZgxWebData)

- **No `separator` or `table` role.** zgx's roles have neither: HzDivider's plain lines are decorative
  (`aria_hidden`), a labelled one a group named by its label; HzChangeTable is a `grid` of rows, cells and column
  headers, each field cell named with its change (the web's VisuallyHidden). Upstream: `separator`, `table`.
- **Strike-through is a span's.** zgx strikes runs, not texts, so a struck before-value is a one-span `ui.rich`.
- **Dashed divider.** The web's `border-dashed` takes Chromium's pattern; HzDivider dashes 3 on, 3 off (its 1-pixel
  pattern, a literal: no token holds a browser's dash).
- **Filter chips.** zgx has no `ch` unit: a hidden "0" in the chips' type is measured once and the value input is
  `max(len, 5)` of it wide. A keyed `each` box stretches across its parent and takes no width of its own, so the
  chips sit in a row of their own (as wide as they are, wrapping inside it) before "+ Filter"; the web wraps chips
  and button as one run. zgx has no `:focus-within`: the chip's glow follows its input's focus. A chip added from the
  menu takes the keyboard a `horizon.duration.2` after the menu closes (once the menu has handed focus back to its
  trigger), where the web's `onCloseAutoFocus` redirects it.
- **Scroll area.** zgx's own scrollbar, styled (`platform = false`, a 6-point pill 2 from the edge, no track,
  `fg` at 20%/35% through a scoped `scrollbar.thumb` / `.active`), shown while the pointer is over the area (`hint`)
  or as it scrolls, lingering 600 ms (Radix's `scrollHideDelay`) and fading over `horizon.scroll_area.fade`. One
  axis a view (`horizontal = true` for `scroll_x`), where Radix offers both bars on one viewport.
- **Live view.** The live ring is `hz-ai-ring`'s 110° three-stop gradient as one colour (`depth.ai_ring`, ai_2 at
  80%, as the composer's): border colours take no gradient. The mock browser's cursor walks `hz-cursor-path` only
  outside the gallery (`horizon.static`) and reduced motion; while it walks, its place is a function of an eased
  state (a script call a frame), as the tab thumb's. A new log entry slides up as it arrives (not on mount or
  reload); the polite announcement is a transparent 1-point live text (no visually-hidden in zgx). The log scrolls
  in an HzScrollArea (the web's native `hz-scrollbar`) and isn't scrolled to its end as entries come (`follow`
  started it scrolled at mount, which the web doesn't).
- **Minimap.** Blueprint's minimap is another thing (the diagram's boxes and the view, pressable), so HzBlueprint
  keeps its own; HzMinimap is the code editor's (`HzCodeEditor` doesn't show one, as the native).

## A2UI renderer (ZgxA2uiCore)

- **No player.** zgx has no video element and its `audio` feature is off by default, file-only and without controls:
  Video and AudioPlayer draw a row naming the media (its description, or "Video · host") with an "Open" link
  (HzLink: the system's handler opens it), where the web draws `<video controls>` / `<audio controls>`.
- **No network.** Image draws `data:` URLs (`ui.decode_image`) and relative paths; an `http(s)` URL draws a still
  stand-in (the image glyph on the inset fill, the variant's box, named by `description`). A host that fetches can
  hand pictures over as `host:<name>` images.
- **The system's locale.** DateTimeInput shows the locale's short form as Chromium's input does (`24.12.2026`), but
  zgx gives scripts no reading of the system's locale: it comes from the host (`ui.shared("horizon.a2ui.locale")`) or
  the app's locale files (`ui.locale`), else en-US. Chromium also pads each date field by 1px a side (the web's
  `24.12.2026` is about 6px wider) and opens its picker.
- **Text in Markdown** (a Text matching the web's markdown hint) draws HzMarkdown, whose ink is fg; the web's
  `text-inherit` takes the surroundings' (muted in a tab panel). Body Text inherits as the web's does.
- **Button labels** are HzButton titles (the size's type, text.base at md); the web draws the child Text's view
  (text-hz-md) inside the button.
- **Modal triggers.** zgx gives a click to the innermost handler, so a Button trigger opens its Modal through a
  context the Modal provides (the button's own action runs too, as on the web); a non-button trigger opens it from
  the wrapper's click.
- **Reloads** run the app script again: a session is rebuilt from the messages the app replays. With an `id` it
  keeps the user's edits (a journal replayed in place, API.md "Reloads"); focus and the caret are lost, as on any
  zgx reload, and a replay of other messages than the recorded ones starts fresh (a pending call may be asked again).
- **Conformance skips** (21, each with its reason in tests/fixtures/a2ui_conformance.luau): horizon-gpui's 12, plus
  v0.9-only cases. `rpc_functions.yaml` (`handle_rpc`, host-registered test functions) is not run, as in horizon-gpui.
<!-- A2UI structure (A2uiZgxStructure): PropertyGrid, Timeline, Tree, ResourceTable, DataGrid, ProgressSteps, Accordion, Stepper -->
- **Props read once.** Hz props read at build (DataGrid `columns`, `selectable`, `resizableColumns`, `stickyHeader`,
  `density`, `maxHeight`; Tree `indentGuides`; PropertyGrid `collapsibleGroups`; ProgressSteps `orientation`;
  Accordion `items`/`type`/`variant`; Stepper `steps`/`children`) rebuild the component when the agent changes them,
  so its local view state (sort, dragged widths, open groups and sections, the Tree's open folders) starts again;
  React keeps it. Rows, items, nodes and steps sent as data change in place, as on the web.
<!-- end A2UI structure -->
<!-- A2UI display (A2uiZgxDisplay): Badge, Tag, ResourceChip, Avatar, AvatarStack, StatusPill, DeltaPill, Stat, Sparkline, ProgressBar, InlineAlert, Banner, EmptyState, ErrorCard -->
- **Tag** is the web's neutral chip (hover_2, muted `text.sm`, the `cat-N` dot, the icon, a 14 round "Remove <label>"
  button) composed from tokens in the renderer: HzTag is a status label in a tone, with neither categorical dots nor a
  remove button.
- **Remote pictures.** Avatar `src`, AvatarStack people's `src` and ResourceChip `avatarUrl` are not drawn (no
  network): the initials / monogram stand in, as HzAvatar and HzResourceChip do (Display, above).
- **ProgressBar's label row** (label muted, rounded percent subtle and tabular, 6 over the bar) is composed in the
  renderer: HzProgressBar is the web's bar without it. The catalog's `ink` tone is HzProgressBar's `neutral`; the bar
  is a role image ("Indexing, 30 percent"), zgx having no progressbar role.
- **Props read once** (Badge, Tag, ResourceChip, Avatar, AvatarStack, StatusPill, DeltaPill, Stat, InlineAlert,
  EmptyState) rebuild the component when they change: drawn at once, as the web's re-render. ProgressBar's value and
  Sparkline's data follow in place, so the fill eases and the line draws in on a change, never on mount. Banner's
  dismissal and ErrorCard's open trace live in the instance and outlive a rebuild.
<!-- end A2UI display -->
<!-- A2UI controls (A2uiZgxInputs): Tray, IconButton, ButtonGroup, SegmentedControl, Link, FormField, TextArea, NumberField, RadioGroup, Switch, Select, TagInput, FileDrop -->
- **NumberField `mono`** draws the number in the mono face (HzNumberField `mono`), as the catalog describes it;
  horizon-ui's NumberField takes the prop and draws its sans (`mono: _mono`), as horizon-gpui's renderer does.
- **TextArea `autoGrow: false`** fixes the area at `minRows` lines (it scrolls past them); the web's textarea keeps
  its `rows` and the user's resize handle.
- **FileDrop** sends `{files: [{name, size, type}]}` as the web does, with zgx's `File` type (empty when unknown).
  `accept` filters the dialog by its extensions only: media types (`image/*`) aren't enforced.
- **Props read once** (labels, options, placeholders, sizes, `minRows`…) rebuild the control when the agent changes
  them, so an input being edited loses its focus and caret then; values, checks, `disabled`, `selected`, `loading`,
  FileDrop's `status` and `progress` change in place.
<!-- end A2UI controls -->
<!-- A2UI agents (A2uiZgxAgent): Markdown, CodeBlock, ToolRun, PlanChecklist, PermissionPrompt, DiffReview, DecisionCard, AgentStatus, TokenUsage, WorkflowGraph, InsightCarousel, Blueprint, Question, ReviewFinding -->
- **CodeBlock `wrap`** has no effect: HzCodeBlock's lines never wrap (long ones scroll sideways, the web's default).
  `filename` shows the generic file glyph where the web draws the file kind's icon, and the diff tints follow
  `language: "diff"` (or `variant: "diff"` with no language), where the web tints `variant: "diff"` lines alone.
- **DiffReview** colours each file by HzDiffReview's file-kind languages; the web's renderer maps extensions itself
  (`ts`, `kt`, `go`, `rs`, `py`, `json`, `sh`…), so a kind outside both tables reads plain on one side only.
- **Props read once** (titles, options, items, nodes, flows, insights, a ToolRun's `call`, AgentStatus and
  TokenUsage numbers, PermissionPrompt's `action` and `decidedNote`, the DiffReview files' hunks) rebuild the
  component when the agent changes them, so it loses its focus and local state then (a DiffReview's view, a
  Question's opened rows, an InsightCarousel's page); two-way values (`value`, `status`, `active`, `flow`, `step`,
  `level`, Question `otherText` and `moreText`, hunk statuses), `thread`, `findings`, `streaming`, `disabled` and CodeBlock `applied` change in place.
<!-- end A2UI agents -->

## Lint

- `zgx lint a b` lints each path as an app of its own, and an app's `zgx.json` packages aren't read: linted alone,
  the gallery names `horizon.*` tokens nothing in it declares. So the library is linted alone (`zgx lint horizon`,
  what an app vendors) and with its users as one app (`zgx lint .`: library, gallery, tests). Upstream: let the lint
  read a `zgx.json`'s packages.
- The static `zgx lint` checks token names, kinds and reactivity, not raw values. Raw colours, spacing, radii, type
  and shadows are caught at run time by the design lint (`ui.theme.strict`): the gallery runs with `"error"`, and
  `harness/tests/rules.rs` mounts every story in both themes and finds no warning. The design lint sees only what
  mounts and leaves widths, heights, border widths, opacity and transforms alone (zgx has no tokens for them), so
  `rules.rs` also reads `horizon/`'s sources: a number but 0 and 1 needs an `hz-literal:` comment saying why, and a
  colour string fails (CONTRACT.md, Rules 3). The library sizes controls with `horizon.size.*` tokens
  (`h = "$horizon.size.control_md"`); a story's free layout widths are numbers (stories aren't the library).
- `horizon.font.*` is declared from a table chosen at run time (`fonts`), so the lint treats that group as open and
  doesn't check its kind.

## Stories over the bar

Every story over the 3% bar on macOS (Metal) or Linux (Mesa's llvmpipe, CI's second job), with its measured cause.
A story is listed while it is over the bar on either platform; the rest of the suite is within it on both
(docs/Fidelity.md).

| Story | macOS (dark / light) | Linux llvmpipe (dark / light) | Cause |
| --- | --- | --- | --- |
| `run-control` | 5.45% / 5.29% | 5.30% / 5.29% | measured: the web's chips start 4 points further right: RunControl's first flex child is an empty polite live region (`role="status"`, its text visually hidden), and the row's `gap-1` follows it; HzRunControl has none, as the native. Shifted by those 4 points, tints, dots, the building bar, buttons and labels line up |
| `status-bar` | 3.49% / 3.17% | 4.29% / 3.81% | measured: every item and text run lands within a device pixel of the web's on both axes; the diff is glyph rasterization (zgx's against Chromium's) in a 30-point strip that is mostly `text.sm` labels (more so on Linux) |
| `status-bar-progress` | 2.99% / 2.73% | 3.69% / 3.28% | as `status-bar`, with the progress label; the bar's track and fill match. Under the bar on macOS, over on Linux |
| `editor-tabs` | 3.04% / 3.10% | 3.02% / 3.11% | measured: labels, icons, dots, pins and the selected keycap line up to the device pixel; the diff is glyph rasterization of the `text.base` labels in a strip that is mostly text, and the preview tab's italic label (synthesized on both sides, each its own way) |
| `streamed-answer` | 3.96% / 3.70% | 4.03% / 3.77% | measured: Chromium grows the line holding the caret (an inline block) and the code run (another font), so every later line sits 2 device pixels lower than zgx's (Type, above); shifted down 2 device pixels the story scores 1.3%. Also the tail's seven stepped characters against the web's continuous mask |
| `caret` | 2.98% / 3.02% | 3.17% / 3.19% | measured: Chromium grows the caret's line for the inline bar (Type, above), so the text sits 2 device pixels lower than zgx's; shifted down 2 device pixels the story scores 1.8%. The caret's x, height and place on the baseline match |
| `review-finding-narrow` | 2.88% / 2.94% | 3.62% / 3.68% | glyph edges of 11 px JetBrains Mono over tinted rows (as `code-block`), the code's right-edge fade not drawn (Agent cards above), the line numbers without the baseline correction (Type, above), and the three actions sized by their labels rather than equal thirds (HzButton `tall`, Agent cards). Under the bar on macOS, over on Linux |
| `inline-suggestion` | 4.15% / 4.31% | not measured | measured: the ghost lines (4–7) are italic; Chromium slants JetBrains Mono's upright glyphs (no italic face loaded), zgx draws a true italic (single-storey `a`, cursive forms), so a third of the code differs glyph by glyph (Web inputs, above). The upright lines, the ring, gutter and hint tray line up within a device pixel |
| `agent-live-view` | 2.26% / 3.81% | not measured | measured on the sheet: the diff outlines the card's edge (the web's gradient ring against one colour, above) and the footer buttons' and log's glyph edges; layout lines up. Over in light only |
| `agent-live-view-done` | 1.72% / 3.07% | not measured | as `agent-live-view`: the hairline ring and shadow edge of the window-radius card and glyph edges; over in light only |
| `openui-contact-form` | 8.75% / 9.01% | not measured | measured: zgx's shot is within 0.5% of its `a2ui-contact-form`; the web's OpenUI renderer hands the views a program's positional `null`s (`TextField(…, null, …, {required: true})`), and HorizonUI's TextField takes `size: null` as no size, so the email and phone wells lose their height (the web's own OpenUI and A2UI shots differ by 11%). docs/OpenUI.md, Parity |
| `openui-settings-form` | 4.73% / 5.75% | not measured | as `openui-contact-form`: the web's agent name well, given `size: null`, has no height; zgx's shot is the same as its `a2ui-settings-form` (0.00%) |
