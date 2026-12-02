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
   generated `tokens.luau` and `icons.luau` aside), and on any colour string (`"#…"`, `rgb(…)`, `hsl(…)`, `black`,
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
| `horizon.text.<step>.*` | steps `xs 11/14 sm 12/16 base 13/18 md 14/20 lg 16/22 xl 20/26 xxl 26/32`: `.size .line`, and `.tight .wide .caps` letter spacing in points |
| `horizon.weight.*` | `regular 400 medium 500 semibold 600 caps 500` |
| `horizon.font.*` | `sans mono` (Inter, JetBrains Mono; Geist with `HzTheme.setup { fonts = "geist" }`) |
| `horizon.duration.*`, `horizon.ease.*` | `1 120 2 180 3 260 press 90` ms; `out in_out spring` (anime.js `cubicBezier`) |
| `horizon.focus.*`, `horizon.press.*` | `width offset` of the focus ring; `y`, how far a pressed key sinks |
| `horizon.depth.*` | derived recipe colours declared in `theme.luau` (`key_hover.top/.bottom`) |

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

`HzTheme.setup { fonts?, wear?, themes? }`; `HzTheme { theme = "dark" | "light", children… }` scopes a subtree.
Native: `Theme/HzTheme.swift` (`.hzTheme(_:)`, `.hzAutomaticTheme()`). Story `depth` shows both themes.

### hzDepth — `depth.luau` (done)

`hzDepth(kind, props)`; `hzDepth.recipe(kind)`; `hzDepth.fill(group)`; `hzDepth.live_key(props, state?)`. Native: `Depth/HzDepthModifier.swift`
(`hzDepth(_:in:)`; recipes tray, raised, sunken, ink, accent, danger, ai, card, sheet). Desktop:
`Foundation/HzSurfaces.swift` (`hzSurface`, `hzTray`, `hzWell`, `hzKeycap`). Web: `tactile.css` (`hz-key`, `hz-tray`,
`hz-well`, `bg-hz-groove`), `shadow-hz-1…4`. Story `depth` (640×184 on surface). GPUI: `Tray/ToolbarTray`.

### HzButton — `button.luau`

- Props: `title: string`, `variant = "secondary"` (`primary accent secondary soft ghost danger ai`; desktop's default
  and list, a superset of the mobile's), `size = "md"`, `icon` (leading; desktop `leading`), `trailing` (icon),
  `full_width = false`, `is_loading = false`, `disabled`, `action`.
- Desktop: `Components/Actions/HzButton.swift:15`: heights 26/30/36, side padding 12/14/18 (`horizon.button.px.*`), a
  pill (as the web's `rounded-full`; square icon buttons take radius control); primary paints the ink fill, accent
  the accent fill, secondary the keycap (`hz-key`).
  Native mobile: capsule, depth by variant (primary ink, secondary raised, ghost none, danger, accent, ai), press tint.
- Web: `Button` (`components/actions/Button.tsx`, playground `actions-button`); stories like `button-variants`,
  `button-sizes`, `button-states`. GPUI: `Button/Variants`, `Button/Sizes`, `Button/States`.

### HzIconButton — `icon_button.luau`

- Props: `icon`, `label: string` (accessibility and tooltip), `variant = "ghost"` (`ghost secondary ai`), `size =
  "md"`, `is_on = false` (desktop `isSelected`), `fill` (native: a button variant painting it filled), `is_loading`,
  `disabled`, `action`.
- Desktop: `Components/Actions/HzIconButton.swift:20`: a square at the control height, radius 8; selected paints the
  raised keycap. Native: 44 circle, `raised` when on.
- Web: `IconButton` (`actions-button`, reference `icon-button`). GPUI: `IconButton/Variants`, `IconButton/Selected`,
  `IconButton/Sizes`.

### HzSegmented — `segmented.luau`

- Props: `options: { string }` (or `{ value, label, icon? }`), `selection` (state, 1-based), `size = "md"`, `label`
  (accessibility), `fills_width = false`.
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
  (`rounded pill`), `size = "md"`, `on_submit`, `disabled`.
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
  `show_line_numbers`.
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
  of ids; `"other"`, `"more"` reserved), `other_text` (binding), `status` (`open sending answered`; a state or value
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
  (hidden narrow). Footer: the status line `text.xs` fg_subtle and Send answer (primary sm; narrow lg). The
  conversation under a hairline: "Conversation" caps, the thread, the reply field. Up/Down move the single answer;
  Cmd-Return sends from anywhere in it.
- Web: `Question` (`components/ai/Question.tsx`; agent-components.md). Stories `question`, `question-multiple`,
  `question-answered`, `question-narrow`. GPUI: `Question/OneAnswer`, `Question/SeveralAnswers`, `Question/Answered`,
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
