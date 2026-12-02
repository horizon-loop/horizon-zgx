# horizon-zgx

[HorizonUI](https://horizonui.dev/) for [zgx](https://github.com/zeronsh/zgx), Zeron's Rust and Luau UI framework:
Horizon's components as a Luau library, with the same names and behaviour as
[horizon-native](https://github.com/horizon-loop/horizon-native)'s and Horizon's desktop look (the web's density,
soft-depth materials, Inter and JetBrains Mono). The siblings are
[horizon-ui](https://github.com/horizon-loop/horizon-ui) (React, the source of truth for tokens and looks),
horizon-native (Compose and SwiftUI) and [horizon-gpui](https://github.com/horizon-loop/horizon-gpui) (Rust on GPUI).

**zgx revisions checked:** `b9e744dddf5f05affba571f0c69aa579c34e1e3a`.

## Use it

The library is the `horizon/` folder and nothing else: copy it into your app's script directory (for Zeron's app,
`apps/zgx/ui/horizon/`, a folder of its own, so merges with upstream never conflict). Every module requires its
siblings with `@self/…`, so it works however it is reached:

- add `"horizon": "./horizon"` to the app's `.luaurc` aliases and `require("@horizon")`, or
- list it as a package (`zgx.json` `"packages": { "horizon": "../horizon" }`, or `ScriptHost::package`), or
- require it through the app's own directory, `require("@app/horizon")` (plugin-overridable: prefer the alias).

```lua
local horizon = require("@horizon")
horizon.HzTheme.setup()                     -- once, before mounting what uses the tokens

return horizon.HzTheme {                    -- a subtree in Horizon's light theme
	theme = "light",
	ui.row(horizon.hzDepth("tray", { p = "$horizon.space.8", gap = "$horizon.space.8", … })),
}
```

`HzTheme.setup` declares every `horizon.*` token with Horizon's desktop values, following the window's dark or light
scheme; Horizon's colours don't change with the palette an app wears. Options: `wear = true` makes the window wear
`horizon-dark`/`horizon-light` (a standalone app); `fonts` picks the families (below); `themes` says where the theme
files are if not in the `horizon` package or `horizon/themes/`.

### Fonts

The components set `font = "$horizon.font.sans"` / `"$horizon.font.mono"`, Inter and JetBrains Mono by default
(Horizon's desktop families, what the screenshots are scored with). The library never loads a font: the host
registers them. A host has two options:

1. **Bundle Inter and JetBrains Mono** (SIL OFL 1.1). In Zeron's app that is a few lines next to Geist's in
   `apps/zgx/src/main.rs`'s `fonts()`: `include_bytes!` of `Inter-Regular.ttf`, `-Medium`, `-SemiBold`, `-Bold`,
   `JetBrainsMono-Regular.ttf` and `-Medium`, with their OFL texts (`harness/fonts/` has them).
2. **Keep Geist:** `HzTheme.setup { fonts = "geist" }` binds `horizon.font.sans` and `horizon.font.mono` to Geist and
   Geist Mono, which Zeron's app bundles, and changes nothing else.

### In Zeron's app (Apollo)

- Zeron's main window runs a copy of `ui/` in its `.live/` folder, where a user template may override any file but
  the few the app protects (`account/`, `.luaurc`, the plugin and template screens). A template could therefore
  change `horizon/*` files; the app can protect the folder the way it protects `account/`.
- Plugins are lent `@ds` only, never `@horizon`.
- The library uses no network, no plugin APIs, no host calls (`ui.call`, `ui.invoke`), no zgx `ui.toast`, no
  `ui.load_font`; its shared state keys are `horizon.*`; nothing animates on mount or reload, and idle frames cost
  nothing.

## Components

See [CONTRACT.md](CONTRACT.md) for the list, their props and their web and native counterparts, and
[docs/Gaps.md](docs/Gaps.md) for what zgx draws differently.

## Layout

| Path | What |
| --- | --- |
| `horizon/` | the library (the only folder an app vendors): `init.luau`, `tokens.luau` and `themes/` (generated), `theme.luau` (HzTheme), `depth.luau` (hzDepth), `control.luau`, the components |
| `gallery/` | every story in both themes (`zgx run gallery/gallery.luau`); `gallery/stories/` one module per component |
| `harness/` | a Rust crate on zgx at the pinned rev: shoots every story headless to PNGs (no window) |
| `tools/` | `generate.py` (tokens), `render-references.mjs` + `references/` (web references), `compare.py` (scores, sheets) |
| `docs/reference/` | the web references (2x PNGs) and `manifest.json` |

## Develop

```sh
python3 tools/generate.py [--check]          # tokens and themes from ../horizon-ui (via ../horizon-native's maths)
zgx lint horizon && zgx lint .              # the library alone, then with the gallery and tests (CLI below)
cargo test --manifest-path harness/Cargo.toml --test shots    # shots/zgx/<story>-<theme>.png
python3 tools/compare.py                     # scores against docs/reference, sheets in shots/sheets
node tools/render-references.mjs [<story>…]  # regenerate the web references (needs ../horizon-ui's node_modules)
```

- **Tokens:** `tools/generate.py` reads horizon-ui's `src/tokens/tokens.json` and `src/styles/*.css`, the sources
  horizon-native's `tokens/generate.py --scale desktop` reads, and reuses that script's parsing and colour maths
  (`--native <horizon-native>`, `--web <horizon-ui>`; default the sibling checkouts). No value is typed by hand.
- **zgx CLI:** `cargo install --git https://github.com/zeronsh/zgx --rev b9e744dddf5f05affba571f0c69aa579c34e1e3a
  zgx-script --bin zgx`.
- **Shots:** `HZ_SHOTS_OUT` (default `shots/zgx`), `HZ_SHOTS_FILTER` (story ids, comma-separated), `HZ_SHOTS_SCALE`
  (default 2). The harness needs zgx's `[patch.crates-io]` block (in `harness/Cargo.toml`, copied from Zeron's) and
  a GPU: Metal on macOS, Vulkan on Linux (llvmpipe in CI).
- **Scores:** horizon-native's metric (share of pixels whose largest channel difference exceeds 24/255) and bar (3%
  per story). Sheets show web | zgx | diff | horizon-gpui (its kitchensink counterpart, unscored; `--kitchensink
  <bin>` shoots them).

## License

Apache-2.0 (see [LICENSE](LICENSE) and [NOTICE](NOTICE)). The fonts in `harness/fonts/` are the harness's, under the
SIL Open Font License 1.1.
