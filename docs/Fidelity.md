# Fidelity

Every gallery story against its web reference (horizon-ui at desktop scale, rendered by Chromium inside `hz-root`:
`docs/reference/`), for v0.3.0 at zgx `b9e744d`. The score is horizon-native's: the share of pixels whose largest
channel difference exceeds 24/255, the zgx shot (2x, Metal, Inter and JetBrains Mono, macOS font smoothing off,
reduced motion) resized to the reference. The bar is 3% per story and theme; a story over it has a row with its
measured cause in docs/Gaps.md ("Stories over the bar"), which is what lets `tools/compare.py` pass.

Reproduce: `cargo test --manifest-path harness/Cargo.toml --test shots && python3 tools/compare.py` (add
`--kitchensink <horizon-gpui's kitchensink>` for the GPUI panel). The sheets (`shots/sheets/<story>-<theme>.sheet.png`:
web | zgx | diff | horizon-gpui) are CI's `shots-macos` artifact.

## Summary (macOS, Metal)

- **191 stories**, 382 shots (dark and light); v0.4.0 adds the seven A2UI fixture stories, v0.4.4 `question-tell-me-more`, v0.4.5 the ten OpenUI stories (nine with web references: two over the bar, docs/Gaps.md).
- **13 shots over the bar** (8 stories: `run-control`, `status-bar`, `editor-tabs`, `streamed-answer`, `caret`,
  `inline-suggestion`, `agent-live-view`, `agent-live-view-done`); every other story is within it in both themes.
