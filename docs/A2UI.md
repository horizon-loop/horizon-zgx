# A2UI in horizon-zgx

`horizon.a2ui` renders A2UI 1.0 surfaces with horizon-zgx components (v0.4.3, zgx `b9e744d`). API:
[horizon/a2ui/API.md](../horizon/a2ui/API.md).

## What is supported

- **Protocol core:** a Luau port of horizon-gpui's `horizon-a2ui`. It covers messages and their validation, the data
  model and JSON Pointers, bindings, `@call` functions, the restricted regex, checks, actions and agent function
  calls. Its JSON reader (`a2ui.json`) keeps key order and `null`.
- **Components:** all 67 components of the HorizonUI catalog, mapped as horizon-ui's web renderer maps them
  (`packages/a2ui/src/views.tsx`).
  - The Basic Catalog's 18: `render/basic.luau`.
  - HorizonUI's 49: `render/horizon/` (13 controls, 14 display, 8 structure, 14 agent components).
  - Every HorizonUI icon name (173) draws its glyph. An unknown name draws nothing, as on the web.
- **Dates and times:** DateTimeInput shows the locale's short form as Chromium's date and time inputs do
  (`horizon/a2ui/locale.luau`, horizon-gpui's `locale.rs` table): `12/24/2026, 02:30 PM` in en-US, `24/12/2026` in
  en-GB, `24.12.2026, 14:30` in de-DE and ro-RO. It reads that form or ISO back and writes ISO 8601. The locale is
  the shared `horizon.a2ui.locale` when the host sets it, else the app's (`ui.locale`, with locale files), else en-US.
- **Conformance** (`tests/a2ui.test.luau`): **478 cases pass, 21 are skipped, 0 fail.** The cases are:
  - the A2UI project's 14 core suites;
  - the Basic Catalog's 43 examples;
  - the specification's contact form;
  - HorizonUI's seven fixtures and basic-catalog-all.

  Each skip has its reason in `tests/fixtures/a2ui_conformance.luau`: horizon-gpui's 12 skips, plus cases that only
  apply to v0.9.
- **Persistence:** a session given an `id` keeps a record in `ui.state` that survives a zgx reload. The record holds
  the number of messages applied, a rolling hash of them, a journal of the user's data model writes and the agent
  calls.
  - After a reload, the session replays its messages and puts each edit back after the same message it followed.
  - It sends nothing again during the replay.
  - If the replayed messages differ from the recorded ones, the session drops the journal and starts fresh.

## Apollo glue (in the app, never in `horizon/`)

- **Inbox:** Rust appends the agent's raw JSON or JSONL to `ui.shared("apollo.a2ui.inbox")`, as `{ seq, text }`
  entries. An app-level `ui.effect` drains the new entries into `session:process(text)`.
- **`on_send`:** hands each outbound message (`action`, `callAgentFunction`, `error`…) to a host action as exact
  JSON, for example `ui.invoke("a2ui.send", text)`.
- **Session id:** `a2ui.session { id = "apollo.chat", … }` is stable across reloads, so the user's edits survive
  them.
- **`caught_up`:** call `session:caught_up()` once the inbox is drained. It ends a reload's replay; a replay still
  short of the recorded count is dropped then.
- **Locale:** Rust sets `ui.shared("horizon.a2ui.locale")` to the system's locale (macOS: the current `NSLocale`'s
  identifier, region settings included, as `en_US@rg=rozzzz`), so dates read as in the user's browser.

## Gaps (docs/Gaps.md, "A2UI renderer")

- **No media player or network:**
  - Video and AudioPlayer draw a row with an Open link.
  - Image draws `data:` URLs and local paths; a remote image draws a still stand-in, as do remote avatars.
- **The system's locale** reaches DateTimeInput only from the host (`horizon.a2ui.locale`) or the app's locale files:
  zgx gives scripts no reading of it, so an app with neither shows en-US. Chromium's input also pads each date
  field by 1px a side, so the web's date is a few pixels wider.
- **Props read once rebuild the component when they change.** These props are titles, options and labels; the
  rebuilt component loses its focus and local view state. Values, checks, `disabled` and streamed data change in
  place.
- **Small look differences:**
  - Markdown ink.
  - HzButton label type.
  - Tag composed in the renderer.
  - TextArea with `autoGrow: false`.
  - CodeBlock `wrap` and its file glyph.
  - DiffReview language tables.
  - FileDrop `accept` filters by extension only.
  - NumberField `mono` draws mono digits; the web ignores the prop.
- **Modal triggers** open the Modal through a context.
- **Reloads lose focus and the caret,** as any zgx reload does.

v0.4.0 closed these gaps:

- SegmentedControl `disabled`, for the control and per option.
- `required` on Select and TagInput: said to assistive technology, never drawn, as on the web.
- NumberField `mono`.
- An unknown IconButton icon now draws nothing, where it drew a circle.
- ToolRun `args` are listed in the agent's key order.

## Parity

Each story draws the same stream with horizon-ui's renderer (`@horizonloop/a2ui`) as the web reference. Fixture
stories use the web parity page's frame: a 760 column with 24 padding, on the canvas. The contact form uses 560 with
16 padding. Dates are in de-DE: tools/render-references.mjs runs Chromium with `--lang=de-DE`, and the harness sets
`horizon.a2ui.locale` to the same.

The score is the share of pixels off by more than 24/255 at 2x, with a bar of 3%. To reproduce:

```sh
cargo test --manifest-path harness/Cargo.toml --test shots
python3 tools/compare.py --kitchensink <kitchensink>
```

The GPUI column is horizon-gpui's kitchensink `A2UI/*` story, scored the same way against the web. compare.py shows
it beside each sheet but never scores it.

| Story | Size | zgx dark | zgx light | GPUI dark | GPUI light |
| --- | --- | --- | --- | --- | --- |
| `a2ui-basic-catalog-all` | 760×900 | 0.62% | 0.61% | 4.62% | 5.88% |
| `a2ui-contact-form` | 560×720 | 0.33% | 0.33% | 10.52% | 11.83% |
| `a2ui-approval-card` | 760×410 | 1.74% | 1.78% | 6.41% | 5.31% |
| `a2ui-run-summary` | 760×920 | 0.43% | 0.38% | 3.43% | 3.32% |
| `a2ui-settings-form` | 760×640 | 0.35% | 0.37% | 0.87% | 0.89% |
| `a2ui-diff-review` | 760×630 | 1.90% | 1.98% | 3.74% | 3.80% |
| `a2ui-blueprint` | 760×610 | 1.12% | 1.03% | 2.31% | 2.13% |
| `a2ui-question` | 760×720 | 0.99% | 1.02% | 3.06% | 3.10% |
| `a2ui-review-finding` | 760×1030 | 1.22% | 1.25% | 3.11% | 3.15% |

Every A2UI story is within the bar in both themes, so none has a row in Gaps' "Stories over the bar".

Two layout fixes brought the fixtures under the bar:

- **HzPermissionPrompt** drew an empty description as a text line. It is now 0 tall, as the web's empty `div` is:
  approval-card went from 7.0% to 1.7%.
- **Missing icons.** The HorizonUI icon names the set lacked (Token, File…) now draw.

The harness's window is now 1200 tall, so the 920 and 1030 stories are no longer clipped at 900.

What remains is text rasterisation.
