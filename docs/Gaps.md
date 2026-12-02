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
- **Tooltip:** `HzIconButton`'s label is zgx's `tooltip` (above the button); the web's shows below it.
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
