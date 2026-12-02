# Changelog

## 0.1.0 — 2026-12-02

The first release: HorizonUI's 20 components for zgx at `b9e744d`, as a Luau library to vendor into an app's
`ui/horizon/`.

### Added

- `HzTheme` (Horizon's dark and light themes, desktop-scale tokens generated from horizon-ui) and `hzDepth` (the
  soft-depth materials: keycap, tray, well, groove, raised, sunken, card, popover, dialog).
- Controls: `HzButton`, `HzIconButton`, `HzSegmented`, `HzChip`, `HzTag`, `HzSwitch`, `HzField`.
- Structure: `HzListGroup` and `HzRow`, `HzCard`, `HzSectionLabel`, `HzLargeTitle`, `HzNavBar`, `HzTabBar`.
- Composite: `HzSheet`, `HzToast` (with a keyed stack), `HzComposer`, `HzActionBar`, `HzCodeBlock` (syntax colours
  and native diff lines; long lines scroll sideways).
- Horizon's icons, generated from horizon-ui's lucide-react.
- Inter and JetBrains Mono by default, or Geist with `HzTheme.setup { fonts = "geist" }`; the host loads the fonts.
- A gallery of every story in both themes, Luau behaviour tests, and a headless harness: rule tests (no design-lint
  finding, nothing running at rest, a reload that moves and fetches nothing, no typed-in colour or size) and
  screenshots scored against the web references (docs/Fidelity.md; what zgx draws differently in docs/Gaps.md).
- CI on macOS (Metal) and Linux (llvmpipe), and releases from tags.
