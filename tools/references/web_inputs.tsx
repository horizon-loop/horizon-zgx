/* Web inputs (ZgxWebInputs) web references: HzCombobox, HzInlineEdit, HzInlineSuggestion, HzShortcutInput,
 * HzColorSwatchPicker, HzPagination, HzCounter, each from the web component of the same name with the data its zgx story
 * (gallery/stories/<module>.luau) shows. The open combobox is the web component opened in place (its Radix content
 * portalled, as overlays.tsx's select-open). Listed in stories.tsx's STORIES. */
import type { JSX } from "react";
import * as HzW from "@horizonloop/ui";
import type { ReferenceStory } from "./stories";

/* Combobox.tsx DEFAULT_OPTIONS: branches with the GitBranch icon. */
const branches = (names: string[]) => names.map((b) => ({ value: b, label: b, icon: <HzW.Icons.GitBranch /> }));
const BRANCHES = branches(["main", "develop", "feature/rate-table", "feature/apollo-panel", "fix/null-checkout",
  "release/2.4", "hotfix/login-timeout", "chore/bump-deps"]);
const FEW_BRANCHES = branches(["main", "develop", "feature/rate-table", "feature/apollo-panel", "release/2.4"]);

function Column(p: { children: JSX.Element[] | JSX.Element; gap?: string }) {
  return <div className={`flex flex-col items-start ${p.gap ?? "gap-3"} p-5`}>{p.children}</div>;
}

export const WEB_INPUTS: ReferenceStory[] = [
  {
    id: "combobox", component: "HzCombobox", w: 520, h: 74, bg: "surface",
    render: () => (
      <div className="flex gap-3 p-5">
        <div className="w-[220px]"><HzW.Combobox options={BRANCHES} placeholder="Checkout branch…" /></div>
        <div className="w-[220px]"><HzW.Combobox options={BRANCHES} defaultValue="develop" placeholder="Checkout branch…" /></div>
      </div>
    ),
  },
  {
    id: "combobox-open", component: "HzCombobox", w: 300, h: 276, bg: "surface",
    render: () => (
      /* The page's theme, for HorizonProvider: a Portal re-wraps what it portals in the provider's theme. */
      <HzW.HorizonProvider theme={document.documentElement.getAttribute("data-hz-theme") === "dark" ? "dark" : "light"}
        className="flex flex-col bg-transparent p-5">
        <div className="w-[260px]"><HzW.Combobox options={FEW_BRANCHES} defaultValue="feature/rate-table" defaultOpen /></div>
      </HzW.HorizonProvider>
    ),
  },
  {
    id: "inline-edit", component: "HzInlineEdit", w: 360, h: 180, bg: "surface",
    render: () => (
      <Column>
        <HzW.InlineEdit defaultValue="feature/rate-table" />
        <HzW.InlineEdit defaultValue="" />
        <HzW.InlineEdit defaultValue="" placeholder="Add a description" />
        <HzW.InlineEdit defaultValue="release/2.4" disabled />
      </Column>
    ),
  },
  /* The web component's own demo content (ai/fixtures.ts DEMO_INLINE_BEFORE, DEMO_INLINE_SUGGESTION), second of three. */
  {
    id: "inline-suggestion", component: "HzInlineSuggestion", w: 560, h: 212, bg: "surface",
    render: () => <div className="p-4"><HzW.InlineSuggestion index={2} total={3} /></div>,
  },
  {
    id: "shortcut-input", component: "HzShortcutInput", w: 360, h: 166, bg: "surface",
    render: () => (
      <Column>
        <HzW.ShortcutInput defaultValue={["⌘", "⇧", "P"]} />
        <HzW.ShortcutInput defaultValue={[]} />
        <HzW.ShortcutInput defaultValue={["⌘", "K"]} disabled />
      </Column>
    ),
  },
  {
    id: "color-swatch-picker", component: "HzColorSwatchPicker", w: 300, h: 96, bg: "surface",
    render: () => (
      <Column gap="gap-4">
        <HzW.ColorSwatchPicker defaultValue="cat-3" aria-label="Label colour" />
        <HzW.ColorSwatchPicker defaultValue="cat-1" aria-label="Locked colour" disabled />
      </Column>
    ),
  },
  {
    id: "pagination", component: "HzPagination", w: 420, h: 154, bg: "surface",
    /* (Its IconButtons' tooltips need the provider's TooltipProvider.) */
    render: () => (
      <HzW.HorizonProvider theme={document.documentElement.getAttribute("data-hz-theme") === "dark" ? "dark" : "light"}
        className="flex flex-col items-start gap-3 bg-transparent p-5">
        <HzW.Pagination defaultPage={3} pageCount={12} />
        <HzW.Pagination defaultPage={6} pageCount={12} />
        <HzW.Pagination defaultPage={2} pageCount={5} />
      </HzW.HorizonProvider>
    ),
  },
  {
    id: "counter", component: "HzCounter", w: 300, h: 56, bg: "surface",
    render: () => (
      <div className="flex items-center gap-2 p-5">
        <HzW.Counter count={3} />
        <HzW.Counter count={12} tone="accent" />
        <HzW.Counter count={7} tone="danger" />
        <HzW.Counter count={120} />
        <HzW.Counter count={1000} max={999} tone="danger" />
      </div>
    ),
  },
];
