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
