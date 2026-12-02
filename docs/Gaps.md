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
  theme colours, interpolated premultiplied as CSS does. Exact (the `depth` story scores 0.00% dark, 0.06% light).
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
  without them; none are set here either.

### Large type is wider than the web's (optical size)

- **Web:** the bundled `Inter Variable` has an optical-size axis, which the browser sets from the font size: at
  26px (`text-hz-2xl`) it draws Inter's display cut, set tighter.
- **zgx:** the harness (and any host) installs Inter's static text cut; zgx sets no variation axes.
- **Here:** `HzLargeTitle`'s title (`text.xxl`, tracked `text.xxl.tight` as the web's `tracking-tight`) runs about
  5 points wider over "Projects" than the web's; smaller steps differ by a point or two per line. The layout is the
  same; the `large-title` story is over the bar for it (below).
- **Upstream:** a `font_variations` text property (`opsz`), or automatic optical size, as CSS's
  `font-optical-sizing: auto`.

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
- **Text widths:** each label's width differs from the web's by a point or so (the static Inter cut and zgx's text
  metrics; Type, above), so a row of many labelled controls drifts by a few points by its end: `button-variants`
  and `tag` are over the bar for that alone (below).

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
- **The working session's dot.** HzStatusDot's live pulse is a `ui.loop` (ZgxFeedbackData), which would keep the
  gallery from idling, so the `session-list` story renders static (`horizon.static`), as the reference is shot
  with reduced motion; in an app the dot of a thinking or acting session pulses.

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

