# horizon-zgx

[HorizonUI](https://horizonui.dev/) for [zgx](https://github.com/zeronsh/zgx), Zeron's Rust and Luau UI framework:
Horizon's components as a Luau library, with the same names and behaviour as
[horizon-native](https://github.com/horizon-loop/horizon-native)'s and Horizon's desktop look (the web's density,
soft-depth materials, Inter and JetBrains Mono). The siblings are
[horizon-ui](https://github.com/horizon-loop/horizon-ui) (React, the source of truth for tokens and looks),
horizon-native (Compose and SwiftUI) and [horizon-gpui](https://github.com/horizon-loop/horizon-gpui) (Rust on GPUI).

**zgx revisions checked:** `b9e744dddf5f05affba571f0c69aa579c34e1e3a` (b9e744d, the revision Zeron's app pins).

## Components

The 20 of v0.1.0. Props, behaviour and counterparts are in [CONTRACT.md](CONTRACT.md); what zgx draws differently is
in [docs/Gaps.md](docs/Gaps.md), and how each scores against the web in [docs/Fidelity.md](docs/Fidelity.md).

| | Component | Module | Web counterpart |
| --- | --- | --- | --- |
| 1 | `HzTheme` | `theme.luau` | the `--color-hz-*` themes, dark and light |
| 2 | `hzDepth` | `depth.luau` | `hz-key`, `hz-tray`, `hz-well`, `bg-hz-groove`, `shadow-hz-1…4` |
| 3 | `HzButton` | `button.luau` | `Button` |
| 4 | `HzIconButton` | `icon_button.luau` | `IconButton` |
| 5 | `HzSegmented` | `segmented.luau` | `SegmentedControl` |
| 6 | `HzChip` | `chip.luau` | none (`ToggleButton`'s look) |
| 7 | `HzTag` | `tag.luau` | `Badge` (soft) |
| 8 | `HzSwitch` | `switch.luau` | `Switch` |
| 9 | `HzField` | `field.luau` | `TextField`, `SearchField` |
| 10 | `HzListGroup` and `HzRow` | `list.luau` | none (`TrackList`'s look) |
| 11 | `HzCard` | `card.luau` | `Card` |
| 12 | `HzSectionLabel` | `section_label.luau` | `hz-caps` labels |
| 13 | `HzLargeTitle` | `large_title.luau` | `text-hz-2xl` titles |
| 14 | `HzNavBar` | `nav_bar.luau` | none (`TitleBar`'s parts) |
| 15 | `HzTabBar` | `tab_bar.luau` | none (`Tabs` pill, `Tray`) |
| 16 | `HzSheet` | `sheet.luau` | `Sheet` |
| 17 | `HzToast` | `toast.luau` | `Toaster` / `toast` |
| 18 | `HzComposer` | `composer.luau` | `PromptComposer` |
| 19 | `HzActionBar` | `action_bar.luau` | `ActionBar` |
| 20 | `HzCodeBlock` | `code_block.luau` | `CodeBlock` |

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
files are if not in the `horizon` package or `horizon/themes/`.

### In Zeron's app (Apollo)

- Zeron's main window runs a copy of `ui/` in its `.live/` folder, where a user template may override any file but
  the few the app protects (`account/`, `.luaurc`, the plugin and template screens). A template could therefore
  change `horizon/*` files; the app can protect the folder the way it protects `account/`.
- Plugins are lent `@ds` only, never `@horizon`.
- The library uses no network, no plugin APIs, no host calls (`ui.call`, `ui.invoke`), no zgx `ui.toast`, no
  `ui.load_font`; its shared state keys are `horizon.*`; nothing animates on mount or reload, and idle frames cost
  nothing (`harness/tests/rules.rs` checks the last three on every story).

## Layout

| Path | What |
| --- | --- |
| `horizon/` | the library (the only folder an app vendors): `init.luau`, `tokens.luau`, `icons.luau` and `themes/` (generated), `theme.luau` (HzTheme), `depth.luau` (hzDepth), `control.luau`, the components |
| `gallery/` | every story in both themes (`zgx run gallery/gallery.luau`); `gallery/stories/` one module per component |
| `tests/` | the Luau behaviour tests (`zgx test .`) and their fixtures |
| `harness/` | a Rust crate on zgx at the pinned rev: the rule tests, and every story shot headless to PNGs (no window) |
| `tools/` | `generate.py` (tokens), `icons.py` (icons), `render-references.mjs` + `references/` (web references), `compare.py` (scores, sheets) |
| `docs/` | `Gaps.md`, `Fidelity.md`, and `reference/`: the web references (2x PNGs) and `manifest.json` |

## Develop

Next to sibling checkouts of horizon-ui (with its `node_modules`) and horizon-native, which the generators read:

```sh
python3 tools/generate.py --check            # tokens and themes from ../horizon-ui (via ../horizon-native's maths)
python3 tools/icons.py --check               # icons from ../horizon-ui's lucide-react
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
  `HZ_SHOTS_OUT` (default `shots/zgx`), `HZ_SHOTS_FILTER` (story ids, comma-separated), `HZ_SHOTS_SCALE` (default 2).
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
