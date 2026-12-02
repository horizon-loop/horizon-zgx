# Fidelity

Every gallery story against its web reference (horizon-ui at desktop scale, rendered by Chromium:
`docs/reference/`), for v0.1.0 at zgx `b9e744d`. The score is horizon-native's: the share of pixels whose largest
channel difference exceeds 24/255, the zgx shot (2x, Metal, Inter and JetBrains Mono) resized to the reference. The
bar is 3% per story and theme; a story over it has a row with its measured cause in docs/Gaps.md ("Stories over the
bar"), which is what lets `tools/compare.py` pass.

Reproduce: `cargo test --manifest-path harness/Cargo.toml --test shots && python3 tools/compare.py` (add
`--kitchensink <horizon-gpui's kitchensink>` for the GPUI panel). The sheets (`shots/sheets/<story>-<theme>.sheet.png`:
web | zgx | diff | horizon-gpui) are CI's `shots-macos` artifact.

| Story | Dark | Light | Note |
| --- | --- | --- | --- |
| `depth` | 0.00% | 0.00% | exact: gradients, wells, lit edges, shadows |
| `button-variants` | 5.23% | 5.55% | over: label widths drift a point a pill over seven pills (Gaps: Controls, text widths) |
| `button-sizes` | 2.12% | 2.30% | within the bar |
| `button-states` | 2.19% | 2.18% | within the bar |
| `icon-button` | 1.08% | 1.10% | within the bar |
| `segmented-control` | 2.37% | 2.40% | within the bar |
| `chip` | 2.62% | 2.64% | within the bar; reference composed from `hz-key` (no web Chip) |
| `tag` | 4.05% | 4.08% | over: `text.xs` label widths drift over seven tags (Gaps: Controls, text widths) |
| `switch` | 1.85% | 2.16% | within the bar |
| `text-field` | 1.16% | 1.11% | within the bar |
| `list-group` | 1.80% | 1.81% | within the bar; reference composed (no web list group) |
| `card-elevations` | 1.99% | 2.11% | within the bar |
| `card-footer` | 2.68% | 2.69% | within the bar |
| `section-label` | 1.61% | 1.66% | within the bar; reference composed from `hz-caps` |
| `large-title` | 4.06% | 4.04% | over: Inter's optical-size display cut on the web, the static text cut here (Gaps: Type) |
| `nav-bar` | 1.60% | 1.64% | within the bar; reference composed |
| `tab-bar` | 1.17% | 1.11% | within the bar; reference composed from `Tray` and `hz-key` |
| `sheet` | 1.02% | 0.79% | within the bar |
| `toast` | 3.77% | 3.78% | over: glyph edges of the three cards' text only (Gaps: Stories over the bar) |
| `prompt-composer` | 1.15% | 1.15% | within the bar |
| `action-bar` | 0.94% | 0.95% | within the bar |
| `code-block` | 4.25% | 4.24% | over: 12 px JetBrains Mono glyph edges, and the file glyph for the `.kt` monogram (Gaps: Composite) |
| `code-block-diff` | 4.57% | 4.58% | over: as `code-block`, over the diff tints |

17 of 23 stories are within the bar in both themes; the 6 over it differ in text rasterization and metrics alone
(Inter and JetBrains Mono drawn by zgx's text stack against Chromium's), with boxes, fills, shadows and colours lined
up, as each sheet's diff panel shows.

On Linux with Mesa's llvmpipe (CI's second job; measured in an Ubuntu 24.04 x86-64 container) every score is within
half a point of the table's, and the same 6 stories are over the bar.
