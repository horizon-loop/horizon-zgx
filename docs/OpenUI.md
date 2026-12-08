# OpenUI Lang in horizon-zgx

`horizon.openui` parses, evaluates and draws [OpenUI Lang](https://www.openui.com/docs/openui-lang) 1.0 messages
written with HorizonUI's component library (v0.4.5, zgx `b9e744d`), with the renderers `horizon.a2ui` draws A2UI
surfaces with. API: [horizon/openui/API.md](../horizon/openui/API.md).

## What is supported

- **Parser and runtime:** a Luau port of horizon-gpui's `horizon-openui` (itself a port of `@openuidev/lang-core`
  1.3.0): streaming parse, statements and references, expressions, built-in functions and action steps, schema
  checks with lang-core's errors, `$variables` and two-way props, validation rules, `Query` and `Mutation` through
  the app's tools, edit merge, serialization. Where it differs from lang-core: API.md, "The parser and runtime".
- **Library:** HorizonUI's, horizon-ui's `openui/library.json` (the web library's `toSpec()`, 67 components, root
  `Column`), generated into `horizon/openui/library_spec.luau` by `tools/openui_suites.py`.
- **Components:** all 67, drawn by the A2UI renderers (`horizon/a2ui/render`): the OpenUI session builds the snapshot
  an A2UI session builds, so the registry and every renderer are shared. Components inside list items (Tabs' tabs,
  Accordion's items, a Blueprint's flows) are child instances and draw.
- **HorizonUI's runtime fixes** (reported upstream) hold, with tests (`tests/openui_fixes.test.luau`,
  `tests/openui_render.test.luau`):
  - a plain list of actions is data the component receives (thesysdev/openui #1880);
  - an object with a `steps` list keeps its other fields (#1881);
  - components inside the `any` fields of list items draw (#1883).
- **Reloads:** a session with an `id` keeps the user's edits across zgx reloads and reports its errors once.

## Conformance

`tests/openui.test.luau` runs horizon-ui's shared suite (`openui/`, as Luau tables by `tools/openui_suites.py`) as
OpenUI's Appendix B runner does, ported from lang-core's reference runner through horizon-gpui's
`tests/conformance.rs`:

| Suite | Cases | Pass |
| --- | --- | --- |
| OpenUI spec 1.0, programs | 59 | 59 |
| OpenUI spec 1.0, interactions | 12 | 12 |
| HorizonUI fixtures, whole | 9 | 9 |
| HorizonUI fixtures, streamed (per line, mid-string, mid-bracket) | 27 | 27 |

No case is skipped or known to fail. A streamed case must match both after its last chunk and as a batch parse of
the joined chunks.

## Stream cost

The pending statement is parsed again with every chunk, and the program materialized. `tests/openui_stream.test.luau`
streams the largest fixture (`003-diff-review`, 3,579 bytes) one token per chunk (each OpenUI Lang token with the
space before it, a string literal cut at its words: 1,061 chunks) and fails when a chunk's parse takes a 60 Hz frame
(16.7 ms). On an Apple Silicon Mac, three runs after a warm-up:

| Per chunk | Median | 95th percentile | Worst |
| --- | --- | --- | --- |
| Parse (the streaming parser's push) | 0.15–0.16 ms | 0.25–0.27 ms | 0.35–0.44 ms |
| A session's update (parse, evaluation, the snapshot the views draw) | 0.22–0.23 ms | 0.34–0.37 ms | 0.51–0.66 ms |

The whole stream parses in about 160 ms of CPU; its worst chunk uses under 3% of a frame.

## Parity

Each `openui-<fixture>` story draws HorizonUI's fixture program in the frame of the A2UI story of the same fixture.
Scored with horizon-ui's `scripts/a2ui-parity.py` measure (each shot trimmed to its content and padded, the share of
pixels off by more than 24/255) against zgx's A2UI shot of the same fixture, and with `tools/compare.py` against the
web: `tools/references/openui.tsx`, horizon-ui's `HorizonOpenUIRenderer` drawing the same program.

| Story | vs zgx A2UI (dark / light) | vs web OpenUI (dark / light) | web OpenUI vs web A2UI (dark / light) |
| --- | --- | --- | --- |
| `openui-basic-catalog-all` | 0.00% / 0.00% | 0.62% / 0.61% | 0.00% / 0.00% |
| `openui-contact-form` | 0.38% / 0.44% | 8.75% / 9.01% | 10.93% / 11.23% |
| `openui-approval-card` | 0.00% / 0.00% | 1.74% / 1.78% | 0.00% / 0.00% |
| `openui-run-summary` | 0.12% / 0.12% | 1.44% / 1.55% | 1.20% / 1.36% |
| `openui-settings-form` | 0.00% / 0.00% | 4.73% / 5.75% | 5.19% / 6.00% |
| `openui-diff-review` | 0.00% / 0.00% | 2.65% / 2.79% | 0.93% / 1.17% |
| `openui-blueprint` | 0.00% / 0.00% | 1.12% / 1.03% | 0.00% / 0.00% |
| `openui-question` | 0.00% / 0.00% | 0.99% / 1.02% | 0.00% / 0.00% |
| `openui-review-finding` | 0.00% / 0.00% | 1.22% / 1.25% | 0.00% / 0.00% |

- **Against zgx's A2UI shot** every story is within 1%: the same views draw the same data. Seven are pixel for
  pixel the same. The contact form's two name columns are 190 wide (OpenUI has no `weight`; the A2UI stream gives
  each column `weight: 1`), and run-summary's three stats sit at their content width for the same reason.
- **Against the web** the stories where zgx's A2UI shot is within the bar stay within it, but for the contact form
  and the settings form, and diff-review moves 0.8 points: there the web's OpenUI renderer draws differently from the
  web's own A2UI renderer (last column). It hands a component the `null` a program writes as a positional
  placeholder (`TextField("…", "Email", null, "shortText", null, …, {required: true})`), where the A2UI renderer
  leaves the prop out: a field's `size: null` draws a well without its height (the contact form's email and phone,
  the settings form's agent name), and diff-review's badge and button differ the same way. zgx, as horizon-gpui,
  reads a null prop as absent, as the A2UI renderers do. docs/Gaps.md lists the two stories over the bar.
- **Rows without weights** draw as the web's (each child at its content width, a single-line field 190 wide, 24 more
  with a leading icon, 28 with the clear button), A2UI's too; the A2UI shots are unchanged (0.00% before and after).

To reproduce:

```sh
cargo test --manifest-path harness/Cargo.toml --test shots
python3 tools/compare.py openui-basic-catalog-all openui-contact-form …   # against the web
node tools/render-references.mjs openui-…                                # the web references
```
