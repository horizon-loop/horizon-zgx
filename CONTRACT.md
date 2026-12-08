# Building a horizon-zgx component

The contract every component in `horizon/` follows: where its files go, what it may use, how its API is named, and
how it is shown, shot, scored and tested. The foundation (tokens, HzTheme, hzDepth, `control`, the gallery, the
harness, the references and the scorer) is in place; each component adds files of its own and one line in each of
four shared lists.

## Rules

1. **Everything ships in `horizon/`**, and only the library does: no fixture, story or test there (Zeron's app copies
   every file under `ui/` into its live folder). Never reuse a Zeron `ds/` module name or path for anything an app
   would load from `ds/`; ours live under `horizon/` with their own names (below).
2. **Requires:** inside `horizon/`, only `require("@self/<module>")` or relative paths. Never `@horizon`, `@ds`, `@app`.
3. **Tokens only.** Colours, spacing, radii, type, shadows, heights and durations are `"$horizon.…"` tokens. No raw
   colour, padding, gap, radius, text size, weight or shadow anywhere in `horizon/`. Never a `$zeron.*` token. zgx's
   standard tokens only where zgx's own elements read them (the horizon themes map them onto Horizon's). A number
   that has no token (a free layout width, an icon's box, a press scale) is allowed only where the web uses a
   literal too, or where it is no size at all (a count, a heading level, a string offset); say why in an
   `hz-literal:` comment, on its line or on a comment line of its own above it (which covers the lines below it up
   to the next blank line). `harness/tests/rules.rs` fails on any other number but 0 and 1 in `horizon/` (the
   generated `tokens.luau` and `icons.luau`, and the A2UI and OpenUI protocol cores, `horizon/a2ui/*.luau` and
   `horizon/openui/*.luau`, which draw nothing, aside), and on any colour string (`"#…"`, `rgb(…)`, `hsl(…)`, `black`,
   `white`; no fill is `"transparent"`). A value the web derives (hover over a fill) is a declared token expression
   (`over(…)`, `alpha(…)`, `mix(…)`) in `theme.luau`, like `horizon.depth.key_hover`.
4. **No network, no host or plugin powers:** no `ui.fetch`, remote images, `ui.call`, `ui.invoke`, `ui.override`,
   `ui.contribute`, `ui.load_font`, zgx's `ui.toast`. Shared state keys (`ui.shared`) start with `horizon.`.
5. **Quiet:** nothing animates on mount or reload; animation answers a change of state (a toggle, a selection) and
   respects reduced motion (`ui.prefers.reduced_motion`). Idle costs nothing: no `ui.loop`, no clock left running, no
   `ui.every` without an end. Timers are owned by an effect and cleared in `ui.on_cleanup`.
6. **Data changes in place:** lists are keyed `ui.each` (`key = item.id`), written with `push`/`remove`/`set_key`.
7. **Lint clean:** `zgx lint horizon` and `zgx lint .`, and no design-lint finding: the gallery runs with
   `ui.theme.strict("error")`, so a hard-coded style fails it.

## Adding a component

For a component `HzThing` in module `thing`:

| Step | File | What |
| --- | --- | --- |
| 1 | `horizon/thing.luau` | the component (below); a header comment saying what it is and its web counterpart |
| 2 | `horizon/init.luau` | one line in the returned table, in this contract's list order: `HzThing = require("@self/thing"),` |
| 3 | `gallery/stories/thing.luau` | returns a list of stories (`stories/init.luau`'s `Story` type): `{ id, component, w, h, bg, build }` |
| 4 | `gallery/stories/init.luau` | one line in `modules`: `require("@self/thing"),` |
| 5 | `tools/references/stories.tsx` | the same story ids, built from horizon-ui's components and utilities at the same `w`, `h` and `bg` |
| 6 | `tools/render-references.mjs` | its kitchensink counterpart in `GPUI` (`id: "Component/Story"`), if the table below gives one |
| 7 | `tests/<area>.test.luau` | behaviour tests (`zgx test .`), fixtures in `tests/fixtures/` |
| 8 | `docs/Gaps.md` | anything zgx can't draw or do as the web does, and any story accepted over the bar |

Then:

```sh
python3 tools/generate.py --check
zgx lint horizon && zgx lint .
zgx test .
cargo test --manifest-path harness/Cargo.toml --test rules --test composite   # design lint, idle, reload, literals
node tools/render-references.mjs <id>…                                    # writes docs/reference/<id>-{light,dark}.png
HZ_SHOTS_FILTER=<id>,… cargo test --manifest-path harness/Cargo.toml --test shots
python3 tools/compare.py <id>…                                            # scores; sheets in shots/sheets
```

### The component file

```lua
-- HzThing: … (web: horizon-ui `Thing`, components/…/Thing.tsx).
local control = require("@self/control")
local hzDepth = require("@self/depth")

export type Props = { title: string, variant: ("primary" | "secondary")?, … }

return ui.component(function(props: Props): Node
	local hovered = ui.use_state(false)
	return ui.button(hzDepth("key", {
		h = control.HEIGHT[props.size or "md"],
		px = "$horizon.space.12",
		font = "$horizon.font.sans",
		text_size = "$horizon.text.base.size",
		weight = "$horizon.weight.medium",
		color = "$horizon.color.fg",
		focus = control.ring,
		…
	}))
end)
```

- Use `ui.variants { base, variants, defaults }` for variant × size recipes.
- **Depth:** `hzDepth(kind, props)` adds a material to a props table (its own keys win): `key`, `key_down`, `tray`,
  `well`, `groove`, `raised`, `sunken`, `card`, `popover`, `dialog` (`horizon/depth.luau` says which web utility each
  is). Fills that are gradients are a fill shader: zgx's `hover`/`active` styles can't change them (nor can a
  function), so an interactive keycap is `hzDepth.live_key(props, { selected?, disabled?, hovered?, down? })`: a face
  over the static gradient follows its hover, press and toggled state (docs/Gaps.md).
- **Corners:** a box holding controls is `control.contain(props, { radius, inset, border? })`: its controls' radius
  tokens become the nested corner. `control.nest(outer, insets…)` gives one nested radius.
- **Focus:** `focus = control.ring` (the web's `hz-focus-ring`: 2 wide, 1 outside, keyboard focus only).
- **Fonts:** always set `font = "$horizon.font.sans"` or `"$horizon.font.mono"`.
- **Icons:** `horizon/icons.luau` (generated by `tools/icons.py` from horizon-ui's icon set, Controls step), drawn
  with `ui.svg { code = …, tint = "$horizon.color.…" }`.

### Tokens

All declared by `horizon/tokens.luau` (generated: never edit it; `python3 tools/generate.py`):

| Group | Names |
| --- | --- |
| `horizon.color.*` | the web's `--color-hz-*` with `-` as `_` (86): `canvas panel surface raised overlay dialog inset field fg fg_muted fg_subtle fg_disabled fg_on_accent ink on_ink on_fill line line_strong line_soft hover hover_2 pressed selected selected_inactive focus_ring key_top key_bot key_ring key_down tray_top tray_bot well live accent accent_hover accent_solid accent_tint accent_fg success success_tint success_fg warning warning_tint warning_fg danger danger_solid danger_tint danger_fg info info_tint info_fg cat_1…8 syn_* ai_1 ai_2 ai_3 ai_text_1 ai_text_2 ai_text_3 vcs_added vcs_modified vcs_deleted vcs_conflict`; the full list is `horizon/themes/horizon-dark.json` |
| `horizon.shadow.*`, `horizon.inset.*` | each web `--hz-shadow-*` split into outer (`shadow`) and inset (`inset_shadow`) layers: `elevation1…4 btn inset hi key key_down tray well ai_glow ai_fill focus fill thumb` (`none` where a shadow has no layer of that kind: set both) |
| `horizon.gradient.<n>.top/.bottom` | `key tray groove ink accent thumb`: paint one with `hzDepth.fill("horizon.gradient.<n>")` (or a recipe), never `gradient` (zgx's takes no tokens) |
| `horizon.radius.*` | `chip 6 control 8 field 8 key 8 card 12 tray 16 window 16`; pills are `$radius.full` |
| `horizon.space.*` | `0 2 4 6 8 10 12 16 20 24 32 40 48` (padding, gap, margin: only these) |
| `horizon.size.*` | `control_sm 26 control_md 30 control_lg 36 field 34 field_lg 40 key_sm 30 key 40 row 26 list_row 36 palette_row 40`; `horizon.size_compact.*` the compact density |
| `horizon.tray_pad` | a menu's or list's tray padding (web `inset.tray-pad`): 8; 4 at the small scale, keeping `radius.tray` = `radius.key` + it |
| scales | `tokens.scales.<small\|regular\|large>`: each UI size's value of every metric a size changes (web `scale`): `size`, `size_compact`, `radius` and `tray_pad` verbatim, `text` xs-md as the web's, padding, gaps, icons and component heights ×0.875 / ×1.125 (whole points, half where regular has a half); declared by `HzTheme.setup { scale }` / `HzTheme.scale`, scoped by `HzTheme { scale }`. Components compute from tokens through `control.metric` / `control.points`, which read the nearest scale |
| `horizon.text.<step>.*` | steps `xs 11/14 sm 12/16 base 13/18 md 14/20 lg 16/22 xl 20/26 xxl 26/32`: `.size .line`, and `.tight .wide .caps` letter spacing in points |
| `horizon.weight.*` | `regular 400 medium 500 semibold 600 caps 500` |
| `horizon.font.*` | `sans mono` (Inter, JetBrains Mono; Geist with `HzTheme.setup { fonts = "geist" }`) |
| `horizon.duration.*`, `horizon.ease.*` | `1 120 2 180 3 260 press 90` ms; `out in_out spring` (anime.js `cubicBezier`) |
| `horizon.focus.*`, `horizon.press.*` | `width offset` of the focus ring; `y`, how far a pressed key sinks |
| `horizon.depth.*` | derived recipe colours declared in `theme.luau` (`key_hover.top/.bottom`) |
| `horizon.glass.*`, `horizon.blur.*`, `horizon.glass_alpha.*` | the glass prototype's translucent fills (popups `tray overlay tooltip`, in-window `dialog panel palette`, under window glass `canvas pane editor`, per scheme), their `backdrop_blur` (`panel` 6) and the alphas they're made at (`<popup|window|pane|editor>.<dark|light>`): use them through `hzDepth.glass`, `hzDepth.glass_fill`, `hzDepth.pane_clear` |

The type scale is the desktop's; where horizon-native's mobile component uses a mobile size, take the nearest
desktop token (the table below says which) and never a number.

A value the web component uses that no token holds (the desktop Button's 14-point side padding is off the `space`
scale) is never typed in: add it to `tools/generate.py`, read from the web source that defines it (as `focus` and
`press` are read from the web's CSS), regenerate, and say where it comes from in the token's comment.

### Gallery stories and references

- A story is a **fixed specimen at a fixed size**, both themes, ids kebab-case and unique (`button-variants`). Keep
  it small (the web reference is cropped to exactly `w` × `h` CSS px) and deterministic: no focus, no hover, no
  animation running; a state shown (pressed, selected, on) is set by props or initial state.
- `bg` is the colour behind it (`"$horizon.color.surface"`, as the playground's specimen cards, or `canvas`).
- The web reference in `tools/references/stories.tsx` builds the **same specimen** from horizon-ui (import from
  `@horizonloop/ui`; utility classes compile with the library CSS), same `w`, `h` and `bg` (the token name without
  its prefix). Where horizon-ui has no counterpart (below), compose it from the web's primitives and utilities at
  desktop scale (`hz-caps`, `text-hz-*`, `hz-tray`, `hz-key`, `bg-hz-*`, `rounded-hz-*`, `size-hz-*`) and say so in a
  comment.
- The bar is 3% per story and theme (`tools/compare.py`). A story over it is fixed, or listed with its cause in
  docs/Gaps.md's last table (that is what makes `compare.py` pass).
- `GPUI` in `render-references.mjs` names the horizon-gpui kitchensink story shown beside it in the sheets, unscored.

### Tests

- `zgx test .` runs `tests/*.test.luau` against the repository as an app (`app.luau`, the gallery; `zgx.json` lends
  `horizon/` as the `horizon` package). Mount a fixture with `mount("tests/fixtures/<name>.luau")`; a fixture calls
  `require("@horizon").HzTheme.setup()` and returns a node, with ids on what the test measures. See
  `tests/materials.test.luau` for reading boxes from `app:tree()`.
- Test files by area, as the plan has them: `tests/controls.test.luau`, `tests/structure.test.luau`,
  `tests/composite.test.luau`. The rules are `harness/tests/rules.rs` (Rust `TestApp`, the whole gallery: every
  story in both themes): no design-lint finding and no warning; idle (`clock.wants_frame()` false after settling,
  `calls()` unchanged over 30 frames); a `host.reload()` changes no node's box (at once and 60 frames on), fetches
  nothing and leaves it idle; no typed-in number or colour in `horizon/` (rule 3).

## API conventions

Names and behaviour follow horizon-native (HorizonMobile's SwiftUI types, `ios/Sources/HorizonMobile`, and their
Compose twins), at Horizon's desktop scale where HorizonDesktop has the component:

- **Component names** are horizon-native's: `HzButton`, … (`hzDepth` is a function, as the native modifier).
- **Props** are the native parameter names in snake_case, in one table: `isOn` → `is_on`, `fullWidth` →
  `full_width`, `onBack` → `on_back`. An unlabelled first parameter takes its internal name (`_ title` → `title`,
  `_ icon` → `icon`, `_ text` → `text`, `_ placeholder` → `placeholder`, `_ options` → `options`, `_ items` →
  `items`, `_ message` → `message`).
- **Bindings** (`Binding<T>`) are zgx states (`ui.state`/`ui.use_state` handles) the component reads and writes:
  `is_on`, `selection`, `text`. Indices are 1-based. A plain value is allowed where the native takes one.
- **Closures** keep their names (`action`, `on_back`, `on_attach`, `on_send`, `on_dismiss`): Luau functions called
  with no arguments unless the native passes one.
- **Enums** are their case names as strings: `variant = "primary"`, `tone = "risk"`, `shape = "pill"`.
- **Sizes:** where HorizonDesktop has the component, `size = "sm" | "md" | "lg"` (`HzControlSize`, default `"md"`,
  heights `$horizon.size.control_*`); the mobile `regular`/`small` are not offered. Elsewhere, no size prop.
- **Slots** (`@ViewBuilder content`, `trailing`, `actions`, `lines`) are children in the props table's array part
  (`content`) or a named prop holding a node or a list (`trailing`, `actions`).
- **States** the desktop has: hover (`on_hover` state), pressed, focused (`control.ring`), `disabled` (a prop:
  `$horizon.color.fg_disabled`, no hover, not focusable), `is_loading` where the desktop has it. Mobile haptics have
  no equivalent; selection springs use `horizon.duration.*`/`horizon.ease.*` and nothing moves under reduced motion.
- **Accessibility:** set `role`, `label`, `checked`/`selected` as the native's accessibility traits say (`.isSelected`
  → `selected = true`, `.isHeader` → `role = "heading"`).

## The components

Module, props (native names, snake_case), behaviour at desktop scale, and counterparts. "Native" is horizon-native's
HorizonMobile source; "Desktop" is HorizonDesktop's; "Web" is the horizon-ui component the reference is built from;
"GPUI" the kitchensink story shown beside it.

### HzTheme — `theme.luau` (done)

`HzTheme.setup { fonts?, wear?, themes?, scale? }`; `HzTheme { theme = "dark" | "light", scale = "small" | "regular" |
"large", children… }` scopes a subtree (either or both; the nearest wins, popups included). `HzTheme.scale(s)` sets the
declared UI size at run time and returns its shared state (`horizon.scale`). Web: `HorizonProvider` `scale`.
Native: `Theme/HzTheme.swift` (`.hzTheme(_:)`, `.hzAutomaticTheme()`). Story `depth` shows both themes.

### hzDepth — `depth.luau` (done)

`hzDepth(kind, props)`; `hzDepth.recipe(kind)`; `hzDepth.fill(group)`; `hzDepth.live_key(props, state?)`. Native: `Depth/HzDepthModifier.swift`
(`hzDepth(_:in:)`; recipes tray, raised, sunken, ink, accent, danger, ai, card, sheet). Desktop:
`Foundation/HzSurfaces.swift` (`hzSurface`, `hzTray`, `hzWell`, `hzKeycap`). Web: `tactile.css` (`hz-key`, `hz-tray`,
`hz-well`, `bg-hz-groove`), `shadow-hz-1…4`. Story `depth` (640×184 on surface). GPUI: `Tray/ToolbarTray`.

### HzButton — `button.luau`

- Props: `title: string`, `variant = "secondary"` (`primary accent secondary soft ghost danger ai`; desktop's default
  and list, a superset of the mobile's), `size = "md"`, `icon` (leading; desktop `leading`), `trailing` (icon),
  `full_width = false`, `is_loading = false`, `disabled`, `action`, `label` (accessible name without a title), `id`;
  for the agent cards' narrow buttons `tall` (the `control_lg` height and `text.base`, the size's padding and icon)
  and `px` (a space token replacing the side padding).
- Desktop: `Components/Actions/HzButton.swift:15`: heights 26/30/36, side padding 12/14/18 (`horizon.button.px.*`), a
  pill (as the web's `rounded-full`; square icon buttons take radius control); primary paints the ink fill, accent
  the accent fill, secondary the keycap (`hz-key`).
  Native mobile: capsule, depth by variant (primary ink, secondary raised, ghost none, danger, accent, ai), press tint.
- Web: `Button` (`components/actions/Button.tsx`, playground `actions-button`); stories like `button-variants`,
  `button-sizes`, `button-states`. GPUI: `Button/Variants`, `Button/Sizes`, `Button/States`.

### HzIconButton — `icon_button.luau`

- Props: `icon?` (none: the square draws empty, as the web's IconButton without a glyph), `label: string`
  (accessibility and tooltip), `variant = "ghost"` (`ghost secondary ai`), `size = "md"`, `is_on = false` (desktop
  `isSelected`), `fill` (native: a button variant painting it filled), `is_loading`, `disabled`, `action`.
- Desktop: `Components/Actions/HzIconButton.swift:20`: a square at the control height, radius 8; selected paints the
  raised keycap. Native: 44 circle, `raised` when on.
- Web: `IconButton` (`actions-button`, reference `icon-button`). GPUI: `IconButton/Variants`, `IconButton/Selected`,
  `IconButton/Sizes`.

### HzSegmented — `segmented.luau`

- Props: `options: { string }` (or `{ value, label, icon?, disabled? }`), `selection` (state, 1-based), `size = "md"`,
  `label` (accessibility), `fills_width = false`, `disabled` (value, state or function; default false).
- `disabled` (web `ToggleGroup` `disabled`): every option and the thumb at 45% (`DISABLED_OPACITY`), not focusable,
  `not_allowed` cursor, no choice by click or key; an option's own `disabled` does the same for that option alone
  (web `ToggleGroup.Item disabled`), and focus skips it.
- Desktop: `HzSegmentedControl` (`Components/Actions/HzButtonGroup.swift:141`): a `well` track with 3 padding, items
  20/24/30 tall (whole control 26/30/36), the selected item a raised keycap thumb that slides; arrows move focus,
  Return/Space select. Native: sunken capsule track, raised thumb, spring on change, tapping the current item does
  nothing.
- Web: `SegmentedControl` (`actions-segmented`, reference `segmented-control`). GPUI: `SegmentedControl/Sizes`,
  `SegmentedControl/States`.

### HzChip — `chip.luau`

- Props: `title: string`, `is_on = false`, `count: string?`, `action`.
- Native (`Components/HzControls.swift:56`): a capsule, `raised` when on, `hover` fill when off; the count after the
  label in mono 600 in the risk ink; `selected` when on. No desktop counterpart: height `$horizon.size.control_md`,
  padding `space.12`, gap `space.6`, `text.base`, radius `$radius.full`.
- Web: none; closest `ToggleButton` (`actions-split`). Build the reference from `hz-key` (on) / `bg-hz-hover` (off),
  `rounded-full`, `h-hz-control-md`. GPUI: `ToggleButton/OffAndOn`.

### HzTag — `tag.luau`

- Props: `text: string`, `tone = "neutral"` (`neutral ok risk warn accent ai`, also desktop's `success warning danger
  info`), `dot = false`.
- Native (`Components/HzControls.swift:117`): a capsule in the tone's tint, text in the tone's ink, an optional 6-point
  dot; not interactive. Desktop: `HzBadge` (`Components/Data/HzBadge.swift:20`, soft variant, md 22 tall, padding 10);
  take its sizes. Tones: `neutral` hover/fg, `ok` success_tint/success_fg, `risk` danger_tint/danger_fg, `warn`
  warning_tint/warning_fg, `accent` accent_tint/accent_fg, `ai` a tint of ai_2 / ai_text_2 (the web has no
  `ai-tint`: take the web Badge's `ai` tone recipe and declare it as a `horizon.depth.*` expression in `theme.luau`).
- Web: `Badge` (soft; `data-badges`). GPUI: `Badge/Soft`, `Tag/Plain`.

### HzSwitch — `switch.luau`

- Props: `is_on` (state), `title: string?` (desktop's label), `size = "md"` (`sm md`), `disabled`.
- Desktop (`Components/Inputs/HzSwitch.swift:20`): md a 36×20 track with a 20×16 key, sm 28×16 with 16×12; the track is
  a well off and the accent fill on; the key a raised thumb (`bg-hz-thumb shadow-hz-thumb`) that slides; pressed
  shrinks to 90%; Space/Return toggle; role switch. Native: haptic + spring; whole row toggles.
- Web: `Switch` (`inputs-choice`, reference `switch`). GPUI: `Switch/Default`, `Switch/Sizes`, `Switch/States`.

### HzField — `field.luau`

- Props: `placeholder: string`, `text` (state; nil shows the placeholder only), `icon` (leading), `shape = "rounded"`
  (`rounded pill`), `size = "md"`, `on_submit`, `disabled`; the desktop's extras `validation` (a 2-point ring; inside
  an `HzFormField` the form field's when not given), `clearable` with `on_clear` (a clear button while filled),
  `mono`, `trailing` and `empty_trailing` (nodes after the text, the latter only while it is empty).
- Desktop: `HzTextField` on `HzFieldWell` (`Components/Inputs/HzTextField.swift:80`): the `well` look (web `hz-field`:
  hover lightens, focus lifts to the surface with `shadow-hz-focus`), heights 26/34/40 (`size.control_sm`,
  `size.field`, `size.field_lg`), radius field (8), pill is `$radius.full`. Caret `$horizon.color.accent`,
  placeholder `fg_subtle`.
- Web: `TextField` (`inputs-text`, reference `text-field`), `SearchField` for the pill. GPUI: `TextField/Default`,
  `TextField/States`, `TextField/Sizes`.

### HzListGroup and HzRow — `list.luau`

- Props: `HzListGroup { rows… }`; `HzRow { title, subtitle?, lead?, chevron?, action?, trailing?, content? }`;
  `lead = { icon, tone = "neutral", large = false }` (native `HzRowLead`).
- Native (`Components/HzList.swift:150`, `:74`): the group a `card` with radius card, rows stacked with 0 gap, a 1-point
  `line` separator on every row after the first, inset to the text (past the lead when there is one); a row with an
  `action` tints on press; lead tile in the tone's tint; title fg, subtitle fg_muted, one line each, truncated.
  Desktop scale: row min height `size.list_row`, padding `space.8`/`space.12`, title `text.base` medium, subtitle
  `text.sm`, lead tile `size.control_md`, radius control.
- Web: none; closest `TrackList` (`data-glide-list`). Build the reference with `bg-hz-surface shadow-hz-1
  rounded-hz-card` and rows of `h-hz-list-row`. GPUI: none (closest `TrackList/Projects`).

### HzCard — `card.luau`

- Props: `padding = "md"` (desktop `HzCardPadding`: `none sm md lg` = 0/12/16/24; the native takes a number),
  `title?`, `description?`, `elevation = "card"` (`flat card raised popover dialog`), `interactive = false`, `footer?`,
  `action`, children; `actions` slot.
- Desktop (`Components/Data/HzCard.swift:23`): surface by elevation (hzDepth `card`/`raised`/`popover`/`dialog`),
  radius card (12); interactive lifts one level on hover. Native: `depths.card`, radius 16, clipped.
- Web: `Card` (`data-cards`, reference `card-elevations`). GPUI: `Card/Elevations`, `Card/Interactive`.

### HzSectionLabel — `section_label.luau`

- Props: `text: string`, `top` (space token name, default `space.24`).
- Native (`Components/HzList.swift:211`): mono 500 caps, tracked, `fg_muted`, full width, leading; 4 side padding,
  `top` above, 8 below; role heading. Desktop scale: the web's `hz-caps` at `text.xs` (`text.xs.caps` tracking,
  `weight.caps`, mono).
- Web: none (the playground's specimen labels are `hz-caps text-hz-xs text-hz-fg-muted`): build the reference from
  those utilities. GPUI: none.

### HzLargeTitle — `large_title.luau`

- Props: `title: string`, `subtitle: string?`.
- Native (`Components/HzList.swift:234`): title 700, tight tracking, `fg`; subtitle 4 below in `fg_muted`; full width;
  role heading. Desktop scale: title `text.xxl` (26/32) semibold with `text.xxl.tight`, subtitle `text.md`.
- Web: none: build the reference from `text-hz-2xl font-semibold tracking-tight text-hz-fg` and `text-hz-md
  text-hz-fg-muted`. GPUI: none.

### HzNavBar — `nav_bar.luau`

- Props: `title: string?`, `subtitle: string?`, `on_back`, `actions` (trailing nodes).
- Native (`Components/HzBars.swift:5`): transparent bar; back is `HzIconButton { icon = "back", label = "Back" }`;
  centred title, stacked smaller with a subtitle in `fg_muted`; one line each; role heading on the title. Desktop
  scale: height `size.key` (40), padding `space.8`, gap `space.4`, title `text.md` semibold (`text.base` stacked),
  subtitle `text.xs`.
- Web: none; closest `TitleBar` (`shell-titlebar`). Build the reference from `IconButton` and text utilities. GPUI:
  none (closest `TitleBar/MacIdle`).

### HzTabBar — `tab_bar.luau`

- Props: `items: { { title, icon, badge? } }`, `selection` (state, 1-based).
- Native (`Components/HzBars.swift:68`): a pill `tray`, the selected tab a raised keycap thumb that slides; each tab an
  icon over its title, `fg` selected and `fg_muted` otherwise; a badge pill in the danger fill hangs from the tab;
  tapping the current tab does nothing; `selected` on the current tab. Desktop scale: tabs `size.key` tall, tray
  padding `space.6`, gap `space.4`, title `text.xs` medium, icons 16.
- Web: none; closest `Tabs` pill (`nav-tabs`). Build the reference from `Tray padding="sm" radius="full"` and `hz-key`
  for the thumb. GPUI: none (closest `Tabs/Pill`).

### HzSheet — `sheet.luau`

- Props: `open` (state), `style = "docked"` (`docked floating presented`), `side = "right"` (desktop `right left
  bottom`), `title?`, `description?`, `is_dismissible = true`, `on_dismiss`, children, `footer`.
- Desktop: `HzSheetPanel` (`Components/Overlays/HzSheet.swift:31`): a `dialog` surface against the region's edge
  over a scrim, bottom sheets at most 85% tall; Escape and the scrim dismiss when dismissible. Native: grab handle
  (hidden from accessibility), radius tray, `sheet` depth. Opening and closing animate with `horizon.duration.3`;
  nothing animates on mount when already open.
- Web: `Sheet` (`overlays-dialog`). GPUI: `Sheet/Right`, `Sheet/Bottom` (viewport shots).

### HzToast — `toast.luau`

- Props: `message: string`, `icon?`, `icon_tone = "risk"`, `action_title?`, `action`; plus a stack: `HzToast.show(opts)`
  / `HzToast.dismiss(id)` keeping data (never functions) in `ui.shared("horizon.toasts", {})`, shown by
  `HzToast.Stack {}` with a keyed `ui.each`, timers owned by each card's effect (Zeron's `ds/toast.luau` pattern; never
  zgx's `ui.toast`).
- Native (`Components/HzBars.swift:136`): a capsule `tray`, icon in the tone's ink, message one line, a ghost small
  button for the action. Desktop: `HzToastCard` (`Components/Feedback/HzToast.swift:286`, 360 wide, `popover`
  depth, radius card, padding 12; `HzToastOptions` title, description, tone, action, duration 5 s).
- Web: `Toaster`/`toast` (`feedback-toasts`). GPUI: `Toaster/Stack`.

### HzComposer — `composer.luau`

- Props: `placeholder: string`, `text` (state), `on_attach`, `on_send`, `busy = false`, `variant = "pill"` (`pill
  rounded`).
- Native (`Components/HzBars.swift:180`): a `tray` pill holding an attach icon button, a pill `HzField` (the tray's
  only sunken element) and a send icon button. Desktop: `HzPromptComposer` (`Components/AI/HzPromptComposer.swift:25`):
  Return sends, Shift-Return a new line; the rounded tray has radius tray. Desktop scale: field `size.field`, tray
  padding `space.8`.
- Web: `PromptComposer` `variant="pill"` (`ai-composer`, reference `prompt-composer`). GPUI: `PromptComposer/Resting`.

### HzActionBar — `action_bar.luau`

- Props: `secondary` and `primary` (HzButton props tables, made full width), or children for a free row.
- Native (`Components/HzBars.swift:213`): a pill `tray`, two equal-width buttons (secondary, then primary), padding and
  gap `space.8`. Desktop scale: buttons `size = "lg"`.
- Web: `ActionBar` (`nav-misc`). GPUI: `ActionBar/Default`, `ActionBar/Floating`.

### HzCodeBlock — `code_block.luau`

- Props: `title: string`, `icon = "file"`, `badge: string?`, `lines`: `{ { text, kind = "context" | "add" | "remove",
  number? } | { hunk = string } }` (native `HzDiffLine`, `HzDiffHunk`); desktop extras `code`, `language`,
  `show_line_numbers`; web extras `max_height`, `label`, `on_copy`, `on_insert`, `on_apply` (Insert ghost and Apply
  ai buttons after Copy) and `applied` (a success "Applied" badge before Copy, in Apply's place).
- Native (`Components/HzCode.swift:85`): an `HzCard` with no padding; a header (icon, mono title, optional `HzTag`
  badge, all `fg_muted`, a `line` below); lines in mono with a 16-wide sign column (" ", "+", "−") in fg_muted /
  success_fg / danger_fg on clear / success_tint / danger_tint; hunk headers on `hover` with a `line` above. Desktop
  (`Components/AI/HzCodeBlock.swift:44`): header 32 tall, body mono 12/20 (`text.sm`), syntax colours
  `horizon.color.syn_*`.
- Web: `CodeBlock` (`ai-code`). GPUI: `CodeBlock/Default`, `CodeBlock/Diff`.

<!-- Navigation (ZgxNavigation.NavTabs): HzTabs/HzTabPanel, HzBreadcrumbs -->

### HzTabs and HzTabPanel — `tabs.luau`

- Props: `items: { { value, label, icon?, count?, is_disabled?, is_closable? } }` (a list, or a state of one: a keyed
  `ui.each`, key `value`), `selection` (state of the selected value string, or a plain string; default the first
  item's), `variant = "pill"` (`pill underline`), `size = "md"` (`sm md`), `label` (the list's accessible name,
  default "Tabs"), `on_close(value)`, `list_inset` (underline: sideways padding inside the list, the hairline still
  full width); children `HzTabPanel { value, text?, … }`.
- Desktop (`Components/Navigation/HzTabs.swift`): pill tabs 24/28 tall (`horizon.tabs.h.pill.*`) in a `well` pill
  with 3 inset (`horizon.tabs.inset`), 2 apart, the selected one a raised keycap (`hz-key`); underline tabs 32/36
  (`horizon.tabs.h.underline.*`), 4 apart, radius chip, a 2-point fg bar (`horizon.tabs.bar`) on a `line` hairline.
  Side padding 10/12, labels `text.sm`/`text.base` medium, 14-point icons, gap 6; selected `fg`, others `fg_muted`
  and `fg` on hover. One indicator slides to the selection (`horizon.duration.3`, `horizon.ease.out`; at once under
  reduced motion), never on mount or reload. Count bubble (web `Counter`): 16 tall, at least 16 wide, 10-point
  semibold tabular `fg_muted` on `hover_2`, "99+" over 99. Closable: 6 trailing padding, a 16-point close button
  (12-point `close` glyph, `fg_subtle`, `hover_2` circle on hover) pulled 4 into it, not a Tab stop. Disabled: dimmed,
  not focusable, not chosen. Keyboard: the list is one Tab stop; Left/Right select the previous/next enabled tab
  (looping), Home/End the first/last, focus following; Delete or Backspace close a closable tab. Panels 12 below the
  list, each keeping its gap while hidden (the web's); a panel is `text.md` `fg_muted`. `role = "tab"` with
  `selected`, the list `tablist`, panels `tabpanel`.
- Web: `Tabs`/`TabPanel` (`overlays/Tabs.tsx`). GPUI: `Tabs/Pill`, `Tabs/Underline`, `Tabs/ClosableEditorTabs`.

### HzBreadcrumbs — `breadcrumbs.luau`

- Props: `items: { { label, id?, icon?, action? } }`, `max_items = 4`, `size = "md"` (`sm md`).
- Desktop (`Components/Navigation/HzBreadcrumbs.swift`): crumbs 24 tall (`horizon.breadcrumbs.h`), 6 sideways, 6
  between a 14-point icon and the label, at most 192 wide (`horizon.breadcrumbs.max_w`, the label truncating), radius
  chip; 14-point `fg_subtle` chevrons, 2 apart. A crumb with an `action` is a button (`fg_muted`, `hover_2` and `fg` on
  hover, focus ring, Space/Return); `md` shows the last crumb medium in `fg`, `sm` keeps every crumb `fg_muted` in
  `text.sm`. Over `max_items` the middle folds into an `HzIconButton { icon = "more", label = "More path segments",
  size = "sm" }` opening an `HzDropdownMenu` of the hidden crumbs (their actions), keeping the first crumb and the last
  `max_items − 2` (at least one). A named group "Breadcrumb"; the last crumb reads "…, current page".
- Web: `Breadcrumbs` (`overlays/Breadcrumbs.tsx`). GPUI: `Breadcrumbs/Default`, `Breadcrumbs/Sizes`.

<!-- end Navigation (NavTabs) -->

<!-- Navigation (ZgxNavigation.NavSteps): HzAccordion, HzStepper, HzProgressSteps, HzEmptyState. -->

### HzAccordion — `accordion.luau`

- Props: `items: { { value, title, content, icon?, meta? } }` (`content` text or a node, `icon` a name or a node),
  `type = "multiple"` (`single multiple`), `value` (state of the open values, a list of strings; a plain list is the
  items open at first), `variant = "plain"` (`plain card`).
- Native: none. Web (`components/overlays/Accordion.tsx`, `disclosure.ts`; A2UI `Accordion`): stacked Radix
  disclosures; header `min-h-10 px-3 py-2 gap-2`, `text.base` medium `fg`, hover `hover_2`; the icon 16 in
  `fg_muted`, the title truncated, the meta `text.sm` regular `fg_subtle`, a 16 chevron-down in `fg_subtle` turning
  180° open (`horizon.duration.1`); content `px-3 pb-3`, `text.md` `fg_muted`. Plain items a `line` hairline under
  each; card items `hzDepth("card")`, 8 apart. Single keeps at most one open and the open one shuts again
  (`collapsible`). Enter and Space toggle; ArrowDown/ArrowUp move between headers round the ends, Home/End to the
  first and last. Open and shut ease the content's space (`horizon.duration.3`), the content cut to it; nothing on
  mount or reload, at once under reduced motion. Header `role = "button"` with `expanded`.
- GPUI: `Accordion/Plain`, `Accordion/CardSingle`.

### HzStepper — `stepper.luau`

- Props: `steps: { { id, label, description? } }`, `current` (state, 1-based; default 1), `on_finish`, children (one
  per step: the current step's shows on the card; without one, its description, else "Step i of n").
- Native: none. Web (`components/overlays/Stepper.tsx`; A2UI `Stepper`): HzProgressSteps' nodes across the top
  (done a check, the current the accent ring around its number, the rest numbered), connectors filling as it
  advances; a done step's node is a button back to it, steps ahead are disabled; under it the card (`hover_2`,
  radius card, `space.16`), which slides up on a change of step (none on mount); then `HzButton` ghost "Back"
  (disabled on the first) and primary "Next" (on the last "Finish", calling `on_finish`), 20 apart. The current
  step's item is `selected`.
- GPUI: `Stepper/Default`.

### HzProgressSteps — `progress_steps.luau`

- Props: `steps: { { id, label, description?, status } }` (`status` `error done active pending`) or a state holding
  them (a keyed `ui.each`, `key = id`: a step written in place restyles its row alone), `orientation = "horizontal"`
  (`horizontal vertical`), `label` (the list's accessible name, default "Progress").
- Native: none. Web (`components/feedback/ProgressSteps.tsx`; A2UI `ProgressSteps`): 24 nodes (`text.xs` medium,
  tabular): done `success` with a check, error `danger` with a cross (both `on_fill`), active `surface` with a
  2-point `accent` ring and the Spinner (drawn still: docs/Gaps.md), pending `surface` with a 1-point `line_strong`
  ring and its number in `fg_subtle`; labels `text.sm` (`fg`, active medium, pending `fg_muted`, error medium
  `danger_fg`), descriptions `text.xs` `fg_subtle`. Connectors are 2-point `line_strong` pills (`space.8` either side
  across, `space.4` above and at least 16 long down) whose `success` fill grows once the step is done
  (`horizon.duration.3`, none on mount). Across, every step but the last shares the width; down, `space.12` between
  node and text, `space.16` under each. Each step is a `listitem` named "label (status)", `selected` while active.
- GPUI: `ProgressSteps/Horizontal`, `ProgressSteps/Vertical`.

### HzEmptyState — `empty_state.luau`

- Props: `title`, `description`, `icon` (a name or a node), `actions` (a node or a list), `size = "md"` (`sm md`).
- Native: none. Web (`components/feedback/EmptyState.tsx`; A2UI `EmptyState`): centred; md `gap-3 px-6 py-12`, sm
  `gap-2 px-4 py-6`; a 40 tile (radius card, `hover_2`) holding a 20 icon in `fg_muted`; the title `text.md`
  semibold `fg` (`role = "heading"`), the description `text.base` `fg_muted` at most 320 wide, the actions a row 8
  apart, 4 below. The web's mount slide-up isn't played (Rules 5).
- GPUI: `EmptyState/WithActions`, `EmptyState/NoResults`.

<!-- end Navigation (NavSteps) -->

<!-- Navigation (ZgxNavigation.NavBars): HzTray, HzToolbar/HzToolbarSeparator/HzToolbarSearch, HzSidebar -->

### HzTray — `tray.luau`

- Props: `padding = "md"` (`sm md`: 6/8 on every side), `radius = "tray"` (`key` the card radius 12, `tray` 16,
  `full` a pill), `spacing` (a space token, default `space.8`), children in a row; other props pass to the row.
- Desktop (`Foundation/HzSurfaces.swift` `HzTray`): the `tray` material (hzDepth), controls inside take the nested
  corner (`control.contain`). Web: `Tray` (`components/foundations/Tray.tsx`). Story `tray`. GPUI: `Tray/ToolbarTray`.

### HzToolbar, HzToolbarSeparator, HzToolbarSearch — `toolbar.luau`

- `HzToolbar { size = "md" (sm md), spacing = "$horizon.space.4", label = "Tools", keys… }`: an `HzTray` (padding
  by size, radius full), `role = "toolbar"`, one Tab stop (`focus_group = "horizontal"`: Left/Right, Home/End move
  between its keys); provides `horizon.toolbar = { size }`, so its `HzKey`s (ZgxOverlays, `key.luau`) default to round
  ghost keys of its size.
- `HzToolbarSeparator {}`: a vertical `HzGroove` with `space.4` clear each side.
- `HzToolbarSearch { placeholder = "Search", shortcut = {}, width = 230 (token `toolbar_search.w`), on_open,
  disabled }`: a `well` pill the toolbar's key height (40, sm 30), search icon 16, text `text.md` `fg_subtle`, `HzKbd`
  of the shortcut; padding 14 (`toolbar_search.pl`) / 6, gap 10; click, Return or Space runs `on_open`.
- Desktop: `Actions/HzToolbar.swift`. Web: `Toolbar`, `ToolbarSeparator`, `ToolbarSearch`
  (`components/actions/Toolbar.tsx`). Stories `toolbar`, `toolbar-sm`. GPUI: `Toolbar/CanvasTools`, `Toolbar/Compact`.

### HzSidebar — `sidebar.luau`

- Props: `sections` (default `HzSidebar.defaults`, the web's): `{ id, title?, items = { { id, label, icon?, badge?,
  children?, default_open? } } }`, `badge = { text = "3" }` or `{ shortcut = { "⌘", "K" } }`; `selection` (state or
  id), `collapsed` (state or boolean), `highlighted` (id: pins the hover highlight), `header(collapsed)`,
  `footer(collapsed)` (functions returning nodes), `id`.
- Desktop (`Navigation/HzSidebar.swift`): panel fill, hairline right, 240 wide (`sidebar.w`), 48 when collapsed
  (`sidebar.rail`); a 48 tall header (`sidebar.header`): slot + `HzIconButton` `panelLeft` sm (stacked in the rail);
  rows `size.list_row`, radius key, padding 10 (nested 32), gap 10, `text.base` (medium and `selected` fill when
  active, `fg_muted` otherwise, `fg` when lit), icon 16, badge `text.xs` `fg_subtle` or `HzKbd`, chevron 14 turning
  90° open; section titles `hz-caps` `fg_subtle`, grooves in the rail; footer under a hairline, padding 8. A raised
  highlight (`key` material) under the hovered row, gliding (`layout_id`) unless motion is reduced. Rows are keyed
  `ui.each` per section. The rail keeps rows with icons at depth 0 only, each with an `HzTooltip` of its label (right).
- Keyboard: one Tab stop (`focus_group = "vertical"`: Up/Down, Home/End), Return/Space activate (select, or open a
  row with children), Right opens, Left closes or moves to the parent. Rows: `role = "button"`, `selected`,
  `expanded`.
- Web: `Sidebar` (`components/overlays/Sidebar.tsx`). Stories `sidebar`, `sidebar-collapsed`. GPUI:
  `Sidebar/NestedProjects`, `Sidebar/CollapsedRail`.

<!-- end Navigation (NavBars) -->

<!-- Navigation (ZgxNavigation.NavLists): HzTree, HzTrackList, HzSessionList -->

### HzTree — `tree.luau`

- Props: `nodes` (`{ id, label, kind?, icon?, children?, status?, meta?, badge?, disabled?, label_matches? }`, a list or
  a state; `kind` an `HzFileIcon` kind, `status` `none modified added deleted conflict ignored`, `label_matches` `{ {
  first, last } }` 1-based inclusive), `expanded` (a state of a set `{ [id] = true }`, or a plain set or list) /
  `default_expanded`, `selected` (state or id) / `default_selected`, `focused = true`, `indent_guides = true`,
  `shows_icons = true`, `highlighted` (pins the hover highlight), `label = "Tree"`, `on_activate(node)`, `id`.
  `HzTree.Keyboard` is the native `HzTreeKeyboard`: `rows(nodes, expanded)`, `effect(key, rows, selected)`,
  `typeahead(typed, rows, selected)`.
- Desktop (`Data/HzTree.swift`): padding `space.6`; rows `size.row`, radius chip, indented 12 + 16 a level
  (`space.12`, `space.16`), gap 6, 8 at the end, top-level entries a point apart; a 16 chevron box (12 glyph,
  `fg_subtle`, turning 90° open with `duration.1`), `HzFileIcon` 16 (`folder-open` for an open folder; `icon`
  draws a horizon icon), the label `text.base` in its VCS colour (`vcs_*`, ignored `fg_subtle`, deleted struck
  through; matches semibold, underlined 2 in `success`), meta `text.xs` `fg_subtle`, `HzBadge` neutral sm; indent
  guides 1 wide `line_soft` 8 past each open ancestor's indent; the selection `selected` (`selected_inactive` when
  not `focused`); a raised highlight (`key` material, radius chip) under the hovered row, gliding (`layout_id`)
  unless motion is reduced. The visible rows are a keyed `ui.each` (`key = id`): opening or closing a group inserts
  or removes its rows in place.
- Keyboard (`HzTreeKeyboard`, the tree is one Tab stop; selection follows focus): Up/Down over the enabled rows,
  Home/End; Right opens a closed group, enters an open one; Left closes an open group, else goes to the parent;
  Return activates; Space selects; typing jumps to the next label starting with the typed word (a letter alone
  searches after the current row and cycles; a word builds while keys come within 0.7 s, the timer owned by an
  effect and gone once it fires). Click selects, double click toggles a group and activates, the chevron toggles.
  Rows: `role = "treeitem"`, `selected`, `expanded`, named "label (status)".
- Web: `Tree` (`components/data/Tree.tsx`). Stories `tree` (the web's demo), `tree-flat` (icons and guides off,
  matches, meta, badge, inactive selection). GPUI: `Tree/ProjectTree`, `Tree/UnfocusedSelection`.

### HzTrackList — `track_list.luau`

- Props: `items` (`{ id, label, icon?, description?, trailing?, disabled? }`, a list or a state), `value` (state or
  id) / `default_value`, `dense = false`, `label = "List"`, `highlighted`, `on_activate(id)`, `id`.
- Desktop (`Data/HzTrackList.swift`): rows `size.list_row` (`dense`: `size.row`), radius key, padding and gap
  `space.10`; icon 16 `fg_subtle` (a folder unless given), label `text.md` `fg`, description `text.sm` `fg_subtle`
  filling the row, trailing `text.xs` `fg_subtle`; the selection `selected`; the raised highlight under the pinned,
  hovered or keyboard row. Click selects, double click activates.
- Keyboard (`horizon/roving.luau`, the native `HzListNavigation`, shared with HzSessionList): one Tab stop (the
  focused row, else the selected, else the first enabled); Up/Down, Home/End move it (clamped, disabled skipped);
  Space selects, Return selects and activates. `role = "listbox"`, rows `option` with `selected`.
- Web: `TrackList` (`components/data/TrackList.tsx`). Stories `track-list`, `track-list-dense`. GPUI:
  `TrackList/Projects`, `TrackList/Dense`.

### HzSessionList — `session_list.luau`

- Props: `sessions` (`{ id, title, status, updated, branch?, changes? = { added, removed }, unread? }`, `status` an
  agent state `idle thinking acting waiting error done`), `selection` (state or id) / `default_selection`, `on_new`,
  `highlighted`, `id`.
- Desktop (`AI/HzSessionList.swift`): a 36 header ("Sessions" `text.base` medium heading, 10 in; `HzIconButton`
  plus "New session" secondary sm, 4 from the end), rows 4 below; each padded `space.8` × `space.10`, radius key:
  `HzStatusDot` (idle; thinking and acting ai; waiting warning; error; done success), the title `text.base`
  (semibold when unread), an 8 warning dot ringed 2 in `surface` while waiting, the time `text.xs` `fg_subtle`
  tabular; under it, 18 in, the branch chip (18 tall, radius chip, `hover_2`, branch glyph 12, mono `text.xs`
  `fg_muted`) and `+added` `success_fg` / `−removed` `danger_fg` (mono `text.xs`) at the end; the selection
  `selected`; the raised highlight under the hovered row.
- Keyboard (`roving.luau`): one focused row (the selection, else the first), Up/Down (no wrap), Home/End; Return or
  Space selects it; a click selects. Rows `option` named "title, state, Unread, branch, time".
- Web: `SessionList` (`components/ai/SessionList.tsx`). Story `session-list` (static: the working dot doesn't
  pulse). GPUI: `SessionList/Selected`.

<!-- end Navigation (NavLists) -->

<!-- Agent: Blueprint (ZgxBig.ZgxBlueprint) -->

### HzBlueprint — `blueprint.luau`

- Props: `title`, `nodes = { { id, label, detail?, kind? (agent service stream function store library external;
  default service), group? } }`, `groups = { { id, label, parent? } }`, `edges = { { from, to, label?, kind? (data
  async dependency) } }`, `flows = { { id, label, steps = { { from, to, text } } } }`, `flow` (binding: the flow's
  id, default the first), `step` (binding, from 1; the web's and native's are from 0), `level` (binding: the open
  group's id, `""` the whole diagram), `height` (canvas, default 420, narrow 380), `on_node_click(id)`. The layout
  and rules are `blueprint_layout.luau`: `layout{ nodes, groups, edges, level, narrow, margin }` is the web's
  `layoutBlueprint` line for line (`blueprintLayout.ts`; tested against its output), the rest native
  `HzBlueprintLogic` (`fit`, `zoom`, `edge_states`, `lit`, `crumbs`, `summary`, `next_focus`, `reveal`).
- Desktop (`AI/HzBlueprint.swift`, `HorizonCore/Agent/HzBlueprintLayout.swift`; agent-components.md "Blueprint"):
  the agent card (`agent_thread.card`). Header `blueprint.px` × 12, 10 apart: title `text.md` semibold over the
  summary (`text.xs` fg_muted) or the breadcrumb (`text.sm`, `blueprint.crumb_gap`, a 20 round up chevron); the
  flow menu (secondary sm: play, label, chevron); a full-radius well of ghost 26 round keys (−, the mono xs
  percent, +, fit); a secondary round full-screen key. Narrow: two rows 8 apart. The canvas: panel with the dot
  grid (`depth.grid_dot` every 16); open groups a `well` at radius tray (depth 1) or a dashed `line_strong` card on
  `depth.bp_group`, their caps label (`blueprint.label`, mono medium fg_subtle, the count at 70%) 9 down and 12 in
  (narrow: from the right); closed groups (narrow overview) a well card with the node count and a chevron; nodes
  card-radius buttons padding 10, `blueprint.node_gap`: the 28 kind chip (radius key, 16 glyph; tints by kind,
  agent `depth.bp_agent`), label `text.base` medium, detail mono `text.xs`; external nodes dashed and clear; the
  current step's nodes `depth.bp_ring` (2 accent, 6 accent 18%) with `shadow.elevation2`. Edges as tinted SVG:
  1.5 `line_strong` with 8 arrows, async dashed 5 5, dependency 1.5 4 (round caps); past accent, current accent
  2.25 dashed 6 4 with the `depth.bp_glow` drop shadow, next accent at 45% dashed 4 4; chips 18 tall, `text.xs`, radius
  chip, a 1-point ring (flow chips accent_fg on `depth.bp_chip_ring`, current on accent_tint, next at 75%). Ports
  pill, dashed, `text.xs`. Legend (wide) and the 104 × 60 minimap bottom left and right; narrow, a zoom pill. The
  step bar (wide): a hairline, prev/next secondary round keys, dots (6; current 16), "Step n of N" xs semibold
  accent_fg, the text `text.sm`, the edge's chip (`blueprint.chip_px`, mono xs medium on accent_tint). Narrow:
  dots, count and chip; the text; Back (secondary) and Next (primary) 36 tall, each half.
- Behaviour: drag (4 points) pans, Cmd/Ctrl+wheel and pinch zoom at the pointer, the buttons and + − by 1.2 within
  0.4–2, 0 and fit scale down only, centred; a group's label or a double click opens it, Escape and the breadcrumb
  go up; arrows move focus between nodes and group labels; Enter clicks; full screen is the same diagram (its
  bindings shared) on a modal over the window. The current edge's dashes march (10 a 0.8 s) only while a step is
  current and reduced motion is off.
- Web: `Blueprint` (`components/ai/Blueprint.tsx`, `blueprintLayout.ts`). Stories `blueprint`, `blueprint-flow`,
  `blueprint-group`, `blueprint-narrow`, `blueprint-own`. GPUI: `Blueprint/Wide`, `Blueprint/GroupOpened`,
  `Blueprint/PhoneOneLevel`, `Blueprint/YourOwnDiagram`.

<!-- end Agent: Blueprint -->

<!-- Agent: cards (ZgxBig) -->

### HzThreadMessages, HzReplyField — `agent_thread.luau`

- `HzThreadMessages { replies }` (a list or list state of `{ id?, author, text, meta?, agent? }`, native
  `HzThreadReply`); `HzReplyField { placeholder, label?, disabled?, auto_focus?, on_send(text), on_cancel? }`. The
  module also holds what the agent cards share: `card(props)` (surface, `shadow.elevation1`, a 1-point `line_soft`
  ring, radius card), `narrow`/`only_narrow`/`only_wide` (container queries at the web's `@max-[32rem]`), `text`
  (agent text with `inline code` on a hover_2 chip), `caps`, `round` (the 24 round ghost icon button), `ai_text`
  (the `text-hz-ai` gradient as a layer shader), `section` (12 above a hairline), and the echo rules (`shown`,
  `adding`: a reply shows at once and stays until the host's thread changes).
- Desktop: `AI/HzAgentThread.swift` (`HzThreadMessages`, `HzReplyField`, `hzAgentCard`). Replies 10 apart: a 20
  avatar (initial `agent.initial` 10/12 semibold on hover_2, or the `bg-hz-ai` fill with a 12 sparkle), name
  `text.sm` semibold and meta `text.xs` fg_subtle 8 apart, the text `text.sm` a point below. The field: the field
  well (`size.field`, radius field, padding 10, `text.base`), a 24 round send button pulled 4 into its end; Return
  sends and clears, Escape calls `on_cancel`.
- Web: `ThreadMessages`, `ReplyField`, `InlineText` (`components/ai/thread.tsx`). Shown inside `question` and
  `review-finding`.

### HzQuestion — `question.luau`

- Props: `title`, `description?`, `options = { { id, label, description?, pros?, cons?, recommended?, effort?
  ("low" "medium" "high"), detail? } }`, `multiple = false`, `allow_other`, `allow_more`, `value` (binding: a list
  of ids; `"other"`, `"more"` reserved), `other_text` (binding), `more_text` (binding: Tell me more's text),
  `more_placeholder` (default "What should the agent explain?"), `submit_label` (default "Send answer"), `status` (`open sending answered`; a state or value
  is the host's, nil answers in place), `thread` (list or state), `open` (binding; an answered question starts
  closed), `disabled`, `on_submit(value, other_text?)`, `on_reply(text)` (shows the reply field), `id`.
  `HzQuestion.logic` holds the native `HzQuestionLogic` rules; `HzQuestion.row`/`.list` are the shared option rows.
- Desktop (`AI/HzQuestion.swift`): the agent card, padding 16 (narrow `agent.narrow_p` 14), 12 between. Header 10
  apart: an 18 dashed `line_strong` ring (answered: the success fill with a 12 check), title `text.md` semibold over
  the description (answered: "Answered · N replies"), the answer badge (18, `agent.badge_px`, success tint, ≤ 45%),
  a 24 chevron. Rows in one card-radius list with a `line` ring and hairlines: min 40 (narrow 48), padding 12, gap
  10, the 16 mark (`well`; on: the ink fill with a 6 on-ink dot or a 12 check), label `text.base` medium, "★
  Recommended" in the AI text gradient (narrow: the star), the description truncated (hidden narrow and open), "Your
  pick", a 24 chevron when it has details; the picked row `depth.pick` (accent 7%). Open: padding 0 12 12
  `agent.trade_offs` (38; narrow 12), the description, gains and costs on panel (radius key, `line_soft` ring, 10 12,
  two columns 12 apart; narrow one column 8 apart), the footnote `text.xs`. Other: the mark, "Other", a field well.
  Tell me more: a pill card (min 38, `line` ring), radio mark, chat 14, "Tell me more" `text.sm` semibold, the hint
  (hidden narrow); picked, the card takes the card corner and opens a field well under the row (12 in, 10 below)
  bound to `more_text`. Footer: the status line `text.xs` fg_subtle and Send (`submit_label`; "Ask" while Tell me
  more is the pick; primary sm; narrow lg). The
  conversation under a hairline: "Conversation" caps, the thread, the reply field. Up/Down move the single answer;
  Cmd-Return sends from anywhere in it.
- Web: `Question` (`components/ai/Question.tsx`; agent-components.md). Stories `question`, `question-multiple`,
  `question-answered`, `question-narrow`, `question-tell-me-more`. GPUI: `Question/OneAnswer`, `Question/SeveralAnswers`, `Question/Answered`,
  `Question/Phone`.

### HzDecisionCard — `decision_card.luau`

- Props: `title`, `options` (HzQuestion's; the web's `title` is read as the label), `value` (binding of the picked id;
  default the recommended option, else the first), `on_confirm(id)`, `id`.
- Desktop (`AI/HzQuestion.swift` `HzDecisionCard`): a `card` surface (no ring), padding 16 (narrow 14), 12 between; a
  16 `ai_2` sparkle and the title (`text.md` semibold) 6 apart; HzQuestion's single-answer rows (no Other, Tell me more
  or thread), the picked row open at first, picking opens it, the chevron alone toggles; Confirm (primary sm, narrow
  lg) at the end, disabled with nothing picked. Up/Down move and pick.
- Web: `DecisionCard` (`components/ai/DecisionCard.tsx`). Stories `decision-card`, `decision-card-other`. GPUI:
  `DecisionCard/Recommended`, `DecisionCard/AnotherOptionSelected`.

### HzReviewFinding — `review_finding.luau`

- Props: `findings` (list or state of native `HzFinding` in snake_case: `id severity (blocker major minor nit) title
  file line end_line? reviewer? category? code? code_start? reasoning? fix? (unified lines) fix_start? status? (open
  applying resolved dismissed) resolution? replies?`), `active` (binding of the open id; default the first
  unsettled), `apply_hint`, `disabled`, `on_apply_fix(id)`, `on_reply(id, text)`, `on_dismiss(id)`,
  `on_reopen(id)`, `id`. `HzReviewFinding.logic` holds the native `HzReviewFindingLogic` rules.
- Desktop (`AI/HzReviewFinding.swift`): the open finding's agent card (padding 16, narrow 14, 12 between): the
  severity badge (18, `agent.badge_px`, xs medium, 11 icon; blocker danger fill, major warning tint, minor info
  tint, nit hover_2), the title `text.md` semibold over "Found by X · category" (2 apart), the location chip (22,
  hover_2, mono `text.sm` accent_fg, 12 file icon; narrow on its own line). Code blocks: inset, `line_soft` ring,
  radius card, a `code.header` panel header (12 in, 6 at the end) over a `line_soft` line, the body 6 above and below,
  rows `code.line` (narrow 18) scrolling sideways; the excerpt's numbers 40 wide (narrow 30), flagged lines
  `depth.flag_*`; the fix's two number columns 34, the sign column `code.sign`, added rows success_tint, removed
  danger_tint struck after their indentation, a 26 round Copy. Reasoning `text.base` on `agent.reasoning_line`.
  Actions 8 apart: Apply fix (primary, check), Reply (secondary, reply), Dismiss (ghost, x), sm (narrow lg, each
  flex 1), the hint at the end (hidden narrow); applying: Apply busy, Reply and Dismiss disabled. Replies and the
  reply field (Escape closes it) under a hairline. Settled: one row (min 48) with Reopen. The others card (padding
  4 0): "N more findings in file", "K resolved", rows min 40 with a `line_soft` hairline, the whole row a button.
- Web: `ReviewFinding` (`components/ai/ReviewFinding.tsx`; agent-components.md). Stories `review-finding`,
  `review-finding-narrow`. GPUI: `ReviewFinding/Blocker`, `ReviewFinding/Phone`.

<!-- end Agent: cards -->

<!-- Agent: Review (ZgxBig.ZgxReview) -->

### HzDiffReview — `diff_review.luau`

- Props: `files` (a list or a list state of native `HzDiffFile`: `{ path, kind?, language?, added?, removed?, hunks =
  { { id, header, lines = { { text, diff? ("add" "remove") } }, status? ("pending" "accepted" "rejected") } } }`),
  `view` (binding of `"unified" | "split"`), `default_view = "unified"`, `on_hunk_decision(file, hunk_id,
  decision)` (`file` 1-based), `on_accept_all`, `on_reject_all`. A decision writes the hunk's `status` into a `files`
  state (`set_key`), else is kept by the review. `HzDiffReview.numbered`, `.split`, `.counts`, `.summary` are the
  native `HzDiffReviewLogic` rules.
- Desktop (`AI/HzDiffReview.swift`): 12 between; the summary tray (radius card, padding 8, `diff.summary_pl` start,
  12 gap): "N files changed" `text.base`, +added success_fg, −removed danger_fg, HzSegmented sm (Unified, Split),
  Reject all (secondary sm) and Accept all (ai sm, check), both off with nothing pending. A file is a `card` (clipped)
  with a `diff.header` disclosure (8 in, 8 gap, a 16 chevron turned 90 open, HzFileIcon, the mono `text.sm` path,
  the counts `text.sm`), its hunks under a `line` hairline: a `diff.hunk` strip on hover_2 (12 in, mono `text.xs`
  fg_muted), Reject / Accept (secondary sm, 14 x / check in danger_fg / success_fg) 2 down and 8 in from its end,
  shown on hover and while focus is in the hunk; unified rows `code.line` tall: two `diff.number` columns (mono
  `text.xs` subtle, 8 in, end-aligned), the `code.sign` column, the text (syntax colours by the file's language) 12
  short of the end, tints success_tint / danger_tint the body's width, scrolling sideways; split rows pair each run of
  removals with the additions after it, wrapping, a missing side on panel, the after side behind a `line` hairline.
  A decided hunk is a `diff.receipt` row (8 gap, 12 in, `text.sm`): accepted on success_tint in success_fg, rejected
  fg_subtle and struck; it takes focus when its buttons had it.
- Web: `DiffReview` (`components/ai/DiffReview.tsx`). Stories `diff-review`, `diff-review-split`,
  `diff-review-statuses` (DEMO_DIFF). GPUI: `DiffReview/Unified`, `DiffReview/Split`, `DiffReview/HunkStatuses`.

### HzWorkflowGraph — `workflow_graph.luau`

- Props: `nodes` (`{ id, label, kind? ("trigger" "agent" "tool" "condition" "output", default tool), status?
  ("idle" "running" "done" "error"), detail? }`), `edges` (`{ from, to, label? }`), `direction = "vertical"`
  (`horizontal`), `on_node_click(id)`. `HzWorkflowGraph.layout`, `.target`, `.move`, `.rounded_path` are the native
  `HzWorkflowLayout` rules; `.STATUS_TEXT` the web's FLOW_STATUS_TEXT.
- Desktop (`AI/HzWorkflowGraph.swift`): the layered layout (`flow.*`: nodes `node_w`×`node_h`, `pad`,
  `sibling_gap`, `rank_gap.*`, lanes `lane_gap`/`lane_step`, `label_room`) in a surface well (radius card, a `line`
  ring, the `depth.grid_dot` dot grid every `flow.grid`), centred, scrolling sideways when wider. Connectors are
  canvas paths rounded `flow.corner`, `flow.stroke` wide, `line_strong` with a `flow.arrow` head; into a running node
  dashed (`flow.dash`/`dash_gap`) in ai_2, flowing a period each `flow.period` only while motion isn't reduced.
  Labels: a chip (radius chip, 6 in, `text.xs` fg_muted, `line` ring). Nodes: card buttons (surface, radius card,
  12 in, 10 gap): the `flow.chip` kind chip (radius key, the kind's tint and glyph), label `text.base` medium over
  the detail `text.sm` muted, HzStatusDot (idle, ai, success, error) 12 down; a `line` ring and elevation 1 (2 on
  hover), running the AI ring and glow, error the `depth.ring_danger` ring. One Tab stop (`focus_group`); arrows move
  ahead/back/across along the graph; Return, Space and clicks run `on_node_click`.
- Web: `WorkflowGraph` (`components/ai/WorkflowGraph.tsx`). Story `workflow-graph` (DEMO_FLOW). GPUI:
  `WorkflowGraph/Vertical`.

### HzInsightCarousel — `insight_carousel.luau`

- Props: `insights` (`{ id, title, value?, delta?, body?, series?, tone? }`), `page_size = 3`, `page` (binding,
  1-based), `default_page = 1`. `HzInsightCarousel.pages`, `.clamp` are the native `HzInsightPaging` rules.
- Desktop (`AI/HzInsightCarousel.swift`): `page_size` equal grid columns 12 apart, each an HzCard (md) holding an
  HzStat (title, value or "n/a", delta, series, tone) and the body `text.sm` muted; with more than one page a centred
  pager 12 below (4 gap): Previous / Next (HzIconButton ghost sm, off at the ends; pressed into an end, focus goes
  to the current dot), a `control_sm` dot per page (the current an `insight.dot_on` ink pill, the others an
  `insight.dot` line_strong dot), "Page N of M" `text.sm` muted 8 after. A new page rises `insight.slide` and fades
  in over `duration.3` (`ease.out`), never on mount, at once under reduced motion.
- Web: `InsightCarousel` (`components/ai/InsightCarousel.tsx`). Story `insight-carousel` (DEMO_INSIGHTS). GPUI:
  `InsightCarousel/PageOne`.

<!-- end Agent: Review -->

### Shell (ZgxShell)

HorizonDesktop's `Shell/` (and `Foundation/HzSurfaces.swift`'s `HzGroove`) at desktop scale. Free sizes are
`horizon.shell.*` and `horizon.groove.*` tokens, read from the web components by `tools/shell_tokens.py` (a step of
`tools/generate.py`); the traffic lights are `horizon.color.traffic_1`–`3`. Tests: `tests/shell.test.luau`
(fixtures `tests/fixtures/shell.luau`, `shell_stories.luau`), `tests/shell_editor.test.luau`,
`tests/shell_pages.test.luau`.

### HzAppFrame — `app_frame.luau`

- Props: `tool_windows` (state of `{ left_open, right_open, bottom_open, bottom_tool = "console" | "issues" }`, native
  `HzToolWindows`; else its own: every given panel open, the console), `left_width`, `right_width`,
  `bottom_height` (states; defaults 280/380/220, ranges 200–480, 280–640, 120–480: `horizon.shell.frame.*`),
  `left_stripe`, `right_stripe` (`{ top, bottom }` HzDockBar items; default the web's stripes without counts),
  `on_tool_window_press(side, id, pressed)`, `style = "window"` (`window embedded`), slots `title_bar`, `left`,
  `right`, `bottom` (a node, or a function of the bottom tool), `editor`, `status_bar`.
- Desktop (`Shell/HzAppFrame.swift:105`): title bar, a dock bar each side, panels on the canvas 6 apart in bare
  HzSplitPanes that slide open and shut; panel cards `panel` (elevation 1, radius card), the editor `surface`; the
  stripes drive the panels (files → left, console/issues → bottom, switching the tool while open, apollo → right);
  a panel's Hide collapses its slot (focus to its stripe); F6/Shift-F6 cycle the regions (title bar, left stripe,
  left, editor, bottom, right, right stripe, status). `embedded`: radius window, elevation 4.
- Web: `AppFrame` (`shell-ide`). Story `app-frame`. GPUI: `AppFrame/Defaults`.

### HzTitleBar — `title_bar.luau`

- Props: `project?`, `branch?`, `platform = "mac"` (`mac windows linux`), `lights = "drawn"` (`drawn native`),
  `ai_active = false`, `on_stop?`, `on_search`, `on_settings`, `on_ask_apollo`, `on_project_click`,
  `on_branch_click`, `run_widget` (node), `actions` (replaces the keys); `on_minimize`, `on_maximize`, `on_close`
  (the drawn window buttons; docs/Gaps.md). `HzTitleBar.light_origin(index, size, height?, leading?)` is
  `HzTrafficLightLayout.origin` for a host's `traffic_lights`.
- Desktop (`Shell/HzTitleBar.swift:149`, `HzWindowChrome.swift`): 44 tall (`shell.titlebar.h`), 12 in, parts 6
  apart; mac traffic lights (12 dots 8 apart, 12 after); the project chip (an 18 `cat_2` monogram, 9-point
  semibold), the branch chip (muted, git-branch); the run widget; ghost round sm keys 4 apart (Stop all + a 16
  groove with `on_stop`, Ask Apollo in the ai tone, pressed with a live dot and the `ai_glow` while `ai_active`,
  Search, Settings); Windows and Linux end with minimise, maximise, close icon buttons. The bar drags the window
  (`window_drag`). Chips: `shell_chip.luau` (web `CHIP`: 28 tall, 12 in, 8 apart, base medium, 14 icons).
- Web: `TitleBar` (`shell-titlebar`). Stories `title-bar`, `title-bar-windows`. GPUI: `TitleBar/MacIdle`,
  `TitleBar/WindowsBuilding`.

### HzRunControl — `run_control.luau`

- Props: `configurations` (default the web's three), `configuration` (state), `status = "idle"` (`idle running
  debugging building`), `on_run`, `on_debug`, `on_stop`.
- Desktop (`Shell/HzTitleBar.swift:66`): the chip opens a radio menu of the configurations (HzDropdownMenu);
  idle: fg chip, Run and Debug; running/debugging: the chip in the success/info tint with a 6-point fill dot,
  Rerun and a danger Stop; building: the warning chip over an indeterminate xs HzProgressBar (16 in), Stop.
- Web: `RunControl`. Story `run-control`. GPUI: `RunControl/Statuses`.

### HzSplitPane — `split_pane.luau`

- Props: `axis = "horizontal"`, `size` (state) / `default_size = 280`, `min = 160`, `max = 640`, `fixed =
  "first"`, `bare`, `collapsed` (value, state or function), `animated`, `label = "Resize"`, `first`, `second`.
- Desktop (`Shell/HzSplitPane.swift:53`, `HzSplitPaneMath`): a 1-point `line` divider with a 6-point hit area,
  accent while hovered, focused or dragged; drag; arrows step 16 (`shell.split.step`, reversed for a second fixed
  pane), Home/End to min/max; panes padded 12, text sm muted. `bare`: unpadded, a 6 gap with a 2 accent line and the
  focus ring. `collapsed` hides the sized pane and divider, sliding (`duration.2`) when `animated`, content kept at
  its open size and clipped from the divider's side. Accessible as a slider (value, min, max, step).
- Web: `SplitPane` (foundations). Story `split-pane`. GPUI: `SplitPane/Horizontal`.

### HzDockBar and HzDockPanel — `dock.luau`

- Props: `HzDockBar { side = "left", top, bottom, active (state) / default_active, pressed (ids: list, state or
  function), on_press(id, next) }`, items `{ id, label, icon, badge?, is_disabled? }`; `HzDockPanel { title, tabs =
  { { id, label, count? } }, active_tab (state) / default_active_tab, actions, on_hide, children }`.
- Desktop (`Shell/HzDock.swift:59`, `:179`): the bar 44 wide, 32 buttons (radius field, 16 icons) 4 apart from 4,
  open items the raised highlight, the rest muted, tinting on hover, badges the count bubble (`count_bubble.luau`,
  web `Counter`) at the top right, tooltips toward the content, one Tab stop (Up/Down). The panel: a 40 header
  (title sm semibold 14 in, actions and Hide 8 from the end), underline sm HzTabs inset 10, a scrolling body; a
  `panel` card (elevation 1) alone, flush in an HzAppFrame slot (context `horizon.frame.panel`).
- Web: `DockBar`, `DockPanel`. Stories `dock-bar`, `dock-panel`. GPUI: `DockBar/LeftAndRight`,
  `DockPanel/ConsoleWithTabs`.

### HzEditorTabs — `editor_tabs.luau`

- Props: `tabs` (list or state of `{ id, label, kind?, is_dirty?, is_pinned?, is_preview? }`, keyed by `id`),
  `active` (state) / `default_active`, `on_close(id)?`, `actions`. `HzEditorTabs.Logic` is `HzEditorTabsLogic`.
- Desktop (`Shell/HzEditorTabs.swift:71`): 40 tall, 6 in, tabs 2 apart, 30 tall (radius control), 12 before the 14
  file icon, 7 to the label, 28 after it for the 16 slot (close on hover/focus and at rest on the selected clean tab,
  the dirty dot, the pin); selected the raised highlight, others muted with a `hover_2` hover; preview italic;
  scrolls sideways with 20 fades; Left/Right, Return/Space, Delete/Backspace (focus to the neighbour), ⌘W.
- Web: `EditorTabs`. Story `editor-tabs`. GPUI: `EditorTabs/DirtyPreviewPinned`.

### HzPathBar — `path_bar.luau`

- Props: `segments = { { label, kind?, icon? } }`.
- Desktop (`Shell/HzEditorTabs.swift:319`): 28 tall between `line_soft` hairlines, 16 in, text sm muted, the last
  segment fg, segments 6 apart after 12 subtle chevrons; not interactive.
- Web: `PathBar`. Story `path-bar`. GPUI: `PathBar/Default`.

### HzStatusBar and HzStatusBarItem — `status_bar.luau`

- Props: `HzStatusBar { progress = { label, value? }?, leading, trailing }` (neither: the web demo bar,
  `HzStatusBar.DefaultItems()`, values `HzStatusBar.DEMO`); `HzStatusBarItem` (`HzStatusBar.Item`) `{ text, icon?
  (name or node), tone = "neutral", tooltip?, mono, shimmers, action? }`.
- Desktop (`Shell/HzStatusBar.swift:113`, `:9`, `:179`): 30 tall, 12 in, 2 apart; items 22 pills, 8 in, 12 icon 6
  before text sm, the tone's text (neutral muted; ai's hue on the icon), a button tinting on hover with an action,
  focusable with a tooltip; progress a 120 xs bar and its label, 8 in, 4 before the items.
- Web: `StatusBar`, `StatusBarItem`. Stories `status-bar`, `status-bar-progress`. GPUI: `StatusBar/Default`,
  `StatusBar/Progress`.

### HzGroove — `groove.luau`

- Props: `orientation = "vertical"` (`vertical horizontal`), `length = "$horizon.groove.length"` (18; the title
  bar's `groove.short`, 16).
- Desktop (`Foundation/HzSurfaces.swift:168`): 1 wide, a pill, the groove gradient; horizontal full width × 1;
  hidden from accessibility.
- Web: `Groove`. Story `groove`. GPUI: `Groove/VerticalInTray`.

### HzCodeEditor — `code_editor.luau`

- Props: `lines` (native `HzCodeLine`: `{ tokens = { { text, kind? } }, marker = "added" | "modified" | "deleted"?,
  diff = "add" | "remove"?, ghost? }`, a list or a state of one; a state's rows are keyed by a line's optional `id`,
  else by position) or `code` + `language` (syntax.luau `highlight`), `first_line = 1`, `caret_line?`, `selection =
  { from, to }?`, `shows_gutter = true`, `font_size = 13` (12, 13, 14: `text.sm`/`base`/`md` on
  `shell.editor.line.sm`/`base`/`md`), `breakpoints` (state of a list of line numbers: zgx state tables take no
  integer keys, so the native's `Set<Int>` is the web's `number[]`) or `default_breakpoints`, `label = "Code
  editor"`, `inline_hints = { [line] = Node }`.
- Desktop (`Shell/HzCodeEditor.swift`): `surface`, 10 above and below, scrolling both ways. Gutter 16 + 34 + 3
  (`shell.editor.breakpoint`, `.number`, `.marker`): the breakpoint toggle (a 9-point `danger` dot, a 2-point
  `depth.editor_breakpoint_ring` when set, `depth.editor_breakpoint_hover` under the pointer), the number (mono
  `text.xs`, `fg_subtle`, tabular, 12 from its right), the VCS marker (`vcs_*`, radius chip). The gutter is one Tab
  stop (`focus_group`): Up/Down/Home/End move, Return/Space toggle; each toggle is "Toggle breakpoint on line N",
  `selected` when set. Row fills: `caret_row`, then `selected`, then `success_tint`/`danger_tint` with a `+`/`−` sign
  2 in. Code 14 in (`shell.editor.pl`), 16 after (`.pr`): indent guides (a 1-point `line` hairline at each full
  4-space indent, the font's line tall), comments italic, the caret (2 × 1.15em, `fg`, its foot on the text's,
  static), the ghost in italic `fg_subtle` and the "Tab to accept" `key` chip (20 tall, 10 after), hints 24 after.
  Each line is labelled "Line N".
- Web: `CodeEditor` (`components/shell/CodeEditor.tsx`; minimap and `wrap` not offered, as the native). Story
  `code-editor` (640×420 on surface: DEMO_CODE_LINES, caret 11, breakpoint 8). GPUI: `CodeEditor/DiffAndErrorLens`.

### HzTerminal — `terminal.luau`

- Props: `lines` (`{ text, tone = "default" | "muted" | "success" | "warning" | "danger" | "info" | "accent",
  is_prompt = false }`, a list or a state of one, keyed by an optional `id`, else by position), `prompt = "❯"`,
  `cwd?`.
- Desktop (`Shell/HzTerminal.swift`, output only): mono `text.sm` on 20-point lines (`shell.terminal.line`), `inset`,
  12 at the sides and 8 above and below, scrolling; each line in its tone's ink (`fg`, `fg_muted`, `*_fg`); a prompt
  line starts with the prompt (`fg_muted`) and the cwd (`accent_fg`), 8 apart; an empty line is 16 tall
  (`shell.terminal.min_h`); long lines wrap, spaces kept. A `group` named "Terminal output".
- Web: `Terminal` (`components/shell/Terminal.tsx`; its input line, session tabs and `ansi` aren't offered, as the
  native). Story `terminal` (560×260 on inset: DEMO_TERMINAL in ~/kotlin-service). GPUI: `Terminal/AnsiOutput`.

### HzProblemsList — `problems_list.luau`

- Props: `problems` (native `HzProblem`: `{ id, severity = "error" | "warning" | "info" | "hint", message, file, line,
  column?, source?, quick_fix? }`, a list or a state of one), `group_by_file = true`, `on_open(problem)`,
  `on_quick_fix(problem)`. `HzProblemsList.Logic` is `HzProblemsListLogic` (`files`, `nodes`, `summary`, `handle`).
- Desktop (`Shell/HzProblemsList.swift`): a `size.row` summary strip ("2 errors · 1 warning", "No problems"; 12 in,
  `text.sm` `fg_muted`, a 1-point `line` hairline under), then the tree on `surface`, padded 6. File rows: 6 in (8
  at the end), a 12 chevron in 16 (`fg_subtle`) turning 90° on a toggle (`horizon.duration.1`, at once under reduced
  motion, never on mount), the 14 `HzFileIcon` (`kind_from_name`), the name `text.base` medium, its count bubble; an
  open group 4 below its last problem. Problem rows (24 in grouped, 12 flat, 8 between): the severity's icon 14 in
  `tone.desktop(…).glyph` (error/`error` danger, warning/`warning`, info/`info`, hint/`help` neutral), the message,
  then file (flat only, `text.sm`), source (`text.xs`) and line:column (`text.sm`, tabular), `fg_muted`, 8 apart with 8
  before, and a `control_sm` slot whose lightbulb (`HzIconButton` sm, "Quick fix: …") shows on hover and keyboard
  focus. Rows `size.row`, radius chip; hover is the raised highlight (`roving.highlight`, gliding over
  `horizon.duration.2`). One Tab stop (role tree "Issues", rows treeitem "Error: message", file rows `expanded`):
  Up/Down/Home/End move; Left/Right close, open and step between a file and its problems; Enter/Space open a problem
  (toggle a file); Right on a problem with a fix puts focus on its lightbulb (Escape or Left come back, Enter applies
  it). Rows are a keyed `ui.each` (`f:<file>`, `p:<id>`).
- Web: `ProblemsList` (`components/shell/ProblemsList.tsx`). Stories `problems-list` (560×320 on surface: DEMO_PROBLEMS
  grouped) and `problems-list-flat` (640×240, flat). GPUI: `ProblemsList/GroupedByFile`,
  `ProblemsList/FlatEverySeverity`.

### HzSettingsLayout — `settings_layout.luau`

- Props: `tree` (native `HzSettingsNode`: `{ id, label, children?, badge? }`, a list or a state of one), `selected`
  (state of an id) or `default_selected` (else the first node), `search` (state; its own when not given),
  `is_modified = false` (value, state or function), `on_cancel`, `on_apply`, `on_ok`, `content(selected_id) -> Node`.
  `HzSettingsLayout.Tree` is `HzSettingsTree` (`group_ids`, `path`, `filter`: HzFuzzy's `match`, its character spans
  given to HzTree as byte spans).
- Desktop (`Shell/HzSettingsLayout.swift`): a `card` (elevation 1, radius card, clipped). Aside
  `shell.settings.aside` wide on `panel`: `HzSearchField` sm ("Search settings") 10 in, Down moving into the tree;
  then `HzTree` (`indent_guides = false`, `shows_icons = false`, "Settings pages"), every group open at first; while
  searching (fuzzy, matches marked) every group of the result shows open and toggles are ignored; none found:
  'No settings match “q”' (`text.sm` `fg_subtle`, 16/12 in). Page: a `shell.settings.header` header 24 in with the
  breadcrumb title (`text.lg` semibold, role heading; parents `fg_muted`, " › " `fg_subtle`, the page `fg`) and
  `HzBadge { text = "Modified", tone = "warning", size = "sm" }` 10 after it while modified; the content scrolling
  (24 at the sides and below, 8 above); a `shell.settings.footer` footer under a 1-point `line` hairline: Cancel
  (ghost), Apply (secondary, disabled unless modified), OK (primary), 8 apart at the end, 24 in.
- Web: `SettingsLayout` (`components/shell/SettingsLayout.tsx`). Story `settings-layout` (760×460 on canvas: the web's
  DEFAULT_TREE on Apollo › Models, three `HzSwitch` rows as the page, the same children on the web). GPUI:
  `SettingsLayout/ApolloModels`.

### Display (ZgxDisplay)

Badges, avatars, chips, metrics and the streaming caret, at desktop scale where HorizonDesktop has the component.
Nothing animates on mount; remote pictures (avatar `src`, chip `avatarUrl`) are not drawn (docs/Gaps.md, Display).
Tests: `tests/display.test.luau` (fixtures `tests/fixtures/display.luau`).

### HzBadge — `badge.luau`

- Props: `text: string`, `tone = "accent"` (a desktop tone: `neutral accent success warning danger info ai`),
  `variant = "soft"` (`soft solid outline`), `size = "md"` (`sm md`), `icon` (leading).
- Desktop (`Components/Data/HzBadge.swift:20`): a pill of xs medium text, heights and padding `horizon.badge.*` /
  `horizon.badge_sm.*`, the icon 4 before the text; soft paints the tone's tint with its text, solid the tone's fill
  (ai the AI gradient), outline a 1-point ring in the tone. The ai tone keeps body text, its hue on the icon only.
  Not interactive.
- Web: `Badge` (`components/data/Badge.tsx`). Story `badge` (560×160 on surface). GPUI: `Badge/Soft`.

### HzAvatar, HzAvatarStack — `avatar.luau`

- Props: HzAvatar `name: string`, `size = 24` (16, 20, 24, 32, 40; others take the nearest step's type), `status?`
  (`online busy away offline`), `bot = false`. HzAvatarStack `people` (list of `{ name }`), `max = 3`, `size = 24`.
  The module exports `initials(name)` (the web's; HzResourceChip's monogram).
- Desktop (`Components/Data/HzAvatar.swift:10`): a circle with the initials (semibold, on-fill,
  `horizon.avatar.<step>.text`) on a categorical colour hashed from the name, or the Bot glyph on the AI gradient; the
  presence dot on the corner, ringed with `surface`. Role image named with the name. The stack (no desktop
  counterpart) rings each avatar with `surface`, pulls each over the one before, and ends in a "+N" chip (role image
  "N more").
- Web: `Avatar`, `AvatarStack` (`components/data/Avatar.tsx`). Story `avatar` (520×80 on surface). GPUI:
  `Avatar/Sizes`.

### HzFileIcon — `file_icon.luau`

- Props: `kind = "file"` (structural kinds: folders, module, image, file; language kinds, e.g. `kotlin`, `ts`), `size`
  (the glyph's edge; a monogram badge is always 15 × 15). `HzFileIcon.kind_from_name(filename)` is the web's
  `fileKindFromName` (desktop `HzFileKind.from(name:)`); unknown names are `"file"`.
- Desktop (`Components/Data/HzFileIcon.swift:90`): structural kinds draw a Lucide glyph tinted in the kind's colour;
  languages a 15 × 15 two-letter monogram, 7-point bold (`horizon.file_icon.text`) on the kind's categorical colour,
  radius chip, with a lit top edge. Decorative: hidden from assistive technology.
- Web: `FileIcon` (`icons/fileTypes.tsx`). Story `file-icon` (400×56 on surface). GPUI: `FileIcon/Languages`.

### HzStatusPill — `status_pill.luau`

- Props: `status = "ok"` (`ok syncing warning error ai idle`), `label`, `detail` (shown as "LABEL · DETAIL").
- No desktop counterpart: a 34 tall keycap pill, a 16 status icon then mono caps text (`horizon.status_pill.text`)
  in the status's tone (ok success, warning, error danger, ai the AI hue, idle muted). `syncing` turns its icon once
  per 2.4 s, still under reduced motion. The ai label is `ai_text_2`, not the web's shimmer (docs/Gaps.md). Role
  status named with the text.
- Web: `StatusPill` (`components/data/StatusPill.tsx`). Story `status-pill` (600×136 on surface). GPUI:
  `StatusPill/Statuses`.

### HzResourceChip — `resource_chip.luau`

- Props: `name: string`, `monogram` (default the name's initials), `color = "cat-2"` (`cat-1` … `cat-8`), `action?`,
  `disabled`.
- No desktop counterpart: a 24 tall keycap pill holding a coloured monogram (radius chip,
  `horizon.resource_chip.mark_text`) and the name in `text.sm`. With `action` it is a button (role button, named
  with the name): the keycap's hover tint and press, the focus ring, `disabled`.
- Web: `ResourceChip` (`components/data/ResourceChip.tsx`). Story `resource-chip` (560×64 on surface). GPUI:
  `ResourceChip/Colors`.

### HzAttachmentChip — `attachment_chip.luau`

- Props: `attachment` (native `HzAttachment`: `id`, `name`, `kind?` (an HzFileIcon kind; from the name when nil),
  `size?` (a label), `tokens?` (a count, shown compact: 1.2k, 84.2k, 1.25M; wins over `size`)), `on_remove?`,
  `disabled`.
- Desktop (`Components/AI/HzAttachmentChip.swift:47`): a 24 tall keycap chip (radius key), at most 224 wide: the
  file icon, the name (`text.sm`, truncated), the token count or size (subtle, tabular), 6 apart. With `on_remove`
  it ends in a 16 round remove button (a 12 ×, subtle, ink on hover; role button "Remove <name>"). Role listitem
  named "<name>, <detail>". Appears at once (no pop-in).
- Web: `AttachmentChip` (`components/ai/AttachmentChip.tsx`). Story `attachment-chip` (600×104 on surface).

### HzProgressBar, HzProgressRing — `progress_bar.luau`

- Props: HzProgressBar `value?` (a number, state or function; nil: indeterminate), `total = 100`, `tone?` (a desktop
  tone; `neutral` ink by default, `accent` when indeterminate; `success warning danger ai`), `size = "sm"`
  (`xs sm md`), `label = "Progress"`. HzProgressRing `value?`, `total = 100`, `size = 32`, `stroke = 3`, `tone?` (as
  the bar's), `label = "Progress"`, `center?` (nil: the rounded percentage, none while indeterminate; `false`:
  nothing; a string or node replaces it).
- Desktop (`Components/Feedback/HzProgressBar.swift:78`): a pill track in `hover_2` as wide as its parent, height
  `horizon.progress.<size>`, the fill in the tone (ai the AI gradient); a determinate fill eases to a new value over
  `horizon.duration.3` (never on mount); the indeterminate fill is 2/5 of the track and sweeps across it every 1.3 s,
  resting at the start under reduced motion. The ring has no desktop counterpart (HorizonDesktop draws its ring
  inside HzContextMeter as HzContextRing, `Components/AI/HzContextMeter.swift`): a `hover_2` track circle and a
  round-capped arc from 12 o'clock clockwise, stroke `stroke`, radius (size − stroke)/2; ai the ai_1→ai_2→ai_3
  diagonal gradient (tinted SVG layers, as HzSparkline's AI line); the centre text medium, tabular, `fg`, at the
  web's computed max(9, min(13, size × 0.3)) points (a `ui.raw` size) on `text.base`'s line; the arc eases to a new
  value over `horizon.duration.3` (never on mount; no arc at 0); indeterminate: a quarter arc turning once per 0.8 s
  (hz-animate-spin) while shown, still under reduced motion or `horizon.static`. HzContextMeter's compact ring is an
  HzProgressRing. Both: role image named "Progress, 72 percent" / "Progress, in progress" (zgx has no progressbar
  role).
- Web: `ProgressBar` (without its label row), `ProgressRing` (`components/feedback/Progress.tsx`). Stories
  `progress-bar` (320×128 on surface), `progress-ring` (320×80 on surface). GPUI: `ProgressBar/Tones`,
  `ProgressRing/Tones`.

### HzStat — `stat.luau`

- Props: `label`, `value` (a string; default "—"), `unit?`, `delta?` (percent: 12.4 shows 12.4%; nil hides the pill),
  `spark?` (a list of numbers; fewer than two points shows no trend), `tone?` (a desktop tone), `icon?`.
  `HzStat.spark_tone(tone, delta)` is the trend's tone: `tone`, else the change's sign (up or flat success, down
  danger; web `sparkTone`).
- Desktop (`Components/Data/HzStat.swift:9`): a caps label (`text.xs`, subtle, the icon 6 before it), the value in
  `text.xxl` semibold tabular with the unit (`text.sm`, muted) and, at the trailing end, the change as an
  HzDeltaPill, all on the value's baseline; under it a full-width decorative HzSparkline. Parts 8 apart.
- Web: `Stat` (`components/data/Stat.tsx`). Story `stat` (680×128 on surface). GPUI: `Stat/WithSparkline`.

### HzDeltaPill — `delta_pill.luau`

- Props: `value?` (a string, mono `text.xs`), `delta = 0` (percent, not a fraction), `tone?` (a desktop tone; default
  by sign: up success, down danger, zero neutral).
- Desktop (`Components/Data/HzDeltaPill.swift:51`): a 20 tall pill on the hover tint: the value, then a 12 arrow (none
  at zero) and `abs(delta)` to one decimal with % in `text.xs` medium tabular, in the tone; ai puts its hue on the
  arrow and keeps the text ink. Role image named with the value and the change.
- Web: `DeltaPill` (`components/data/DeltaPill.tsx`). Story `delta-pill` (520×60 on surface). GPUI:
  `DeltaPill/BySign`.

### HzSparkline — `sparkline.luau`

- Props: `data` (a list, or a state or function of one), `width = 120` (points or `"fill"`), `height = 32`, `tone =
  "accent"` (a desktop tone), `area = true`, `animate = true`, `label = "Trend"` (`false`: decorative).
- Desktop (`Components/Data/HzSparkline.swift:61`): a 1.5 round-capped stroke in the tone's glyph colour (ai: ai_1,
  ai_2 at 55%, ai_3 left to right), an area fading from 28% to nothing, a 5 wide dot on the last point; points inset
  3, the minimum at the bottom, the maximum at the top, a flat series on the bottom line. `"fill"` lays out 160 wide
  and stretches to the parent, the stroke kept 1.5. Drawn as SVG layers, each tinted with its theme colour
  (docs/Gaps.md). `animate`: a fixed-width line draws in over 600 ms when its data changes (never on mount; not under
  reduced motion). Role image named with `label`.
- Web: `Sparkline` (`components/data/Sparkline.tsx`). Story `sparkline` (560×120 on surface). GPUI:
  `Sparkline/Tones`.

### HzCaret — `caret.luau`

- Props: `idle = false`, `text = "md"` (the type step of the text it follows: `xs sm base md lg xl xxl`).
- Desktop (`Components/AI/HzCaret.swift:8`): a 2-point AI-hue bar 16 tall, 2 after the text, its bottom 2 below the
  baseline, placed in a line box of the `text` step (`horizon.caret.top.*`) so it lines up beside the text in a row
  aligned at the start or the baseline. Solid while text arrives; `idle` blinks (on for the first half of every
  1.05 s), solid under reduced motion. Decorative.
- Web: `Caret` (`components/ai/Caret.tsx`). Story `caret` (320×60 on surface).


### Feedback and data (ZgxFeedbackData)

Callouts, a failure card, key/value and event lists, the status dot and the data grid. HzBanner and HzInlineAlert draw
their tone through the internal `callout.luau` (the desktop tone's tint and ink, a `ring_*` hairline, the default
glyph; `ok risk warn` alias `success danger warning`; danger is role alert, the rest role status); HzErrorCard and
HzPropertyGrid draw their disclosures through the internal `disclosure.luau` (`link` and `caps` headers; the chevron
turns over `horizon.duration.1`, at once under reduced motion; the content shows at once). Tests:
`tests/feedback_data.test.luau` on `tests/fixtures/feedback_data.luau` (HzDataGridLogic's rules, sorting, selection,
keyboard, resizing, virtualised rows; the banner's dismissal; the error card's trace and Copy; the property grid's
groups and editing; the timeline's live list).

### HzBanner — `banner.luau`

- Props: `tone = "info"` (`neutral accent success warning danger info ai`, aliases `ok risk warn`), `title?`, `text?`,
  `action` (a node or a list, before the dismiss button), `open` (state or value, default true; the banner keeps its
  own), `on_dismiss`.
- Desktop: no desktop counterpart. A full-width strip on the tone's `tint` in its `fg`, 16 × 8 padding, gap 12: the
  tone's glyph, the title (semibold) and text run together in one `text.base` paragraph, the action slot (gap 8), and
  a ghost `control_sm` dismiss button ("Dismiss", a 14 close glyph) in the banner's own colour. Dismissing calls
  `on_dismiss`, then closes: the strip collapses to nothing over `horizon.duration.2` (at once under reduced motion);
  nothing animates on mount, open or closed. Role alert for danger, status otherwise.
- Web: `Banner` (`components/feedback/Banner.tsx`). Story `banner` (640×224 on canvas). GPUI: `Banner/Default`.

### HzInlineAlert — `inline_alert.luau`

- Props: `tone = "warning"` (as HzBanner's), `title?`, `text?`, `icon?` (replaces the tone's glyph), children (under
  the text).
- Desktop: no desktop counterpart. The tone's `tint` and `fg` with a 1-point ring in its hue (`depth.ring_*`, neutral
  `line`), radius card, padding 12; the glyph 2 down, 10 before a column of the title (semibold) over the text (2
  below), both `text.base`, wrapping. Role alert for danger, status otherwise. Static.
- Web: `InlineAlert` (`components/feedback/InlineAlert.tsx`). Story `inline-alert` (480×222 on surface). GPUI:
  `InlineAlert/Default`.

### HzErrorCard — `error_card.luau`

- Props: `title?`, `message?`, `stack?`, `on_retry`, `on_report` (adds Report), `open` (state or value, default closed:
  whether the trace shows).
- Desktop: no desktop counterpart. An `HzCard`: the `error` glyph and title in `danger_fg` (`text.md` semibold, one
  line, role heading); the message (`text.md` `fg_muted`, wrapping); with a stack, a "Stack trace" `link` disclosure
  over the trace (mono `text.xs` `fg_muted` on `inset`, radius field, padding 12, scrolling sideways). Footer, gap 8:
  Retry (secondary sm, `refresh`), Copy (ghost sm; copies the stack, else the message; reads "Copied" with a check for
  `horizon.code.copied` ms, label still "Copy"), Report (ghost sm). The trace shows at once (docs/Gaps.md).
- Web: `ErrorCard` (`components/feedback/ErrorCard.tsx`). Story `error-card` (560×314 on canvas). GPUI:
  `ErrorCard/Default`.

### HzPropertyGrid — `property_grid.luau`

- Props: `rows` (`{ key, value, mono?, editable?, group? }`, a list or a list state, keyed by `key`),
  `collapsible_groups = false`, `open_groups` (state of a list of group names, or a value; nil is every group) or
  `default_open_groups`, `on_value_change(key, value)`.
- Desktop: no desktop counterpart. Role grid; rows `size.row` tall, 8 in, gap 12, `text.base`, a `line` hairline
  below: the key 40% wide in `fg_muted`, the value in `fg` (mono, tabular for `mono`), one line ending in "…".
  Ungrouped rows first, then groups in first-seen order (role group, labelled): a caps header (mono `text.xs`
  `fg_subtle`) or, collapsible, a `caps` disclosure. An editable value is a chip button (`control_sm`, 6 in, `hover`
  fill) that turns into a well field on click or Enter, text selected: Enter or blur commits (calling
  `on_value_change` when changed, focus back on the button), Escape cancels. Groups open at once (docs/Gaps.md).
- Web: `PropertyGrid` (`components/data/PropertyGrid.tsx`). Story `property-grid` (400×240 on surface).

### HzTimeline — `timeline.luau`

- Props: `items` (`{ id, title, time?, description?, status = "pending" (done active pending error), icon? }`, a list or
  a list state, keyed by `id`; a changed item is rebuilt in place).
- Desktop: no desktop counterpart. Role list; each event a listitem labelled "Completed/In progress/Pending/Failed:
  title". A `timeline.node` node 2 down (done `success` + check, error `danger` + cross, both `on_fill`
  `timeline.glyph` at stroke 2.4; active `accent`; pending `surface` with a `line_strong` ring; `icon` replaces the
  glyph), 12 before the title (`text.md` medium, `fg_muted` while pending) with its time at the far end (mono
  `text.xs`, tabular, `fg_subtle`) and the description (`text.sm` `fg_muted`); 20 between events; a 1-point `line`
  rail from under each node to the next. The active node's pulse and the slide-up on mount are not drawn
  (docs/Gaps.md).
- Web: `Timeline` (`components/data/Timeline.tsx`). Story `timeline` (400×292 on surface: a five-step deploy).

### HzStatusDot — `status_dot.luau`

- Props: `status = "running"` (`idle running success warning error ai syncing`), `label?`, `pulse` (accepted, not
  drawn).
- Desktop (`Components/Feedback/HzProgressBar.swift:151`): a `horizon.status_dot` circle in the status's tone fill
  (idle `fg_subtle`, running accent, syncing warning, error danger, ai the ai gradient); a label 6 after in `text.sm`
  `fg_muted`; without one the dot is role image labelled with the status. The live ring pulse is not drawn
  (docs/Gaps.md).
- Web: `StatusDot` (`components/data/StatusDot.tsx`). Story `status-dot` (560×48 on surface: every status).

### HzDataGrid — `data_grid.luau`

- Props: `columns` (`{ key, header, width?, min_width?, align = "left" (left right center), sortable?, mono?,
  value(row)?, text(row)?, cell(row)? }`), `rows` (a list or a list state, each with an `id`), `sort` (state of
  `{ key, direction = "asc" | "desc" }` or nil) or `default_sort`, `selectable = false`, `selection` (state of a list
  of ids) or `default_selection`, `resizable_columns = false`, `sticky_header = true`, `density = "comfortable"`
  (`comfortable compact`), `max_height?`, `loading` (value or state), `empty_state` (string or node; default a small
  "No results" HzEmptyState), `label?`, `on_row_activate(row)`, `fill = false`. `HzDataGrid.logic` is
  HzDataGridLayout/HzDataGridLogic: `min_column`, `select_column`, `key_step`, `flex_min`, `minimum`,
  `minimum_width`, `column_widths`, `resized`, `visible_rows`, `page_size`, `next_sort`, `compare`, `value`, `text`,
  `sorted`, `select_all_state`, `toggled_all`, `toggled`.
- Desktop (`Components/Data/HzDataGrid.swift:80`, `HzDataGridLogic.swift`): role grid; a card-radius box, hairline
  border, on `surface`. Header `grid.header` tall on `depth.grid_header` with a hairline: caps labels (mono `text.xs`
  `fg_subtle`); a sortable header is a button cycling asc → desc → unsorted, label `fg` and a 12 arrow while sorted.
  Rows `size.list_row` (comfortable) or `size.row` (compact), hairline below, `hover` tint, `selected` fill; cells 12
  in, one line, `text.base`, mono cells mono `text.sm`, right-aligned tabular. Sorting: numbers numerically, text
  numeric-aware. Widths: fixed `width`, else `minmax(max(min_width, grid.min), 1fr)`; narrower grids scroll sideways.
  Resize handles (`grid.handle`, "Resize Header") drag or step Left/Right by `grid.step`. `selectable` adds a
  `grid.select` checkbox column ("Select all rows", mixed over a partial selection; "Select <name>"). Rows are a
  virtualised `ui.list` keyed by `id` (only rows in view are built under `max_height`), role option (docs/Gaps.md);
  one Tab stop: Up/Down, Home/End, Page Up/Down move, Space toggles selection, Return or click calls
  `on_row_activate`. `loading` shows six flat `hover_2` skeleton rows. No fade-in on mount, no header blur.
- Web: `DataGrid` (`components/data/DataGrid.tsx`). Story `data-grid` (720×282 on canvas: six test runs, sorted, with
  selection). GPUI: `DataGrid/SortedWithSelection`.

### HzResourceTable — `resource_table.luau`

- Props: `rows` (`{ id, name, type, status (ok warning error syncing), updated, size? }`, a list or a list state),
  `fill = false`.
- Desktop: no desktop counterpart; an `HzDataGrid` (compact, "Resources") with the web's columns: Name (mono,
  sortable, min 160), Type (110), Status (120: an `HzStatusDot` and label, ok Healthy, warning Degraded, error
  Failing, syncing Syncing; sorts by the label), Updated (110), Size (90, mono, right, "-" when none). The syncing
  row's shimmer is not drawn (docs/Gaps.md).
- Web: `ResourceTable` (`components/data/ResourceTable.tsx`). Story `resource-table` (640×248 on canvas: seven
  resources). GPUI: `ResourceTable/Resources`.


### Agent: chat and agent state (ZgxAgent)

The chat thread and its turns, the Markdown answer as it streams, the agent's working (thought trace, tool runs), the
permission prompt, and the agent's state and spend. Tests: `tests/agent.test.luau` on `tests/fixtures/agent.luau` (the
Markdown parser's rules, the streaming answer, the trace's and tool runs' disclosure, the prompt's keys and decisions,
the thread's turns, the number formats). Known differences: docs/Gaps.md, "Agent: chat and agent state".

### HzChatThread — `chat_thread.luau`

- Props: `messages` (HzChatMessage's messages, a list or a state of one written in place: `push`, `remove`,
  `set_key`), `typing` (value or state: an assistant placeholder after the last message), `auto_scroll`,
  `assistant_name`, `suggestions: { string }`, `on_suggestion(prompt)`, `on_copy(text)`, `on_retry(id)`,
  `on_feedback(id, "up" | "down")`, `empty_state` (node; default a sparkles tile, "Ask Apollo", a line of help and the
  suggestions as small buttons), `footer` (node inside the scroll view after the log: a pending permission prompt, a
  review button). Helpers `HzChatThread.is_near_bottom(content, offset, viewport)`, `HzChatThread.empty(name,
  suggestions, on_suggestion)`.
- Desktop (`Components/AI/HzChatThread.swift:77`): the turns in a centred column at most `horizon.chat.column` wide, 16
  sideways, 24 above and below, 24 apart, on `surface`; turns are a keyed `ui.each` (`key = id`), each following its
  message as a state, so a streaming answer rebuilds only its last Markdown block. With `auto_scroll` it follows new
  content (the scroll view's `follow`) while at the bottom; scrolled up, "Jump to latest" sets the offset at once (the
  web scrolls smoothly). The log is a group "Conversation" of "Messages".
- Web: `ChatThread` (`components/ai/ChatThread.tsx`). Stories `chat-thread` (640×560 on surface: the demo messages),
  `chat-thread-empty` (640×360 on surface). GPUI: `ChatThread/Conversation`, `ChatThread/EmptyState`.

### HzChatMessage — `chat_message.luau`

- Props: `message` (a table or a state of one: `{ id, role = "user" | "assistant" | "system" | "tool", content?,
  streaming?, thinking?, tool_calls?, attachments?, created_at?, model?, error? }`, native `HzChatMessageData`;
  `thinking` is HzThoughtTrace's props, `tool_calls` HzToolRun's calls, `attachments` HzAttachmentChip's),
  `assistant_name`, `on_copy(text)`, `on_retry()`, `on_feedback("up" | "down")`. Helpers
  `HzChatMessage.shows_answer(m)`, `HzChatMessage.shows_actions(m)`.
- Desktop (`Components/AI/HzChatMessage.swift:60`): user: a right-aligned bubble at most 85% wide, attachments above
  ("Attachments"), the time below, labelled "You: …". Assistant: a 24 bot avatar 12 before a column 8 apart: name /
  model / time, the thought trace, the tool runs, the streamed Markdown answer, the error (HzInlineAlert), then Copy /
  Retry / "Good response" / "Bad response" (sm icon buttons, group "Message actions") shown while the pointer is over
  the turn (no focus-within: they stay focusable but don't appear for keyboard focus alone). System: a centred pill.
  Tool: a turn indented under the avatar. Given as a state, each part follows it in place. Nothing animates on mount.
- Web: `ChatMessage` (`components/ai/ChatMessage.tsx`). Story `chat-message` (560×470 on surface: a user turn with an
  attachment, a system pill, an assistant turn with tool runs, an error turn). GPUI: `ChatMessage/ErrorWithRetry`.

### HzMarkdown — `markdown.luau`

- Props: `source` (string, state or function), `streaming` (value, state or function), `caret` (`true` blinking while
  waiting, `false` solid, nil none; value, state or function), `on_copy_code(code)`. Helpers: `HzMarkdown.blocks(source)`
  (`{ kind = "p" | "h" | "ul" | "ol" | "quote" | "code" | "table", … }`), `.spans(text)`, `.is_safe_url(url)`,
  `.is_external_url(url)`, `.language(info)`, `.hide_dangling(source)`, `.prose(…)`.
- Desktop (`Components/AI/HzMarkdown.swift:579`): paragraphs, bold, italic, inline code, safe links, bullet and numbered
  lists, quotes, headings, fenced code (an HzCodeBlock with Copy) and tables, 12 apart in `text.md`; source text is
  never interpreted as anything else. The parser is the web's, ported rule for rule (not `ui.markdown`). `streaming`
  hides an unclosed opener on the last line (`**`, `*`, a backtick) and fades the last seven characters
  (`horizon.depth.tail.*`) before the caret. Blocks are a keyed `ui.each` by place: a chunk rebuilds only the block it
  lands in. Inline code and bold resolve their font, size and weight with `ui.theme.get` (spans take no tokens).
- Web: `Markdown` (`components/ai/Markdown.tsx`). Story `markdown` (560×600 on surface). GPUI: `Markdown/Answer`.

### HzStreamedAnswer — `streamed_answer.luau`

- Props: `content` and `streaming` (value, state or function), `markdown = true` (false: plain text), `sources` (`{
  id, title, url? }`), `follow_ups: { string }`, `on_follow_up(question)`, `on_copy_code(code)`. Helper
  `HzStreamedAnswer.caret(content, streaming)` (nil done, true waiting, false arriving). The web's `simulate` is not
  offered: the host drives the stream.
- Desktop (`Components/AI/HzStreamedAnswer.swift:21`): the content as HzMarkdown with the AI caret after it while
  streaming (HzCaret, blinking, until the first token; then a solid 2 × 16 bar), the tail fading; once done, numbered
  source chips ("Sources") and follow-up buttons, 12 apart. Each chunk costs what it adds.
- Web: `StreamedAnswer` (`components/ai/StreamedAnswer.tsx`). Story `streamed-answer` (560×248 on surface). GPUI:
  `StreamedAnswer/ShortWithCitations`.

### HzThoughtTrace — `thought_trace.luau`

- Props: `variant = "steps"` (`steps reasoning search coding`), `steps` (`{ id, label, detail?, status = "pending" |
  "active" | "done" }`), `reasoning`, `sources` (`{ title, url?, icon? }`), `code`, `elapsed_ms`, `collapsed` (boolean
  state) or `default_collapsed`, `on_collapsed_change(collapsed)`. Helpers `HzThoughtTrace.is_settled(props)`,
  `.format_elapsed(ms)`, `.label(props)`, `.shows_body(variant, collapsed)`, `.source_chip(title, url, lead, px)`.
- Desktop (`Components/AI/HzThoughtTrace.swift:102`): a header button (the AI sparkle, "Thinking…" or "Thought for 8s",
  a chevron turning over `horizon.duration.1` when open) over a status list on a hairline rail (steps labelled
  "Completed: …", "In progress: …"), italic reasoning (in view collapsed, clamped to four lines), source chips or a code
  box. Settled when every step is done or, for the other bodies, `elapsed_ms` is given; until then the sparkle turns
  once each 3 s, the label and active step take the shimmer colour (`horizon.depth.shimmer`), and reasoning and code end
  in the caret — all at rest under reduced motion or `horizon.static`. The body shows and hides at once.
- Web: `ThoughtTrace` (`components/ai/ThoughtTrace.tsx`). Story `thought-trace` (560×460 on surface). GPUI:
  `ThoughtTrace/StepsInProgress`.

### HzToolRun, HzToolRunGroup — `tool_run.luau`

- Props: HzToolRun `call`; HzToolRunGroup `calls`; both `open` (boolean state) or `default_open`,
  `on_open_change(open)`. A call is `{ id, tool, title?, args?, result?, result_kind = "text" | "code" | "diff" |
  "json", status = "pending" | "running" | "success" | "error" | "denied", duration_ms?, error? }` (native
  `HzToolRunData`); `args` a list of `{ key, value }` (in order) or a table (sorted by key), a non-string value shown as
  JSON. Helpers on the module: `icon(tool)`, `format_duration(ms)`, `active_count(calls)`, `failed_count(calls)`,
  `group_label(calls)`, `arguments(args)`, `SPOKEN`.
- Desktop (`Components/AI/HzToolRun.swift:123`, `HzToolRunGroup` `:285`): HzToolRun is a keycap row a large control
  tall (the tool's glyph, the title, the status mark — spinner while running —, the duration, a chevron) that opens to
  the arguments (a mono key / value grid, caps heading), the error and the result in an HzCodeBlock ("Output"); a
  button labelled "title, Running". HzToolRunGroup: "Used N tools", a keycap pill with "N in progress" and "N failed"
  badges beside it, opening to the rows ("Tool calls"); open by default while a call is in flight. Chevrons turn over
  `horizon.duration.1`; the bodies show and hide at once.
- Web: `ToolRun`, `ToolRunGroup` (`components/ai/ToolRun.tsx`). Story `tool-run` (560×520 on surface).

### HzPermissionPrompt — `permission_prompt.luau`

- Props: `action` (`{ tool, summary, command?, files?, risk = "low" | "medium" | "high" }`), `title`, `description`,
  `assistant_name`, `on_decision(decision, note?)` (`"allow-once" | "allow-always" | "deny"`, heard once each),
  `decided` (nil pending and deciding for itself; a value or a state), `decided_note`, `default_note_open`. Helper
  `HzPermissionPrompt.key_action(key, mods, target, note_open)`.
- Desktop (`Components/AI/HzPermissionPrompt.swift:107`): a tray (card radius, 18 in, 12 between parts) with the AI ring
  while pending: an AI shield, the title (`text.md` medium, role heading) and the risk badge (success / warning /
  danger); the description (`text.base`, `fg_muted`); the tool in caps before the summary; the command in a well (`$`
  `fg_subtle`, mono `text.sm`, scrolling sideways); the files as mono chips ("Files"); Deny (Esc), Allow once (⏎) and
  Always allow (⌘⏎, accent unless the risk is high) with HzKbd keys. With focus inside: Escape opens the note field
  ("Tell Apollo what to do instead"), a second Escape (or Return or Send in the note) denies with the note; Return
  allows once (a focused button takes Return itself); Cmd-Return (Ctrl elsewhere) always allows, and in the note sends
  the denial. A decision collapses it to a one-line receipt (icon, outcome, command, note). A group labelled with the
  title.
- Web: `PermissionPrompt` (`components/ai/PermissionPrompt.tsx`). Story `permission-prompt` (560×336 on surface).

### HzAgentStatus — `agent_status.luau`

- Props: `name: string`, `state = "idle"` (`idle thinking acting waiting error done`), `detail`,
  `elapsed_milliseconds`, `model`, `compact = false`. Helpers `HzAgentStatus.LABEL` ("Idle", "Thinking", "Working",
  "Waiting for you", "Error", "Done"), `.is_live(state)`, `.elapsed(ms)`.
- Desktop (`Components/AI/HzAgentStatus.swift:42`): full, a 32 bot avatar 12 before a column: name (medium), label
  (shimmer colour while live, `fg_muted` otherwise), model (mono `text.xs` `fg_muted`), time (`text.sm` `fg_muted`,
  tabular, "Elapsed …") pushed to the end, 8 apart in `text.base`; the detail (`text.sm` `fg_muted`, one line) under
  it. `compact`: one 24-tall row, a 20 avatar, the detail filling the room. Thinking and acting glow (`ai_glow`) and
  pulse an ai_2 ring (at rest under reduced motion or `horizon.static`); waiting, error and done put a 10 dot (done: 14
  with a check) on the avatar's corner, ringed 2 with the surface. Role status.
- Web: `AgentStatus` (`components/ai/AgentStatus.tsx`). Story `agent-status` (480×312 on surface).

### HzContextMeter — `context_meter.luau`

- Props: `used`, `limit` (0: the count alone), `breakdown` (`{ label, tokens, category = 1…6 }`; without it one "Used"
  segment), `compact = false`. Helpers `HzContextMeter.format_tokens(n)` (840, 1.2k, 84.2k, 1.24M), `.level(percent)`
  (`ok warn full`), `.percent(used, limit)`, `.label(used, limit)`, `.full(props)`, `.ring(percent, level)`.
- Desktop (`Components/AI/HzContextMeter.swift:79`): "Context" and "used / limit tokens" (`text.sm`; the figure
  `fg_muted`, warning from 80%, danger from 95%) over an 8-tall segmented bar by category (`cat_*`, 1 apart, on the
  `hover_2` track, role img "Context window") and a legend ("Breakdown", `text.xs`: dot, label, `fg_subtle` count), 8
  between rows. `compact`: a 24-tall pill (`horizon.chat.header`) with a 16 HzProgressRing (stroke 2, no centre: ink,
  warning or danger) and the rounded percentage; a focusable button ("Context 42% used, 84.2k of 200k tokens") whose
  hover (after `horizon.tooltip.delay`) or focus opens the full meter in a popover card above it (an interactive
  tooltip; the native's `is_presented` isn't offered).
- Web: `ContextMeter` (`components/ai/ContextMeter.tsx`). Story `context-meter` (360×216 on surface). GPUI:
  `ContextMeter/Levels`.

### HzTokenUsage — `token_usage.luau`

- Props: `input`, `output`, `cached`, `cost`, `currency = "USD"`, `period`, `budget`, `history: { number }`. Helpers
  `HzTokenUsage.format_tokens`, `.money(value, currency)`, `.budget_ratio(cost, budget)`, `.budget_caption(cost, budget,
  currency)`.
- Desktop (`Components/AI/HzTokenUsage.swift:38`): an HzCard at most `horizon.usage.width` wide titled "Token usage",
  the period as its description: the cost (caps label over `text.xxl` semibold tabular, 4 apart); with a `budget` above
  0, "Budget $50.00" (`text.sm` `fg_muted`) and the spent percent (`text.sm` `fg_subtle` tabular) over an HzProgressBar
  (ink, warning from 80%), 6 apart; input / output / cached in three columns 8 apart (caps over `text.md` medium
  tabular, 2 apart); a fluid 36-tall neutral HzSparkline of `history` with two or more days ("Token usage over the
  last N days"). A missing value shows "—".
- Web: `TokenUsage` (`components/ai/TokenUsage.tsx`). Story `token-usage` (416×340 on canvas). GPUI:
  `TokenUsage/Today`.

### HzPlanChecklist — `plan_checklist.luau`

- Props: `items` (`{ id, label, status = "pending" | "active" | "done" | "skipped" | "failed", detail?, children? }`,
  children one level deep), `title`, `variant = "list"` (`list capsules`), `on_toggle(id)` (makes each row a button;
  the host decides what a toggle means). Helpers `HzPlanChecklist.SPOKEN`, `.resolved(items)`, `.is_live(items)`,
  `.mark(status, size)`.
- Desktop: no desktop counterpart (the web's names, Hz prefixed; A2UI `PlanChecklist`). A progress header (the list
  glyph, the title as heading, "N of M" with done and skipped counting as resolved, an xs HzProgressBar in the AI hue
  while a step is active, "Plan progress"), then rows (or tinted capsules) each with its status mark (spinner while
  active), labelled "In progress: …".
- Web: `PlanChecklist` (`components/ai/PlanChecklist.tsx`). Story `plan-checklist` (560×400 on surface).


### Inputs (ZgxInputs)

Choices, ranges and text inputs beyond `HzField`. The text inputs (HzField, HzSearchField, HzTextArea, HzNumberField,
HzTagInput) draw in one sunken well, `well.luau` (internal; web `hz-field`/`WELL_BASE`, desktop `HzFieldWell`): the
well fill and inner shadow, radius field, 12 at the sides, heights `control_sm`/`field`/`field_lg`, text `text.md`;
darker under the pointer, lifted to `surface` with the focus glow when focused, a 2-point `danger`/`warning`/`success`
ring for a validation. It also carries HzFormField's context (`horizon.form_field`): a field without its own
`validation` takes its form field's, and the form field's label as its accessible name. Tests:
`tests/inputs.test.luau` (fixture `tests/fixtures/inputs.luau`).

### HzCheckbox — `checkbox.luau`

- Props: `title?`, `checked` (`unchecked checked indeterminate`, native `HzCheckedState`; a state it writes or a value
  it keeps) or `is_on` (a boolean state), `description?`, `disabled`, `label?` (accessible name without a title),
  `focusable = true` (false: a parent manages focus). `HzCheckbox.Box { checked, hovered? }` is the bare box (native
  `HzCheckboxBox`): not focusable, no label or handlers.
- Desktop (`Components/Inputs/HzCheckbox.swift:21`): a 16 box, radius chip, 1 below the label's top, 8 from it; the
  description 2 below, `text.sm` `fg_subtle`. Off: the well with a `line_strong` hairline, darker under the pointer;
  on: the ink fill (110% bright under the pointer) with a 12 tick or dash; pressed 90%; keyboard focus draws the ring.
  A click on the box or row, Space or Return toggles (indeterminate turns checked). Role checkbox. The mark fades in
  over `horizon.duration.2` (no stroke animation); indeterminate reads as checked.
- Web: `Checkbox` (`components/inputs/Checkbox.tsx`). Story `checkbox` (360×206 on surface). GPUI: `Checkbox/States`.

### HzRadioGroup — `radio_group.luau`

- Props: `options` (strings or `{ value?, label, description?, disabled? }`), `selection` (1-based index, a state it
  writes or a value it keeps; 0 or nil for none), `orientation = "vertical"` (`vertical horizontal`: a wrapping
  row), `disabled`, `label?`.
- No desktop counterpart: 16 well circles beside the label (and description), turning to ink with a 6 dot when
  chosen (the dot scales in with `horizon.ease.spring`; at once under reduced motion); pressed 90%, ink 110% under the
  pointer. Role radiogroup of radios; one Tab stop (the chosen radio); arrows move and choose (as Radix); a click on
  a radio or its label, or Space, chooses.
- Web: `RadioGroup`, `Radio` (`components/inputs/Radio.tsx`). Story `radio-group` (400×220 on surface). GPUI:
  `RadioGroup/Vertical`.

### HzSlider — `slider.luau`

- Props: `value` (number) or `values` (a list of one or two: a range), each a state it writes or a value it keeps;
  `min = 0`, `max = 2`, `step = 0.1` (the desktop's defaults), `show_value`, `value_min_width = 32`, `format(v) ->
  string` (default one decimal, or the step's decimals), `marks: { number }?`, `tone = "accent"` (`accent ai`: the AI
  gradient), `label?`, `disabled`. `HzSlider.snap` is the value snapping helper.
- Desktop (`Components/Inputs/HzSlider.swift:19`): at least 160 wide; a 4-point well track in a 16 hit row, filled
  from the start (or between thumbs) in the tone; 4-point `line_strong` marks; 14 keycap thumbs kept inside the ends,
  110% under the pointer and pressed (at once); the readout mono `text.sm` `fg_muted`, right-aligned, 12 after; a
  value bubble while dragging or keyboard-focused. A press on the track moves the nearest thumb and drags it. Thumbs
  role slider: arrows step (Shift 10), Page Up/Down 10, Home/End the ends; range thumbs never cross. Custom thumbs,
  not `ui.slider`.
- Web: `Slider` (`components/inputs/Slider.tsx`). Story `slider` (360×160 on surface). GPUI: `Slider/RangeAndMarks`.

### HzSearchField — `search_field.luau`

- Props: `placeholder?`, `text` (state), `shortcut: { string }?` (keycaps while empty), `loading`, `size = "md"`,
  `on_submit(text)`, `on_clear()`, `on_open(query)`, `validation`, `disabled`.
- Desktop (`Components/Inputs/HzSearchField.swift:36`): an `HzField` in the well with a 16 magnifier, a clear button
  while filled, `HzKbd` keycaps while empty, a 14 `HzSpinner` (`fg_subtle`) while loading. With `on_open` and no
  `text` it is read-only (desktop `readOnly`): a focusable role button labelled by the placeholder ("Search"); a click
  or Return calls `on_open("")`, a printable key `on_open(key)` (not with ⌘/Ctrl/Alt); focus alone does nothing.
- Web: `SearchField` (`components/inputs/SearchField.tsx`). Story `search-field` (360×206 on surface). GPUI:
  `SearchField/Sizes`.

### HzTextArea — `text_area.luau`

- Props: `placeholder?`, `text` (state, or a value it keeps), `min_rows = 3`, `max_rows = 12`, `bare = false` (no
  well, for hosts with their own surface: a prompt composer), `mono`, `validation`, `disabled`, `label?`,
  `on_key(e) -> boolean?` (sees keys first; true keeps the text from taking them).
- Desktop (`Components/Inputs/HzTextArea.swift:36`): text `text.md` (14/20), placeholder `fg_subtle`, 8 above and
  below, 12 at the sides; grows with its wrapped lines from `min_rows` to `max_rows` lines, scrolling beyond; the
  well's hover, focus and validation looks. Label: its own, the form field's, else the placeholder. A press on the
  well's padding doesn't focus the text.
- Web: `TextArea` (`components/inputs/TextArea.tsx`). Story `text-area` (360×300 on surface). GPUI: `TextArea/Default`.

### HzNumberField — `number_field.luau`

- Props: `value` (number state, or a value it keeps), `min = 0`, `max = 100`, `step = 1`, `unit?`, `size = "md"`,
  `placeholder?`, `label?`, `validation`, `disabled`, `mono = false` (the number in `horizon.font.mono`, as HzField's
  `mono`; the web's NumberField takes the prop and draws its sans, Gaps).
- No desktop counterpart: the well (role spinbutton with value, min, max, step) holding a textbox and stacked 20×14
  chevron keys (12 glyph, `fg_subtle`, the `hover` fill and `fg` under the pointer, radius chip, dimmed at their end,
  not focusable). ArrowUp/ArrowDown and the chevrons step; typed text applies on Return or blur, clamped and rounded
  to the step's decimals; non-numbers revert.
- Web: `NumberField` (`components/inputs/NumberField.tsx`). Story `number-field` (240×214 on surface). GPUI:
  `NumberField/States`.

### HzTagInput — `tag_input.luau`

- Props: `value` (list state of strings, or a list it keeps), `suggestions: { string }?`, `placeholder?`, `max?`,
  `disabled`, `validation`, `required?` (default the enclosing HzFormField's), `label?`.
- `required` draws nothing, as the web's (`aria-required`): the input's accessible description says "Required"
  (`well.required`; zgx has no required state).
- No desktop counterpart: 22 chips with a 14 × remove button (role button) and an inline input (at least 64) in the
  well; chips are a keyed `ui.each`. Return or a comma adds the trimmed text (not a duplicate in any case, not past
  `max`); Backspace in an empty input removes the last tag. While focused, matching untaken suggestions open in a
  tray at the caret (role listbox of options): ArrowUp/Down move, Return adds the highlighted, Escape closes. New
  chips don't pop in.
- Web: `TagInput` (`components/inputs/TagInput.tsx`). Story `tag-input` (360×186 on surface). GPUI: `TagInput/Default`.

### HzFormField — `form_field.luau`

- Props: `label?`, `hint?`, `message?`, `validation = "none"` (`none error warning success`), `is_required = false`,
  `orientation = "vertical"` (`vertical horizontal`), the input as content.
- Desktop (`Components/Inputs/HzTextField.swift:194`): the label `text.sm` medium `fg` with a `danger` `*` when
  required; the hint `text.xs` `fg_subtle`; the message `text.xs` in `danger_fg`/`warning_fg`/`success_fg` (`fg_muted`
  for none) with its 12 icon; 6 between parts. Horizontal: the label (and hint) in a 144 column, 8 down, 12 from the
  field. Provides the well context (validation, required, label) to the fields inside.
- Web: `FormField` (`components/inputs/FormField.tsx`). Story `form-field` (420×284 on surface). GPUI:
  `FormField/Validation`.

### HzFileDrop — `file_drop.luau`

- Props: `title?`, `hint?`, `accept?` (extensions; media types dropped), `multiple`, `on_files(files)` (zgx `File {
  path, name, size, type }`), `status = "idle"` (`idle dragging uploading done error`; value, state or function, its
  owner drives it), `progress` (0–100), `disabled`.
- No desktop counterpart: a dashed (`border_dash = { 3, 3 }`) zone with a 20 glyph: idle `line_strong` and clear
  (`line` under the pointer); dragging over an idle zone `accent` on `accent_tint`; uploading `inset` with a 2-point
  progress bar (role status read as its percentage); done `success`/`success_tint`; error `danger`/`danger_tint`.
  Takes drops via `on_file_drop`/`on_file_hover`; a click, Return or Space opens `ui.open_files` (role button).
  Uploading or disabled, it takes no files. It uploads nothing itself.
- Web: `FileDrop` (`components/inputs/FileDrop.tsx`). Story `file-drop` (400×404 on surface). GPUI: `FileDrop/Progress`.

### HzParameterPanel — `parameter_panel.luau`

- Props: `title?`, `fields` (`{ id, label, min, max, step, value, format?, hint? }`), `options` (`{ id, label, is_on
  }`), `on_change(id, value)` (a number or boolean), `on_reset()`.
- Desktop (`Components/AI/HzParameterPanel.swift:87`): an `HzCard` (elevation 1, padding 16) titled with the 16
  sliders icon (`fg_muted`, 6 from the title) and a ghost sm Reset; an `HzSlider` per field, 16 apart, its label
  `text.base` medium with the hint `text.sm` `fg_muted` at the right, 6 above, readout 80 wide; then `HzSwitch` sm rows
  10 apart under a hairline, 14 below it. Edits show at once and report; Reset restores the given values.
- Web: `ParameterPanel` (`components/ai/ParameterPanel.tsx`). Story `parameter-panel` (400×344 on canvas). GPUI:
  `ParameterPanel/Generation`.

### HzLink — `link.luau`

- Props: `label: string`, `href?`, `action()`, `external = false` (adds the 14 external-link glyph), `muted = false`.
- No desktop counterpart: a `ui.rich` link span, `text.base`, `accent_fg` (muted: `fg_muted`, `fg` under the pointer),
  underlined 2 below the baseline under the pointer. A click or Return calls `action`, then opens a web or mail
  `href` with the system handler; its context menu opens or copies it. Focus look is zgx's link focus.
- Web: `Link` (`components/actions/Link.tsx`). Story `link` (520×60 on surface). GPUI: `Link/Variants`.

### Web inputs (ZgxWebInputs)

The web library's remaining inputs, pickers and small counts, none with a desktop or native counterpart: the web's
names, Hz prefixed, its props in snake_case. Sizes off the shared scales are `horizon.combobox.*`, `.suggestion.*`,
`.shortcut.*`, `.swatch.*`, `.pagination.*`, `.counter.*` (tools/generate.py, read from the web components). Tests:
`tests/web_inputs.test.luau` (fixture `tests/fixtures/web_inputs.luau`). Zgx differences in docs/Gaps.md, Web inputs.

### HzCombobox — `combobox.luau`

- Props: `options` (`{ value, label, icon?, description?, disabled? }` or plain strings), `selection` (state of a
  value), `is_presented` (state of the tray), `placeholder`, `empty_text = "No matches"`, `size = "md"`, `disabled`,
  `validation`, `label`, `id`. `HzCombobox.List { options, query?, selection, active, empty_text?, pick?, min_w? }` is
  the open tray alone; `.filter(options, query)`, `.normalise(options)`.
- HzField's well (heights `control_sm`/`field`/`field_lg`) holding the input (role combobox; the chosen label at rest)
  and a 20 round toggle (16 chevron, `fg_subtle`, `fg` under the pointer; not a Tab stop). Typing filters (a label
  holding the text, any case) and opens a tray (`hz-tray`, radius tray, 8 in, at most 256 tall, scrolling, at least
  the well's width): `size.list_row` rows (10 in, 16 icon `fg_subtle`, label with its first match semibold,
  description `text.sm` `fg_subtle`, a 14 check on the chosen one), the active row a raised keycap; "No matches"
  otherwise. Focus stays in the input: Down/Up open and move (wrapping, over enabled rows), Return chooses, Escape
  closes and restores the chosen label, as leaving does; a click chooses.
- Web: `Combobox` (`components/inputs/Combobox.tsx`). Stories `combobox` (520×74 on surface), `combobox-open`
  (300×276). GPUI: `Combobox/Default`, `Combobox/Open`.

### HzInlineEdit — `inline_edit.luau`

- Props: `text` (state, or a value it keeps), `placeholder = "Untitled"`, `disabled`, `validation`, `label`, `id`.
- At rest a `control_sm` button, radius chip, 6 in, `text.md` (`fg`; the placeholder `fg_subtle` while empty), one
  truncated line, the `hover` fill under the pointer, the focus ring. A click or Return opens an input in the field
  well (radius chip), `max(length, 6) + 2` `ch` wide; Return or blur commits, Escape cancels; Return and Escape put
  focus back on the text.
- Web: `InlineEdit` (`components/inputs/InlineEdit.tsx`). Story `inline-edit` (360×180 on surface). GPUI:
  `InlineEdit/Default`.

### HzInlineSuggestion — `inline_suggestion.luau`

- Props: `before`, `suggestion` (code strings: values, states or functions), `language = "plain"` (syntax.luau's),
  `on_accept`, `on_reject`, `on_next`, `index = 1`, `total = 1`, `id`.
- A surface card (radius card, elevation 1, 10 above and below) of mono `text.base` lines 21 tall, numbered in a 40
  gutter (`text.xs` `fg_subtle`, tabular); `before` coloured by `language`, the suggestion italic `fg_subtle` with a
  2-point AI bar, the card in the AI ring, and a tray of key hints (Tab accept, Esc dismiss, ⌥↓ next (i/n) with
  more than one) over its bottom edge, 12 from the end. Pending, the group (focusable, role group) owns Tab (accept),
  Escape (dismiss: the lines go) and Option+Down (`on_next`); then nothing. A new `suggestion` is pending again.
- Web: `InlineSuggestion` (`components/ai/InlineSuggestion.tsx`). Story `inline-suggestion` (560×212 on surface).
  GPUI: `InlineSuggestion/SecondOfThree`.

### HzShortcutInput — `shortcut_input.luau`

- Props: `keys` (list state of key labels, or a list it keeps), `placeholder = "Not set"`, `disabled`, `validation`,
  `label` (default the form field's, else "Keyboard shortcut"), `id`. `HzShortcutInput.key_label(key, code)`.
- The field well, `size.field` tall, at least 160 wide, the keys as md HzKbd keycaps or the placeholder
  (`fg_subtle`). Focused it records (`capture_keys`): "Press keys…" (`fg_muted`), the modifiers held as they go down
  (⌘ ⌥ ⌃ ⇧), and a key with them sets `keys` to the modifiers and the physical key (Option+P records P); an accent
  ring pulses out (at rest under reduced motion or `horizon.static`). Backspace alone clears, Escape alone ends
  recording, Tab moves on.
- Web: `ShortcutInput` (`components/inputs/ShortcutInput.tsx`). Story `shortcut-input` (360×166 on surface). GPUI:
  `ShortcutInput/Default`.

### HzColorSwatchPicker — `color_swatch_picker.luau`

- Props: `colors` (categorical names, default `cat_1` … `cat_8`), `labels` (names by colour; default Blue, Violet,
  Pink, Orange, Amber, Green, Teal, Slate), `selection` (state of a colour name, or a value it keeps), `disabled`,
  `label`.
- A wrapping radiogroup of 20 circles 8 apart in `horizon.color.cat_*`; the chosen one ringed 2 in `fg`, 2 off
  (`depth.swatch_ring`); 95% bright under the pointer, 90% pressed; focus ring 4 off. One Tab stop; arrows move and
  choose (Radix); click or Space chooses.
- Web: `ColorSwatchPicker` (`components/inputs/ColorSwatchPicker.tsx`). Story `color-swatch-picker` (300×96 on
  surface). GPUI: `ColorSwatchPicker/States`.

### HzPagination — `pagination.luau`

- Props: `page` (1-based state, or a value it keeps), `page_count = 1`, `siblings = 1`, `label = "Pagination"`.
  `HzPagination.entries(page, count, siblings)` gives the pages and gaps shown.
- Ghost HzIconButtons (Previous / Next page, off at the ends) around the pages: first and last always, `siblings`
  each side of the current, "…" (`fg_subtle`, 24 wide) for two or more skipped. Pages `control_md` squares at least, 8
  in, radius control, `text.base` tabular: the current a raised keycap (`selected`), the rest `fg_muted`, `hover_2`
  and `fg` under the pointer; 4 apart. A step that disables its own key moves focus to the current page.
- Web: `Pagination` (`components/overlays/Pagination.tsx`). Story `pagination` (420×154 on surface). GPUI:
  `Pagination/Positions`.

### HzCounter — `counter.luau`

- Props: `count = 0`, `max = 99` (above it reads `max+`), `tone = "neutral"` (`neutral accent danger`).
  `HzCounter.render(props, { small?, hidden? })` is the shell's bubble (the dock badge's size; kept from assistive
  technology), which HzTabs, HzDockBar and HzProblemsList show.
- A pill 16 tall and at least as wide, 4 in, 10-point semibold tabular: neutral `fg_muted` on `hover_2`, accent and
  danger `on_fill` on the solid fill. Not interactive.
- Web: `Counter` (`components/data/Counter.tsx`). Story `counter` (300×56 on surface). GPUI: `Counter/Tones`.


### Overlays (ZgxOverlays)

Small glyphs (keycaps, the toolbar key, the spinner, the live dot) and the overlays built on zgx's `tooltip`,
`ui.popover` and `ui.modal`. Tests: `tests/overlays.test.luau` (menu keys, typeahead, submenus, focus back on the
trigger, dialog dismissal, palette filtering and hotkey, select and model picker lists, fuzzy matching) on
`tests/fixtures/overlays.luau`. Zgx differences (opening motion, pinned tooltips, submenu offset, context menus,
⌘K, attached-group overlap, dialog initial focus, select height) are in docs/Gaps.md, Overlays.

### HzKbd — `kbd.luau`

- Props: `keys: { string }`, `size = "sm"` (`sm md`).
- Desktop (`Foundation/HzSurfaces.swift:196`): one keycap (`key` depth recipe, radius chip) per key, `horizon.kbd.sm`
  18 / `horizon.kbd.md` 26 tall, at least as wide, 4 / 6 in at the sides; mono `text.xs` `fg_muted`; keys 2 apart.
  Read as one label (the keys joined by spaces); not interactive.
- Web: `Kbd` (`components/foundations/Kbd.tsx`). Story `kbd` (300×66 on surface). GPUI: `Kbd/Sizes`.

### HzKey — `key.luau`

- Props: `icon`, `label: string` (accessible name and tooltip), `is_on` (state: a toggle), `live` (`live ai`: an
  HzLiveDot top right), `size` (`sm md`), `shape` (`square round`), `look` (`raised ghost`), `tone = "default"`
  (`default ai danger`: `fg`, `ai_2`, `danger`), `state` (`hover pressed focused`, a static look for mocks),
  `disabled`, `action`, `id`.
- Desktop (`Components/Actions/HzToolbar.swift:40`): `size.key_sm` (15 icon) or `size.key` (18 icon); square takes
  `radius.key`, round a full radius; raised is a keycap that sinks while held or on, ghost has no surface at rest
  (hover and press tint in place; on is raised). Inside a toolbar (`horizon.toolbar` context, as HzToolbar provides)
  it defaults to round, ghost and the toolbar's size; outside to square, raised, md. Role button, class `hz-key`
  (the toolbar moves focus between keys); `selected` while on; its HzTooltip shows below it.
- Web: `Key` (`components/actions/Key.tsx`). Story `key` (380×80 on surface). GPUI: `Key/SizesAndShapes`.

### HzSpinner — `spinner.luau`

- Props: `size` (points; default `horizon.spinner`, 14), `tone = "current"` (`current accent ai`: the text colour,
  `accent`, `ai_2`).
- Desktop (`Components/Actions/HzButton.swift:277`): a 20% ring and a quarter arc, stroke 2 in a 16 box scaled to
  `size`; one turn each 0.8 s while shown; at rest (the arc 12 to 3 o'clock) under reduced motion or static rendering
  (`horizon.static`). Decorative (`aria_hidden`): the busy control names itself.
- Web: `Spinner` (`components/actions/Spinner.tsx`). Story `spinner` (260×60 on surface). GPUI: `Spinner/Tones`.

### HzLiveDot — `live_dot.luau`

- Props: `kind = "live"` (`live ai`: `live`, `ai_2`).
- Desktop (`Components/Actions/HzToolbar.swift:152`): `horizon.live_dot.size` (7) across, full radius, the
  `depth.live_dot_*` halo and glow; pulses to half opacity and 80% scale and back every `horizon.live_dot.period`
  (`ease.in_out`); at rest under reduced motion or `horizon.static`. Decorative.
- Web: the `hz-live-dot` / `hz-live-dot-ai` classes (`styles/tactile.css`). No story of its own (HzKey's `key`).

### HzTooltip — `tooltip.luau`

- Props: `text: string`, `shortcut: { string }?`, `side = "top"` (`top bottom left right`), `is_enabled = true`
  (false leaves it out, e.g. a trigger whose menu is open), the trigger as a child. `HzTooltip.props(text, { shortcut?,
  side?, is_enabled? })` returns the props to merge into any node (no wrapper); `HzTooltip.Bubble { text, shortcut? }`
  is the bubble alone (mocks); `HzTooltip.card(node, { side?, align?, offset?, delay? })` the props of a hover card
  (an interactive tooltip, the web's HoverCard: HzHoverCard), its content painted by the caller.
- Desktop (`Components/Overlays/HzTooltip.swift:7`): the `tooltip` fill, radius control, 10 × 6 in, `text.sm` in
  `tooltip_fg`, elevation 3; shortcut keys 8 after, mono, 2 apart, at 60%. Opens after the pointer rests
  `horizon.tooltip.delay` (400 ms) or as keyboard focus arrives, 6 off, centred; leaves on pointer exit, press or
  a key. Takes no focus, lets the pointer through. Cannot be pinned open (Gaps).
- Web: `Tooltip` (`components/overlays/Tooltip.tsx`). Story `tooltip` (280×70 on surface). GPUI:
  `Tooltip/WithShortcutBelow`.

### HzPopover — `popover.luau`

- Props: `is_presented` (state), `anchor: Node` (toggles `is_presented` itself), `side = "bottom"`, `align = "start"`
  (`start center end`), `arrow = false`, `width` (points, a token, or false for the content's; default
  `horizon.popover.width` 280), `padding = "$horizon.space.12"`, `label`, `autofocus = true`, `build` (content built
  each time it opens, after the children), content children. `HzPopover.Panel { arrow?, width?, padding?, … }` is the
  panel alone (mocks, stories).
- Desktop (`Components/Overlays/HzPopover.swift:14`): the `popover` depth (overlay fill, radius card, elevation 3),
  `text.md` `fg`; 6 from the anchor (8 with the arrow, pointing at its middle), flipping and kept in the window.
  A click outside or Escape closes; opened, focus moves to its first control and stays inside; closed, it returns
  to the anchor. No opening motion (Gaps).
- Web: `Popover` (`components/overlays/Popover.tsx`). Story `popover` (320×150 on surface). GPUI: `Popover/Default`.

### HzDialog — `dialog.luau`

- Props: `is_presented` (state), `title`, `description`, `size = "md"` (`sm md lg xl`: `horizon.dialog.*`, 400 520
  680 880), `is_dismissible = true`, `on_dismiss`, `footer: { Node }?`, body children. `HzDialog.Panel { title, size,
  on_close, … }` is the panel alone.
- Desktop (`Components/Overlays/HzDialog.swift:52`): HzSheet's floating panel (dialog fill, elevation 4, window
  radius on every corner), at most `horizon.dialog.max` of the window tall, the body scrolling; header 20 in (title
  `text.lg` semibold, description `text.md` `fg_muted`, a small ghost close button when dismissible), body 20 in,
  the footer bar on `panel` with its actions at the end. On zgx's `ui.modal` over `scrim`: Escape, a scrim click and
  the close button dismiss when dismissible (`on_dismiss` told), else only the footer's actions. Tab stays inside;
  opens with the panel focused (Gaps), focus returns as it closes.
- Web: `Dialog` (`components/overlays/Dialog.tsx`). Story `dialog` (600×340 on canvas). GPUI: `Dialog/RenameFile`.

### HzMenu — `menu.luau`

- Props: `items: { Item }`, `highlights_first = false` (opened from the keyboard), `takes_focus = true`,
  `on_dismiss(by_keyboard)`, `on_close_submenu`, `id`. Items are plain tables (`kind` default `"item"`):
  `{ id, label, icon?, shortcut?, disabled?, danger?, action? }`, `{ kind = "checkbox", id, label, is_on (state),
  shortcut? }`, `{ kind = "radio", id, selection (state), options = { { value, label } } }`, `{ kind = "submenu", id,
  label, icon?, items, is_initially_open? }`, `{ kind = "separator", id }`, `{ kind = "label", id, label }`;
  constructors `HzMenu.item(id, label, opts?)`, `.checkbox(id, label, is_on, opts?)`, `.radio(id, selection,
  options)`, `.submenu(id, label, items, opts?)`, `.separator(id)`, `.label(id, label)`.
- Desktop (`Components/Overlays/HzMenu.swift:163`, HzMenuPanel): a tray (radius tray, 8 in, min 240); rows
  `size.list_row`, 10 in, 8 between parts, `text.md`; a 16 lead slot on every row when any row has an icon (`fg_muted`),
  check or 6-point dot; shortcut mono `text.sm` `fg_subtle` 24 after; submenu chevron; danger rows `danger_fg`;
  disabled rows dimmed and skipped; separators a groove line 10 in an 18 block; labels caps `text.xs` `fg_subtle`.
  One raised keycap highlight glides (`horizon.duration.2`) to the pointer's or keyboard's row. Keys: Up/Down (no
  wrap), Home/End, PageUp/PageDown, Return/Space run, Right/Left open/close a submenu, Escape, typeahead (1 s; a
  repeated key cycles). Running a row closes first, then acts; checkbox toggles `is_on`, radio sets `selection`.
  Submenus open beside their row, 4 off (Gaps).
- Web: `MenuPanel` (`components/overlays/Menu.tsx`). Story `menu` (300×310 on surface). GPUI: `DropdownMenu/Default`.

### HzDropdownMenu, hzDropdownMenu, hzContextMenu — `dropdown_menu.luau`

- Props: `HzDropdownMenu { items, is_presented?, side = "bottom", align = "start", trigger? }`; `trigger(toggle) ->
  Node` (default a ghost "More actions" HzIconButton). `hzDropdownMenu(node, { items, is_presented (state), side?,
  align? })` hangs the menu on any node the caller toggles; `hzContextMenu(node, { items, … })` opens it on secondary
  click (Control-click), Shift-F10 or the Menu key.
- Desktop (`Components/Overlays/HzDropdownMenu.swift:52`): an HzMenu in a clear `ui.popover`, 6 from the trigger,
  flipping and kept in the window. Opened by Return, Space or Down the first row starts highlighted; by a click none.
  Takes focus; Escape, a chosen row or a click outside close it, focus back on the trigger. The trigger's tooltip is
  off while open. A context menu opens at the pointer, 2 to its right, its top there (its own HzMenu, Gaps).
- Web: `DropdownMenu` (`components/overlays/DropdownMenu.tsx`), `ContextMenu` (`components/overlays/ContextMenu.tsx`).
  Shown by story `menu`.

### HzCommandPalette — `command_palette.luau`

- Props: `is_presented` (state; omitted: the panel inline), `query` (state), `items` (`{ id, label, group?, kind?
  (HzFileIcon kind), icon?, ai_icon?, detail?, shortcut? = { "⌘", "N" }, on_select? }`; default
  `HzCommandPalette.defaults`, the web's twenty), `tabs` (default `HzCommandPalette.default_tabs`: All Files Symbols
  Actions; `{}` hides the strip), `tab` (state; its own by default), `placeholder`, `hotkey = true` (shows the ⌘K
  keycap), `footer` (string, or false for none). `HzCommandPalette.hotkey(open)` declares the ⌘K / Ctrl+K
  `ui.command` (View ▸ Command palette) toggling `open`: the app must call it at its script's top level, the only
  place zgx takes `ui.command`. `HzCommandPalette.model` is the filtering logic.
- Desktop (`Components/Overlays/HzCommandPalette.swift:166`): a tray (radius tray, 8 in, `horizon.palette.width`): a
  48-tall search well (17 magnifier, `text.lg`); 28-tall tab pills, the current one a raised key; results at most 420
  tall, scrolling: per group a caps label with its count, `size.palette_row` rows (16 icon `fg_muted`, `ai_2` for
  `ai_icon`; label 14.5 with matched letters semibold and underlined in `success`; the ↵ keycap on the active row,
  else the shortcut mono, else the detail caps); "No results"; the footer. HzFuzzy matching, rows by score within
  group order. The input keeps focus: Up/Down (wrapping), Return runs (`on_select`, then closes), Tab/Shift-Tab
  cycle tabs, Escape closes; hover activates, click runs. Presented over the scrim 18% down, centred; a scrim click
  closes; focus returns; the query is kept.
- Web: `CommandPalette` (`components/overlays/CommandPalette.tsx`). Stories `command-palette` (600×588 on canvas,
  empty query) and `command-palette-query` (600×400). GPUI: `CommandPalette/EmptyQueryGrouped`,
  `CommandPalette/QueryWithMatches`.

### HzFuzzy — `fuzzy.luau`

- `HzFuzzy.match(query, text) -> { score, ranges }?`: case-insensitive subsequence; consecutive runs and word starts
  score up, gaps and late starts lightly down, the best alignment wins; after the first character a match moves into
  another word only at its first character ("rate" matches RateTable, not "Reformat Code"). `ranges` are 1-based
  inclusive character (code point) spans; an empty query matches with score 0.
- Desktop (`Foundation/HzFuzzy.swift:17`), line for line. Web: `lib/fuzzy.ts`. No story (the palette's).

### HzModelPicker — `model_picker.luau`

- Props: `selection` (state of a model id), `models` (`{ id, name, provider?, description?, context?, badge?, speed?,
  intelligence? }`, 1 to 3; default `HzModelPicker.defaults`, the three Apollo tiers), `is_presented` (state),
  `compact = false` (a small ghost trigger, the list above), `disabled`.
- Desktop (`Components/AI/HzModelPicker.swift:77`): a keycap button naming the model with a chevron; an HzPopover
  `horizon.model_picker.width` wide, 6 in, below (above when compact): name `text.md` medium with its HzBadge and a
  check on the chosen one, description `text.sm` `fg_muted`, context and three-dot speed/depth meters `text.xs`
  `fg_subtle`; rows 2 apart, 8 / 10 in, the active row a raised keycap. The list takes focus on the chosen row:
  Up/Down (wrapping), Home/End, Return/Space choose and close, Escape closes; focus back on the trigger.
- Web: `ModelPicker` (`components/ai/ModelPicker.tsx`). Story `model-picker` (360×330 on surface). GPUI:
  `ModelPicker/Open`.

### HzSelect — `select.luau`

- Props: `options` (`{ value, label, icon?, description?, disabled?, group? }` or plain strings), `selection` (state
  of a value), `placeholder`, `size = "md"`, `is_presented` (state), `label`, `disabled`, `validation`, `required?`
  (default the enclosing HzFormField's: drawn nothing, as the web's `aria-required`; the trigger's accessible
  description says "Required"), `id`.
- Desktop (`Components/Inputs/HzSelect.swift:37`): HzField's well (hover darkens, focus lifts to `surface` with the
  focus glow) showing the label or the placeholder in `fg_subtle`, a 16 chevron. The list 6 below in a tray (radius
  tray, 8 in) at least the trigger's width: `size.list_row` rows (10 in, 16 icon `fg_subtle`, label, description
  `text.sm` `fg_subtle`, a 14 check on the chosen), the highlight a raised keycap; ungrouped first, then groups under
  caps labels. Keys (Radix): Space, Return or arrows open (chosen highlighted), letters typeahead on the trigger; in
  the list arrows (no wrap), Home/End over enabled rows, Return/Space choose, typeahead, Tab stays, Escape closes;
  focus back on the trigger. Reads validation from an enclosing HzFormField. As tall as its options (Gaps).
- Web: `Select` (`components/inputs/Select.tsx`). Stories `select` (520×74 on surface), `select-open` (300×250).
  GPUI: `Select/Default`, `Select/Open`.

### HzSplitButton — `split_button.luau`

- Props: `title: string`, `variant = "primary"` (`primary secondary`), `size = "md"`, `menu: { HzMenu.Item }`,
  `disabled` (both halves), `action`, `is_presented` (state; its own by default).
- Desktop (`Components/Actions/HzSplitButton.swift:9`): two halves of one pill, square where they meet, a 1-point
  divider (`depth.split_divider` on primary, the groove on secondary); the chevron half is square at the control
  height and opens `menu` below, aligned to its end (hzDropdownMenu: Return, Space, Down; focus back on the
  chevron). Role group labelled by the title.
- Web: `SplitButton` (`components/actions/SplitButton.tsx`). Story `split-button` (300×70 on surface). GPUI:
  `SplitButton/Variants`.

### HzButtonGroup, HzToggleButton — `button_group.luau`

- Props: `HzButtonGroup { attached = false, label?, buttons… }`; `HzToggleButton { title, is_on (state), size =
  "md", icon?, disabled?, id? }`.
- Desktop (`Components/Actions/HzButtonGroup.swift:51`, `:77`): buttons 8 apart, role group; `attached` joins them
  into one bar: each overlaps the previous by a point, meeting corners square, every labelled button but the last
  moves a point of padding from start to end. Buttons read their place from `horizon.button_group`. The toggle is a
  ghost button sunk (key-down) while on, `selected`; a click toggles. Hovered/focused button not raised (Gaps).
- Web: `ButtonGroup` (`components/actions/ButtonGroup.tsx`), `ToggleButton` (`components/actions/ToggleButton.tsx`).
  Story `button-group` (300×162 on surface). GPUI: `ButtonGroup/Attached`.

<!-- Web overlays (ZgxWebOverlays): HzConfirmPopover, HzHoverCard, HzSelectionToolbar, HzContextTray, HzCollapsible,
HzLoader, HzSkeleton -->

### Web overlays (ZgxWebOverlays)

horizon-ui components with no HorizonDesktop counterpart in the earlier steps: two anchored overlays built on HzPopover
and HzTooltip.card, the selection toolbar and context tray of the agent surfaces, the generic disclosure, and the busy
indicators. Tests: `tests/web_overlays.test.luau` on `tests/fixtures/web_overlays.luau`. Their sizes and times are
`horizon.confirm_popover.*`, `.hover_card.*`, `.selection_toolbar.*`, `.context_tray.*`, `.loader.*`, `.skeleton.*`
(`tools/web_overlays_tokens.py`). Zgx differences are in docs/Gaps.md, Web overlays.

### HzConfirmPopover — `confirm_popover.luau`

- Props: `title?`, `description?`, `confirm_label = "Confirm"`, `cancel_label = "Cancel"`, `tone = "danger"` (`danger
  accent`), `on_confirm`, `is_presented` (state; its own by default), `trigger(toggle) -> Node`.
  `HzConfirmPopover.Panel { … }` is the panel alone.
- Web (`components/feedback/ConfirmPopover.tsx`): an HzPopover `horizon.confirm_popover.width` (280) wide, 12 in,
  below the trigger, start-aligned, 6 off; title `text.md` medium, description 4 under in `text.sm` `fg_muted`, then
  12 under, at the end, a small ghost Cancel and the confirm button in the tone's variant, 8 apart. Either closes it
  (confirm then calls `on_confirm`); Escape and a click outside close it; focus opens on Cancel and returns to the
  trigger. Stories `confirm-popover` (320×150 on surface), `confirm-popover-accent` (320×120). GPUI:
  `ConfirmPopover/Danger`, `ConfirmPopover/Accent`.

### HzHoverCard — `hover_card.luau`

- Props: `trigger: Node`, `side = "bottom"`, `open_delay` (ms; default `horizon.hover_card.delay`, 400), content
  children. `HzHoverCard.Panel { … }` is the card alone.
- Web (`components/overlays/HoverCard.tsx`): HzTooltip.card (zgx's interactive tooltip) holding HzPopover's surface
  (`popover` depth), `horizon.hover_card.width` (300) wide, 16 in, `text.md`; start-aligned, 8 off, flipping. Opens
  after the rest or on keyboard focus; the pointer can move into it; Escape closes it. Story `hover-card` (360×230 on
  surface: an HzResourceChip and the open card). GPUI: `HoverCard/Default`.

### HzSelectionToolbar — `selection_toolbar.luau`

- Props: `text`, `actions` (`{ id, label, icon?, shortcut?, ai? }`; `HzSelectionToolbar.defaults` the web's five),
  `on_action(id, text)` (`"describe"` for the prompt), `open = true` (a boolean or a state), `anchor = "above"`
  (`above below`). `HzSelectionToolbar.keys_of(shortcut)` splits a shortcut into keycaps.
- Web (`components/ai/SelectionToolbar.tsx`): a pill tray `horizon.selection_toolbar.h` (48) tall, 16 / 6 in, 6
  apart: "Describe edits" (32 tall, 14 pen `fg_subtle`, `text.sm` `fg_muted`, `fg` on hover) and small ghost
  HzButtons, AI ones leading with the sparkle in `ai_2`, shortcuts trailing as HzKbd keys (leading ⌘⇧⌥⌃ each a
  key). The selected text (mono `text.base` on `selected`, radius chip, 4 in) 8 below (or above), centred. One Tab
  stop, Left/Right/Home/End (`focus_group`), role toolbar "Selection actions". Stories `selection-toolbar` (600×120
  on canvas), `selection-toolbar-below` (520×120). GPUI: `SelectionToolbar/Above`,
  `SelectionToolbar/BelowWithShortcuts`.

### HzContextTray — `context_tray.luau`

- Props: `items` (a list or a state of one; `{ id, kind, label, detail?, tokens?, file_kind?, pinned? }`, `kind` in
  `file selection symbol url doc terminal image`), `on_remove(id)`, `on_pin_change(id, pinned)`, `layout = "row"`
  (`row grid`).
- Web (`components/ai/ContextTray.tsx`): keyed `ui.each` (key `id`) of cards `horizon.context_tray.card` (200) wide:
  `card` depth, 10 in, rows 4 apart; kind glyph (HzFileIcon for files, else a 16 icon `fg_muted`) and label
  (`text.base` medium); detail (`text.sm` `fg_muted`) and tokens (mono `text.xs` `fg_subtle`, tabular, `1.2k`).
  Hover lifts a point to elevation 2. Pin and Remove (20 square, radius chip, 14 glyphs, `hover` fill) top right,
  shown on hover or focus within; a pinned card's pin always (`inset`, `fg`, filled, `pressed`). Row: one sideways
  scrolling line, 8 apart, 4 in; grid: as many 200 columns as fit. Stories `context-tray` (680×110 on canvas),
  `context-tray-grid` (680×180). GPUI: `ContextTray/Row`, `ContextTray/Grid`.

### HzCollapsible — `collapsible.luau`

- Props: `title`, `is_open` (state or initial boolean; default closed), `meta?`, `variant = "default"` (`default
  caps link`), `role?`, content children.
- Web (`components/overlays/Collapsible.tsx`): through `disclosure.luau` (shared with HzErrorCard's `link` and
  HzPropertyGrid's `caps`): `default` a `size.control_lg` row, 8 in, radius control, `text.base` medium, `hover_2` on
  hover, a 16 chevron `fg_subtle` turning 90° open (`horizon.duration.1`); `meta` `text.sm` `fg_subtle` at the end.
  The content's height eases open and shut (`horizon.duration.3`) on a change only. A button with `expanded`.
  Stories `collapsible` (360×110 on surface, open), `collapsible-variants` (360×150, each variant closed). GPUI:
  `Collapsible/Open`, `Collapsible/CapsGroup`.

### HzLoader — `loader.luau`

- Props: `variant = "wave"` (`wave dots orbit arc`), `label?`, `tone = "accent"` (`accent ai`).
- Web (`components/feedback/Loader.tsx`): wave four 3 × 14 bars 3 apart, dots three 6-point 4 apart (both the tone's
  fill: accent, or the AI gradient), orbit two dots on an 18 `line_strong` ring, arc a three-quarter stroke over an
  18 `hover_2` ring (`accent` / `ai_2`); the label 10 after in `text.sm`, the busy text (`hz-shimmer-text`,
  `hz-ai-shimmer`) as a layer shader. Moving while shown (bars and dots staggered, orbit and arc turning, the band
  sweeping, at the web's periods); at rest under reduced motion or `horizon.static`. Role status, named by the
  label. Story `loader` (260×150 on surface). GPUI: `Loader/Variants`.

### HzSkeleton — `skeleton.luau`

- Props: `width` (points or a percentage), `height`, `radius = "chip"` (`chip control card full`), `lines` (default
  3, or 1 when a width or height is given).
- Web (`components/feedback/Skeleton.tsx`): rows `horizon.skeleton.line` (10) tall, 8 apart, the last of several 60%
  wide; `hz-animate-skeleton` as a fill shader (`pressed` band over `hover_2`) sweeping every
  `horizon.skeleton.sweep_ms` on the frame clock while shown, at its rest pose under reduced motion or
  `horizon.static` (the gallery). Decorative. Story `skeleton` (320×140 on surface). GPUI: `Skeleton/ListItem`.

<!-- end Web overlays -->

<!-- Web data (ZgxWebData) -->
### Web data (ZgxWebData)

Web-only components (horizon-ui has them, horizon-native doesn't): props are the web's in snake_case. Specimens are
the design previews' (`.design-sync/previews/*.tsx`); references in `tools/references/web_data.tsx`. Sizes the web
writes as classes are `horizon.change_table.*`, `.filter.*`, `.minimap.*`, `.live_view.*`, `.scroll_area.*`
(`tools/web_data_tokens.py`).

### HzChangeTable — `change_table.luau`

- Props: `rows` (`{ id, field, before, after, change }`, `change` `added removed modified unchanged`; a list or a
  state, keyed by `id`), `show_unchanged = true` (a value, state or function), `label` (default "Changes").
- Web: `ChangeTable` (`components/data/ChangeTable.tsx`): a card with a panel header (caps Field / Before / After),
  columns 1 : 1.5 : 1.5, mono sm cells at least `size.row` tall, before/after tinted and struck by the change, a
  2-point VCS marker. Stories `change-table`, `change-table-changes` (640×222, 640×196 on canvas). GPUI:
  `ChangeTable/AllFields`, `ChangeTable/ChangesOnly`.

### HzFilteredTable — `filtered_table.luau`

- Props: `columns`, `rows` (HzDataGrid's), `filters` (state of `{ id, field, op, value }`) / `default_filters`,
  `menu_open` / `default_menu_open`, `label`. `HzFilteredTable.matches(columns, row, chips)` is the rule.
- Web: `FilteredTable` (`components/data/FilteredTable.tsx`): pill chips (header, op, a value input as wide as its
  text, remove), a secondary sm "Filter" HzDropdownMenu adding a "contains" chip (its value takes focus), then
  HzDataGrid with the sm "No rows match these filters" empty state. Stories `filtered-table`, `filtered-table-empty`
  (734×172, 734×264 on canvas). GPUI: `FilteredTable/OneChip`, `FilteredTable/NoMatch`.

### HzMinimap — `minimap.luau`

- Props: `lines` (syntax.luau / HzCodeEditor lines, list or state) or `code` + `language`; `viewport` (`{ from, to }`,
  value, state or function). Decorative.
- Web: `Minimap` (`components/shell/Minimap.tsx`): 64 wide, 8 in, a 2-point bar row per line at 40% (`char` 0.8 a
  character, `pitch` 3), the viewport a chip-radius `hover` box. HzBlueprint keeps its own minimap (another thing).
  Story `minimap` (381×172 on canvas). GPUI: `Minimap/Viewports`.

### HzAgentLiveView — `agent_live_view.luau`

- Props: `agent_name`, `task`, `state = "acting"` (HzAgentStatus's), `frame` (node), `log` (`{ time, text }`, list or
  state), `progress` (0–100), `on_pause`, `on_stop`, `on_take_over`. `HzAgentLiveView.MockBrowser { url?, cursor?,
  active? }` is the web's stand-in page; `HzAgentLiveView.entry_keys(log)` its keys.
- Web: `AgentLiveView` (`components/ai/AgentLiveView.tsx`): window-radius card (shadow 3, ai ring live / hairline
  ring), HzAgentStatus header with an ai LIVE HzBadge (`leading` HzLiveDot), xs HzProgressBar, the frame on the well
  beside a 240 action log (HzScrollArea, newest fg, new entries slide up), sm Pause / Take over / Stop and the
  percentage. Uses HzSkeleton. Stories `agent-live-view`, `agent-live-view-done` (760×442 on canvas). GPUI:
  `AgentLiveView/Acting`, `AgentLiveView/Done`.

### HzStack, HzInline — `stack.luau`

- Props: `gap` (the web's steps 0 1 2 3 4 6 8, default 2, or a space token), `align` (Stack stretch, Inline
  center), Inline `justify` (`start center end between`) and `wrap`; everything else is the column's / row's.
- Web: `Stack`, `Inline` (`components/foundations/Stack.tsx`). Stories `stack`, `stack-gaps`, `inline-justify`,
  `inline-wrap`, `inline-icons`. GPUI: `Stack/*`, `Inline/*`.

### HzDivider — `divider.luau`

- Props: `orientation = "horizontal"`, `variant = "solid"` (`dashed`: line_strong), `label` (caps xs fg_subtle split).
- Web: `Divider` (`components/foundations/Divider.tsx`). Stories `divider`, `divider-label` (360×120, 360×102).
  GPUI: `Divider/DarkTheme`, `Divider/WithLabel`.

### HzScrollArea — `scroll_area.luau`

- Props: `max_height`, `horizontal`; everything else is zgx's `scroll` (`rounded`, `bg`, `offset`, `follow`…).
- Web: `ScrollArea` (`components/foundations/ScrollArea.tsx`, Radix `type="hover"`): zgx's scrollbar styled as the
  web's thin overlay thumb, shown on hover or scroll. Stories `scroll-area`, `scroll-area-log` (320×194, 320×152).
  GPUI: `ScrollArea/FileListScroll`, `ScrollArea/LogOutput`.

Portal and VisuallyHidden have no component: zgx's layers (`ui.popover`, `ui.modal`) and accessibility props
(`label`, `aria_hidden`, `live`) cover them.
<!-- end Web data -->
