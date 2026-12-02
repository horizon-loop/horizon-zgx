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
- **zgx:** `hover` and `active` take plain styles, and `shader_params` isn't one of them ("unknown style").
- **Here:** the `key` recipe is the rest look; an interactive keycap follows its own hover and press state:
  `shader_params = function() return hzDepth.key_face(hovered:get(), down:get()) end`, with `key_down`'s shadows
  and `y` while down. The hovered face is the declared token pair `horizon.depth.key_hover.top/bottom`
  (`over(key stop, hover)`), so it still follows the theme.
- **Upstream:** allow `shader_params` in interaction styles.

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

## Lint

- `zgx lint a b` lints each path as an app of its own, and an app's `zgx.json` packages aren't read: linted alone,
  the gallery names `horizon.*` tokens nothing in it declares. So the library is linted alone (`zgx lint horizon`,
  what an app vendors) and with its users as one app (`zgx lint .`: library, gallery, tests). Upstream: let the lint
  read a `zgx.json`'s packages.
- The static `zgx lint` checks token names, kinds and reactivity, not raw values. Raw colours, spacing, radii, type
  and shadows are caught at run time by the design lint (`ui.theme.strict`); the gallery runs with `"warn"` and the
  harness sees no warnings. Widths and heights have no tokens in zgx: the library sizes controls with
  `horizon.size.*` tokens (`h = "$horizon.size.control_md"`), but a story's free layout widths are numbers.
- `horizon.font.*` is declared from a table chosen at run time (`fonts`), so the lint treats that group as open and
  doesn't check its kind.

## Stories over the bar

| Story | Score (dark / light) | Cause |
| --- | --- | --- |
| (none) | | |