| Story | Score (dark / light) | Cause |
| --- | --- | --- |
| `large-title` | 4.06% / 4.04% | the title's glyphs: the web's Inter Variable draws its optical-size display cut at 26px, the static Inter text cut is wider (Type, above); layout, colours and sizes match |
| `button-variants` | 5.23% / 5.55% | label widths: each pill is 0.5 to 1 point wider than the web's (text metrics, Controls above), so the seven buttons drift by up to 3 points by the row's end; fills, rings, sizes and colours match |
| `tag` | 4.05% / 4.08% | label widths: each `text.xs` tag is about a point narrower than the web's (text metrics, Controls above), so the seven drift by up to 3 points; tints, inks, dots and sizes match |
| `toast` | 3.77% / 3.78% | glyph edges of the three cards' text (14/13 px Inter): the diff is text only, boxes, icons, fills and shadows line up |
| `code-block` | 4.25% / 4.24% | glyph edges of thirteen lines of 12 px JetBrains Mono (rasterization against Chromium's), and the `.kt` monogram drawn as the file glyph (Composite, above); rows, colours and the header line up |
| `code-block-diff` | 4.57% / 4.58% | glyph edges of 12 px JetBrains Mono, as `code-block`, over tinted rows, and the header's file glyph; the reference is built from CodeBlock's markup (the native diff line has no web component) |
| `accordion` | 3.15% / 3.16% | glyph edges of four headers and two lines of 14 px Inter body text; rows, hairlines, icons, chevrons and heights line up (no vertical or horizontal offset between the shots' ink) |
| `accordion-card` | 3.13% / 3.14% | glyph edges, as `accordion`; the cards, shadows and the open card's height line up |
| `stepper` | 3.43% / 3.44% | glyph edges of eight labels (12/11 px Inter) and the buttons' text; nodes, rings, connectors, the card and the buttons line up (text runs differ by under a point) |
| `empty-state-sm` | 3.18% / 3.16% | the description's 13 px line: zgx's text metrics set it 6 px (2x) wider and half a point higher than Chromium's; tile, icon and title line up |
| `tabs-pill` | 4.90% / 4.88% | glyph edges and widths of the labels and the panel's 14 px line (Inter): each label runs about a point wider than Chromium's, so "Files" ends 2.5 points right; the well, keycap, counter and panel place line up (Navigation: NavTabs) |
| `tabs-underline` | 3.41% / 3.38% | glyph edges of three labels, the counter and the panel line; icons, the ink bar and the hairline line up |
| `tabs-closable` | 3.12% / 3.23% | glyph edges of the `text.sm` labels: a point of drift per label moves the close glyphs a point; tabs, bar, hairline and the disabled tab line up |
| `breadcrumbs` | 4.52% / 4.43% | glyph edges of ten crumb labels (13/12 px Inter), each about a point wider than Chromium's, so the chevrons drift by up to 3 points along the path; heights, icons and colours line up |
| `breadcrumbs-collapsed` | 4.52% / 4.41% | glyph edges and widths of the labels, as `breadcrumbs`; the fold button, chevrons and icons line up |
| `problems-list` | 4.35% / 4.07% | glyph edges of eleven rows of 13/12/11 px Inter text, set half a point higher than Chromium's (zgx text metrics, as `empty-state-sm`); rows, icons, chevrons, count bubbles, the hairline and every text run's x line up within a device pixel |
| `problems-list-flat` | 5.26% / 4.97% | glyph edges, as `problems-list`, with each row's file name added (three text runs a row); the runs start and end within a device pixel of the web's |
| `banner` | 3.12% / 3.09% | glyph edges of four strips of 13 px Inter text (zgx text metrics, as `problems-list`); fills, glyphs, the Upgrade key and the dismiss buttons line up |
| `inline-alert` | 4.11% / 4.07% | glyph edges of five lines of 13 px Inter, set half a point off Chromium's; tints, rings, corners and glyphs line up |
| `timeline` | 3.21% / 3.12% | glyph edges of the titles, times (mono) and descriptions; nodes, glyphs and the rail line up (the active node's pulse ring is not drawn and is at rest in the reference) |
| `status-dot` | 4.50% / 4.46% | glyph edges of seven 12 px labels in a 48-point strip, where text is most of the picture; the dots line up |
| `data-grid` | 3.09% / 3.25% | glyph edges of six rows of mono and sans text, the badges' and the caps headers'; columns, hairlines, checkboxes, the sort arrow and avatars line up |
| `resource-table` | 3.29% / 3.41% | glyph edges of seven compact rows of mono and sans text; columns, dots and hairlines line up |
| `diff-review` | 3.19% / 2.79% | glyph edges of 25 rows of 12 px JetBrains Mono (as `code-block`) and the struck removals drawn in their text colour rather than the web's danger/60 (Agent: Review, above); rows, tints, numbers, the tray and header line up |
| `code-editor` | 2.92% / 3.02% | glyph edges of twenty lines of 13 px JetBrains Mono, most on the italic ones (the comment, the ghost suggestion: the repository ships no JetBrains Mono Italic, so both sides slant the upright face, each its own way) and the chip's label; gutter, markers, guides, the caret row, the caret and the breakpoint line up |
| `terminal` | 2.76% / 3.10% | glyph edges of eleven lines of 12 px JetBrains Mono, set half a point lower in their 20-point lines than Chromium sets them (2.40% light moved up a device pixel); prompt, cwd, tones and spacing line up |
| `badge` | 6.74% / 6.77% | label widths: each `text.xs` label is about a point narrower than the web's (text metrics, as `tag`), so 28 badges drift by up to 4 points along a row; tints, fills, outlines, icons and sizes match |
| `resource-chip` | 6.01% / 5.95% | label widths of five `text.sm` names (text metrics, Controls above) drifting the chips by a few points; keycaps, monograms and heights match |
| `attachment-chip` | 3.68% / 3.84% | label widths of `text.sm` names and figures (text metrics), drifting the later chips; keycaps, file icons, the capped width and the remove glyph match |
| `delta-pill` | 3.43% / 3.40% | glyph edges and widths of six `text.xs` tabular figures (text metrics); pills, arrows and tones match |
| `caret` | 5.28% / 5.22% | the 14 px line of Inter runs about 5 points wider than the web's (Type, above), so the caret after it sits that much further right; its height and place on the baseline match |
| `title-bar` | 4.26% / 3.95% | measured: every part sits within half a point of the web's along the bar (lights, chips, chevrons, run control, keys); the diff is the glyph edges of the chips' `text.base` medium labels (text metrics) |
| `title-bar-windows` | 4.43% / 4.05% | as `title-bar`, plus the AI glow's soft edge around the working Ask Apollo key (zgx's 26-point blur against Chromium's); the building bar, the key's ring and live dot and the window buttons line up |
| `run-control` | 5.92% / 5.60% | measured: the web's chips start 4 points further right: RunControl's first flex child is an empty polite live region (`role="status"`, its text visually hidden), and the row's `gap-1` follows it; HzRunControl has none, as the native. Then label glyphs (text metrics); tints, dots, the building bar and buttons match once shifted |
| `editor-tabs` | 9.07% / 8.76% | measured: each `text.base` label runs 1 to 2.5 points wider than Chromium's ("InvoiceService.kt" 104 against 101.5), so every later tab, its icon, dot, pin and the selected keycap's edge shift by up to 4 points; the dirty dot, pin and slots are in place |
| `path-bar` | 7.35% / 7.28% | measured: icons, chevrons and hairlines land on the web's pixels (x within half a point, rows identical); the diff is glyph edges of the `text.sm` labels (descenders a device pixel longer, "InvoiceService" a point wider) in a 28-point strip that is mostly text |
| `status-bar` | 6.30% / 5.70% | measured: every item starts within half a point of the web's; the diff is glyph edges of eight `text.sm` labels (text metrics) in a 30-point strip that is mostly text |
| `status-bar-progress` | 5.45% / 4.92% | as `status-bar`, with the progress label; the bar's track and fill match |
| `checkbox` | 4.89% / 4.88% | glyph edges of five labels and a description (15/12 px Inter, text metrics) sitting about a point lower than Chromium's; boxes, ink, marks, ring and the disabled dimming line up |
| `radio-group` | 4.93% / 4.94% | glyph edges and the same sub-point vertical text offset as `checkbox` over eight labels; circles, ink, dots and the horizontal row line up |
| `tag-input` | 3.82% / 2.58% | dark: glyph edges of eight `text.sm` chip labels on the hover_2 fill, each a point wider than Chromium's, so the second field's chips wrap a point later; wells, chips and × glyphs line up |
| `link` | 5.29% / 5.34% | glyph edges and widths of three `text.base` link labels in a 60-point strip that is mostly text (text metrics); colours and the external glyph line up |
| `tree-flat` | 4.73% / 4.77% | glyph edges of five lines of `text.base` (semibold matches, their 2-point underlines, struck text), all drawn half a point higher than Chromium places them (shifted down a device pixel the story scores 2.3%); rows, fills, meta, badge and underline colours line up (Navigation: NavLists) |
| `session-list` | 4.40% / 3.86% | glyph edges of eight lines of `text.base` and mono `text.xs` (titles, branches, counts, times) half a point higher than Chromium's, as `tree-flat`; the dots, chips, selection, highlight and header button line up |
| `chat-thread` | 3.34% / 2.77% | glyph edges of the answer's 14 px lines and 12 px code (dark only over the bar): both threads rest at their end with the same content height (the web's scrollTop 324 of 884, measured; best vertical shift between the shots 0) |
| `markdown` | 3.59% / 2.98% | glyph edges of the 14 px answer and the 12 px code (dark only over the bar) |
| `streamed-answer` | 4.47% / 3.95% | the tail's seven stepped characters against the web's continuous mask, and glyph edges; caret, chips and follow-ups line up |
| `thought-trace` | 5.09% / 4.81% | the AI shimmer drawn as one colour (Agent, above) on "Thinking…" and the active step, and glyph edges of the italic reasoning |
| `tool-run` | 5.02% / 4.86% | glyph edges of the rows' titles and the result's 12 px mono, and the running title's shimmer as one colour |
| `permission-prompt` | 4.79% / 4.50% | the AI ring as one colour (a 1-point ai_2 border at 80%, Composite above) and glyph edges of the title and text |
| `plan-checklist` | 3.11% / 2.94% | glyph edges of the labels (dark only over the bar), and the count 0.6 point high: the web hangs it 4.6 below the heading's icon-foot baseline, here `space.4` and a 1-point foot keep the row's measured 21; rows (29 tall with the mark's `mt-px`), rail and capsules line up |
| `popover` | 3.28% / 3.29% | glyph edges of the note's 14 px line and the two small buttons' labels (text metrics, Controls above); the panel, its shadow and the buttons' fills line up |
| `button-group` | 3.43% / 3.32% | label widths: nine labelled buttons each about half a point off the web's (text metrics, Controls above), and the attached rows' one-point overlap drawn as a transform (Overlays above); fills, rings, corners and the toggled-on key-down look match |
| `question` | 3.06% / 2.98% | glyph edges of the question's twenty-odd lines of 12 to 14 px Inter (dark only over, where zgx's glyphs read heavier); rows, marks, trade-offs box, star gradient, buttons and thread line up (Agent cards) |
| `question-narrow` | 3.50% / 3.38% | glyph edges, as `question`, on a column where nearly every line wraps; the narrow layout (stacked gains and costs, the star alone, taller rows, the tall Send) lines up (Agent cards) |
| `review-finding-narrow` | 4.62% / 3.92% | glyph edges of 11 px JetBrains Mono over tinted rows (as `code-block`), the code's right-edge fade not drawn (Agent cards above), and the three actions sized by their labels rather than equal thirds: zgx's labels run wider than Chromium's, so equal thirds would cut "Apply fix" (HzButton `tall`, Agent cards) |
