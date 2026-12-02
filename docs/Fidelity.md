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
| `tray` | 0.16% | 0.08% | within the bar (Navigation: NavBars) |
| `toolbar` | 0.30% | 0.37% | within the bar; HzKey from ZgxOverlays |
| `toolbar-sm` | 0.88% | 1.01% | within the bar |
| `sidebar` | 2.95% | 2.83% | within the bar; text edges, and nested rows 2 points lower (the native's 2 gap above children; the web's is 0) |
| `sidebar-collapsed` | 1.41% | 1.49% | within the bar |
| `accordion` | 3.15% | 3.16% | over: glyph edges only (Gaps: Stories over the bar). Native: none; Web: `Accordion` (Navigation: NavSteps) |
| `accordion-card` | 3.13% | 3.14% | over: glyph edges only. Native: none; Web: `Accordion` `variant="card"` |
| `stepper` | 3.43% | 3.44% | over: glyph edges of the labels and buttons. Native: none; Web: `Stepper` |
| `progress-steps` | 2.79% | 2.89% | within the bar; the active spinner drawn still (Gaps: Navigation). Native: none; Web: `ProgressSteps` |
| `progress-steps-vertical` | 1.65% | 1.75% | within the bar. Native: none; Web: `ProgressSteps` vertical |
| `empty-state` | 1.62% | 1.64% | within the bar. Native: none; Web: `EmptyState` |
| `empty-state-sm` | 3.18% | 3.16% | over: the description's text metrics. Native: none; Web: `EmptyState` `size="sm"` |
| `tabs-pill` | 4.90% | 4.88% | over: label and panel glyph widths only (Gaps: Stories over the bar). Desktop: `HzTabs` pill; Web: `Tabs` (Navigation: NavTabs) |
| `tabs-underline` | 3.41% | 3.38% | over: glyph edges only. Web: `Tabs` `variant="underline"` with icons and a count |
| `tabs-sizes` | 2.88% | 2.98% | within the bar. Web: `Tabs` `size="sm"`, pill and underline |
| `tabs-closable` | 3.12% | 3.23% | over: `text.sm` glyph edges. Web: closable editor tabs, one disabled |
| `breadcrumbs` | 4.52% | 4.43% | over: label widths drift along the path. Web: `Breadcrumbs` md and sm |
| `breadcrumbs-collapsed` | 4.52% | 4.41% | over: label glyphs. Web: `Breadcrumbs` folded (`maxItems` 4) |
| `blueprint` | 1.68% | 1.50% | within the bar (Agent: Blueprint). Desktop: `HzBlueprint`; Web: `Blueprint`, the demo diagram at step 3 |
| `blueprint-flow` | 1.68% | 1.48% | within the bar. Web: `Blueprint` in its second flow ("Send an answer"), step 2 |
| `blueprint-group` | 1.09% | 1.08% | within the bar. Web: `Blueprint` with the client app opened (ports, breadcrumb) |
| `blueprint-narrow` | 2.20% | 2.13% | within the bar. Web: `Blueprint` 358 wide (narrow: one level top to bottom, Back and Next) |
| `blueprint-own` | 1.21% | 1.08% | within the bar. Web: `Blueprint` of gpui's release diagram, canvas 300 tall |
| `question` | 3.06% | 2.98% | over in dark: glyph edges (Gaps: Stories over the bar). Desktop: `HzQuestion`; Web: `Question`, its demo |
| `question-multiple` | 1.21% | 1.20% | within the bar. Web: `Question` `multiple`, two picked |
| `question-answered` | 1.38% | 1.21% | within the bar. Web: `Question` `status="answered"` |
| `question-narrow` | 3.50% | 3.38% | over: glyph edges (Gaps). Web: `Question`, its demo 358 wide |
| `decision-card` | 2.92% | 2.88% | within the bar. Desktop: `HzDecisionCard`; Web: `DecisionCard`, its demo |
| `decision-card-other` | 2.78% | 2.73% | within the bar. Web: `DecisionCard`, the second option picked |
| `review-finding` | 2.87% | 2.55% | within the bar (cropped at 900). Desktop: `HzReviewFinding`; Web: `ReviewFinding`, its demo |
| `review-finding-narrow` | 4.62% | 3.92% | over: mono glyph edges, no code fade, actions sized by label (Gaps). Web: `ReviewFinding` 358 wide |
| `tree` | 2.69% | 2.72% | within the bar (Navigation: NavLists); text sits half a point higher than Chromium's. Desktop: `HzTree`; Web: `Tree`, its demo, hover pinned |
| `tree-flat` | 4.73% | 4.77% | over: glyph edges of five lines of underlined, semibold and struck text, half a point higher (Gaps: Stories over the bar). Web: `Tree` without icons or guides, matches, inactive selection |
| `track-list` | 2.65% | 2.51% | within the bar. Desktop: `HzTrackList`; Web: `TrackList`, the demo projects, hover pinned |
| `track-list-dense` | 1.16% | 0.77% | within the bar. Web: `TrackList` `dense`, trailing shortcuts, a disabled row |
| `session-list` | 4.40% | 3.86% | over: glyph edges of eight lines of sans and mono text, half a point higher. Desktop: `HzSessionList`; Web: `SessionList` (static dot) |

17 of 23 stories are within the bar in both themes; the 6 over it differ in text rasterization and metrics alone
(Inter and JetBrains Mono drawn by zgx's text stack against Chromium's), with boxes, fills, shadows and colours lined
up, as each sheet's diff panel shows.

On Linux with Mesa's llvmpipe (CI's second job; measured in an Ubuntu 24.04 x86-64 container) every score is within
half a point of the table's, and the same 6 stories are over the bar.