- **Mean score 1.05%** (v0.3.0's 173 stories; the seven added score 0.35–1.98%).

What is left over the bar is text rasterization in strips that are mostly text, Chromium's line-box growth, the web's
slanted italic against a true one, the agent live view's gradient ring, and one element the web has and the native
doesn't (docs/Gaps.md); boxes, fills, shadows and colours line up, as each sheet's diff panel shows.

**Linux** (Mesa's llvmpipe, CI's second job; measured in an Ubuntu 24.04 arm64 container): 14 shots over the bar
(7 stories: the first five above, `status-bar-progress` and `review-finding-narrow`, all in Gaps.md), mean
1.36%; every score is within 1.7 points of macOS's, most within half a point. Measured for v0.2.0's 138 stories;
the 35 added since are macOS-only so far (Gaps.md's "not measured").

## Scores

| Story | Dark | Light | Note |
| --- | --- | --- | --- |
| `depth` | 0.00% | 0.00% | exact: gradients, wells, lit edges, shadows |
| `button-variants` | 1.63% | 1.85% | within the bar |
| `button-sizes` | 1.06% | 1.14% | within the bar |
| `button-states` | 0.97% | 1.32% | within the bar |
| `icon-button` | 1.08% | 1.10% | within the bar |
| `segmented-control` | 0.92% | 0.91% | within the bar |
| `chip` | 0.97% | 1.05% | within the bar |
| `tag` | 1.05% | 1.18% | within the bar |
| `switch` | 0.33% | 0.44% | within the bar |
| `text-field` | 0.02% | 0.01% | within the bar |
| `list-group` | 0.51% | 0.53% | within the bar |
| `card-elevations` | 0.47% | 0.50% | within the bar |
| `card-footer` | 0.16% | 0.17% | within the bar |
| `section-label` | 0.18% | 0.19% | within the bar |
| `large-title` | 0.27% | 0.28% | within the bar |
| `nav-bar` | 1.03% | 1.05% | within the bar |
| `tab-bar` | 0.61% | 0.62% | within the bar |
| `sheet` | 0.34% | 0.22% | within the bar |
| `toast` | 0.53% | 0.57% | within the bar |
| `prompt-composer` | 0.11% | 0.11% | within the bar |
| `action-bar` | 0.73% | 0.75% | within the bar |
| `code-block` | 1.78% | 1.75% | within the bar |
| `code-block-diff` | 1.76% | 1.75% | within the bar |
| `groove` | 0.00% | 0.00% | within the bar |
| `split-pane` | 0.29% | 0.29% | within the bar |
| `title-bar` | 2.62% | 2.55% | within the bar |
| `title-bar-windows` | 2.78% | 2.61% | within the bar |
| `run-control` | 5.45% | 5.29% | over: the web's empty live region shifts its chips 4 points (Gaps) |
| `dock-bar` | 0.32% | 0.32% | within the bar |
| `dock-panel` | 0.94% | 0.93% | within the bar |
| `editor-tabs` | 3.04% | 3.10% | over: glyph rasterization of the labels, synthesized italics (Gaps) |
| `path-bar` | 1.18% | 1.23% | within the bar |
| `status-bar` | 3.49% | 3.17% | over: glyph rasterization in a strip that is mostly text (Gaps) |
| `status-bar-progress` | 2.99% | 2.73% | within the bar; over on Linux: as `status-bar` (Gaps) |
| `app-frame` | 0.64% | 0.46% | within the bar |
| `code-editor` | 2.56% | 2.71% | within the bar |
| `terminal` | 2.08% | 2.04% | within the bar |
| `problems-list` | 0.72% | 0.74% | within the bar |
| `problems-list-flat` | 0.95% | 0.98% | within the bar |
| `settings-layout` | 0.18% | 0.22% | within the bar |
| `tabs-pill` | 0.93% | 0.84% | within the bar |
| `tabs-underline` | 0.47% | 0.48% | within the bar |
| `tabs-sizes` | 0.89% | 0.84% | within the bar |
| `tabs-closable` | 0.97% | 0.99% | within the bar |
| `breadcrumbs` | 1.10% | 1.11% | within the bar |
| `breadcrumbs-collapsed` | 1.36% | 1.37% | within the bar |
| `tray` | 0.16% | 0.08% | within the bar |
| `toolbar` | 0.16% | 0.25% | within the bar |
| `toolbar-sm` | 0.61% | 0.78% | within the bar |
| `sidebar` | 1.83% | 1.82% | within the bar |
| `sidebar-collapsed` | 1.41% | 1.52% | within the bar |
| `accordion` | 0.62% | 0.65% | within the bar |
| `accordion-card` | 0.57% | 0.60% | within the bar |
| `stepper` | 0.81% | 0.88% | within the bar |
| `progress-steps` | 0.81% | 0.90% | within the bar |
| `progress-steps-vertical` | 0.10% | 0.12% | within the bar |
| `empty-state` | 0.84% | 0.86% | within the bar |
| `empty-state-sm` | 1.27% | 1.28% | within the bar |
| `badge` | 2.39% | 2.45% | within the bar |
| `avatar` | 2.19% | 2.00% | within the bar |
| `file-icon` | 2.18% | 2.30% | within the bar |
| `status-pill` | 1.07% | 1.17% | within the bar |
| `resource-chip` | 1.08% | 1.09% | within the bar |
| `attachment-chip` | 0.81% | 0.93% | within the bar |
| `progress-bar` | 0.06% | 0.07% | within the bar |
| `progress-ring` | 1.02% | 1.15% | within the bar |
| `stat` | 1.59% | 1.70% | within the bar |
| `delta-pill` | 1.36% | 1.43% | within the bar |
| `sparkline` | 0.07% | 0.13% | within the bar |
| `caret` | 2.98% | 3.02% | over: Chromium's line-box growth (2 device pixels) (Gaps) |
| `tree` | 0.56% | 0.59% | within the bar |
| `tree-flat` | 1.42% | 1.56% | within the bar |
| `track-list` | 1.22% | 1.39% | within the bar |
| `track-list-dense` | 0.34% | 0.41% | within the bar |
| `session-list` | 0.97% | 1.08% | within the bar |
| `blueprint` | 1.22% | 1.11% | within the bar |
| `blueprint-flow` | 1.25% | 1.12% | within the bar |
| `blueprint-group` | 0.77% | 0.76% | within the bar |
| `blueprint-narrow` | 1.37% | 1.34% | within the bar |
| `blueprint-own` | 0.84% | 0.77% | within the bar |
| `question` | 1.06% | 1.10% | within the bar |
| `question-multiple` | 0.40% | 0.48% | within the bar |
| `question-answered` | 0.58% | 0.61% | within the bar |
| `question-narrow` | 0.86% | 0.90% | within the bar |
| `question-tell-me-more` | 1.08% | 0.84% | within the bar |
| `decision-card` | 0.97% | 1.04% | within the bar |
| `decision-card-other` | 1.00% | 1.07% | within the bar |
| `review-finding` | 1.31% | 1.36% | within the bar |
| `review-finding-narrow` | 2.88% | 2.94% | within the bar; over on Linux: 11 px mono glyph edges, no code fade, actions sized by label (Gaps) |
| `diff-review` | 2.37% | 2.51% | within the bar |
| `diff-review-split` | 2.11% | 2.23% | within the bar |
| `diff-review-statuses` | 1.29% | 1.47% | within the bar |
| `workflow-graph` | 0.35% | 1.67% | within the bar |
| `insight-carousel` | 0.45% | 0.47% | within the bar |
| `chat-thread` | 1.24% | 1.24% | within the bar |
| `chat-thread-empty` | 1.04% | 1.10% | within the bar |
| `chat-message` | 1.31% | 1.39% | within the bar |
| `markdown` | 1.37% | 1.37% | within the bar |
| `streamed-answer` | 3.96% | 3.70% | over: Chromium's line-box growth (2 device pixels) (Gaps) |
| `thought-trace` | 2.92% | 2.93% | within the bar |
| `tool-run` | 1.48% | 1.33% | within the bar |
| `permission-prompt` | 1.82% | 1.90% | within the bar |
| `agent-status` | 0.91% | 0.90% | within the bar |
| `context-meter` | 1.86% | 1.86% | within the bar |
| `token-usage` | 0.28% | 0.32% | within the bar |
| `plan-checklist` | 0.51% | 0.53% | within the bar |
| `checkbox` | 0.18% | 0.20% | within the bar |
| `radio-group` | 0.28% | 0.33% | within the bar |
| `slider` | 0.34% | 0.24% | within the bar |
| `search-field` | 0.11% | 0.09% | within the bar |
| `text-area` | 0.23% | 0.19% | within the bar |
| `number-field` | 0.40% | 0.39% | within the bar |
| `tag-input` | 2.86% | 1.70% | within the bar |
| `form-field` | 0.21% | 0.19% | within the bar |
| `file-drop` | 1.46% | 1.42% | within the bar |
| `parameter-panel` | 0.84% | 0.86% | within the bar |
| `link` | 0.84% | 0.92% | within the bar |
| `banner` | 2.66% | 2.66% | within the bar |
| `inline-alert` | 0.26% | 0.28% | within the bar |
| `error-card` | 0.67% | 0.57% | within the bar |
| `property-grid` | 0.81% | 0.84% | within the bar |
| `timeline` | 1.15% | 1.05% | within the bar |
| `status-dot` | 1.47% | 1.47% | within the bar |
| `data-grid` | 0.90% | 0.95% | within the bar |
| `resource-table` | 0.91% | 0.96% | within the bar |
| `kbd` | 0.86% | 0.89% | within the bar |
| `key` | 0.29% | 0.34% | within the bar |
| `spinner` | 0.26% | 0.26% | within the bar |
| `tooltip` | 0.36% | 0.49% | within the bar |
| `popover` | 0.38% | 0.45% | within the bar |
| `dialog` | 1.11% | 1.17% | within the bar |
| `menu` | 0.12% | 0.58% | within the bar |
| `command-palette` | 0.98% | 0.98% | within the bar |
| `command-palette-query` | 0.87% | 0.88% | within the bar |
| `model-picker` | 0.54% | 0.67% | within the bar |
| `select` | 0.05% | 0.03% | within the bar |
| `select-open` | 0.06% | 0.07% | within the bar |
| `split-button` | 1.23% | 1.31% | within the bar |
| `button-group` | 1.16% | 1.24% | within the bar |
| `combobox` | 0.05% | 0.03% | within the bar |
| `combobox-open` | 0.13% | 0.13% | within the bar |
| `inline-edit` | 0.03% | 0.05% | within the bar |
| `inline-suggestion` | 4.15% | 4.31% | over: the ghost lines' italic, Chromium's slanted upright glyphs against zgx's true italic (Gaps) |
| `shortcut-input` | 0.16% | 0.15% | within the bar |
| `color-swatch-picker` | 1.26% | 1.29% | within the bar |
| `pagination` | 0.36% | 0.37% | within the bar |
| `counter` | 0.64% | 0.67% | within the bar |
| `stack` | 1.19% | 1.23% | within the bar |
| `stack-gaps` | 0.26% | 0.26% | within the bar |
| `inline-justify` | 0.29% | 0.31% | within the bar |
| `inline-wrap` | 0.77% | 0.75% | within the bar |
| `inline-icons` | 0.07% | 0.10% | within the bar |
| `divider` | 1.31% | 0.77% | within the bar |
| `divider-label` | 0.92% | 0.21% | within the bar |
| `scroll-area` | 1.99% | 1.91% | within the bar |
| `scroll-area-log` | 1.26% | 1.29% | within the bar |
| `change-table` | 0.94% | 0.98% | within the bar |
| `change-table-changes` | 0.90% | 0.95% | within the bar |
| `filtered-table` | 0.74% | 0.77% | within the bar |
| `filtered-table-empty` | 0.51% | 0.51% | within the bar |
| `minimap` | 0.64% | 0.79% | within the bar |
| `agent-live-view` | 2.26% | 3.81% | over in light: the card's gradient ring edge and glyph edges (Gaps) |
| `agent-live-view-done` | 1.72% | 3.07% | over in light: as `agent-live-view` (Gaps) |
| `confirm-popover` | 1.07% | 1.19% | within the bar |
| `confirm-popover-accent` | 0.92% | 1.03% | within the bar |
| `hover-card` | 1.47% | 1.55% | within the bar |
| `selection-toolbar` | 1.47% | 1.30% | within the bar |
| `selection-toolbar-below` | 0.93% | 0.93% | within the bar |
| `context-tray` | 1.12% | 1.14% | within the bar |
| `context-tray-grid` | 1.11% | 1.14% | within the bar |
| `collapsible` | 0.51% | 0.52% | within the bar |
| `collapsible-variants` | 0.56% | 0.59% | within the bar |
| `loader` | 0.26% | 0.33% | within the bar: the busy labels' rest gradients are a layer shader |
| `skeleton` | 0.00% | 0.00% | exact: the sweep's rest pose, a fill shader |
| `a2ui-basic-catalog-all` | 0.62% | 0.61% | within the bar: date fields unpadded, HzButton label type (Gaps, A2UI) |
| `a2ui-contact-form` | 0.33% | 0.33% | within the bar |
| `a2ui-approval-card` | 1.74% | 1.78% | within the bar: the pending card's AI ring (Gaps, Agent) |
| `a2ui-run-summary` | 0.43% | 0.38% | within the bar |
| `a2ui-settings-form` | 0.35% | 0.37% | within the bar |
| `a2ui-diff-review` | 1.90% | 1.98% | within the bar |
| `a2ui-blueprint` | 1.12% | 1.03% | within the bar |
| `a2ui-question` | 0.99% | 1.02% | within the bar |
| `a2ui-review-finding` | 1.22% | 1.25% | within the bar |
| `openui-basic-catalog-all` | 0.62% | 0.61% | within the bar; the same as `a2ui-basic-catalog-all` (docs/OpenUI.md) |
| `openui-contact-form` | 8.75% | 9.01% | over: the web's OpenUI renderer draws `size: null` wells without height (Gaps) |
| `openui-approval-card` | 1.74% | 1.78% | within the bar |
| `openui-run-summary` | 1.44% | 1.55% | within the bar |
| `openui-settings-form` | 4.73% | 5.75% | over: as `openui-contact-form` (Gaps) |
| `openui-diff-review` | 2.65% | 2.79% | within the bar |
| `openui-blueprint` | 1.12% | 1.03% | within the bar |
| `openui-question` | 0.99% | 1.02% | within the bar |
| `openui-review-finding` | 1.22% | 1.25% | within the bar |
