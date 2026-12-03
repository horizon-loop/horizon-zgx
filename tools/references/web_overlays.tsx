/* Web overlays (ZgxWebOverlays) web references: HzConfirmPopover, HzHoverCard, HzSelectionToolbar, HzContextTray,
 * HzCollapsible, HzLoader, HzSkeleton, each the specimen its zgx story (gallery/stories/<module>.luau) shows. The
 * confirm popover's and hover card's panels are composed from the components' own content classes
 * (ConfirmPopover.tsx, HoverCard.tsx SURFACE and its demo), as the popover story's are, since their Radix content
 * only renders anchored to a trigger; the rest are the web components themselves. Listed in stories.tsx's STORIES. */
import type { JSX } from "react";
import * as HzW from "@horizonloop/ui";
import type { ReferenceStory } from "./stories";

/* ConfirmPopover.tsx's content: `w-[280px] p-3` on the overlay surface, title, description, Cancel and confirm. */
function ConfirmPanel(p: { title: string; description?: string; confirm: string; tone: "danger" | "accent" }) {
  return (
    <div className="w-[280px] rounded-hz-card bg-hz-overlay p-3 text-hz-fg shadow-hz-3">
      <div className="text-hz-md font-medium">{p.title}</div>
      {p.description && <div className="mt-1 text-hz-sm text-hz-fg-muted">{p.description}</div>}
      <div className="mt-3 flex justify-end gap-2">
        <HzW.Button variant="ghost" size="sm">Cancel</HzW.Button>
        <HzW.Button variant={p.tone} size="sm">{p.confirm}</HzW.Button>
      </div>
    </div>
  );
}

/* HoverCard.tsx's demo content and its stats. */
const WO_STATS = [["Uptime", "99.98%"], ["Latency", "42 ms"], ["Deploys", "18"]] as const;

/* SelectionToolbar.tsx DEFAULT_ACTIONS (not exported). */
const WO_ACTIONS: HzW.SelectionToolbarAction[] = [
  { id: "ask", label: "Ask", ai: true },
  { id: "explain", label: "Explain", ai: true },
  { id: "refactor", label: "Refactor", ai: true },
  { id: "add-to-chat", label: "Add to chat" },
  { id: "copy", label: "Copy" },
];

/* ai/fixtures.ts DEMO_CONTEXT. */
const WO_CONTEXT: HzW.ContextItem[] = [
  { id: "c1", kind: "file", label: "RateTable.kt", detail: "billing/", tokens: 1200, fileKind: "kotlin", pinned: true },
  { id: "c2", kind: "selection", label: "InvoiceService.kt:41-52", detail: "12 lines", tokens: 340, fileKind: "kotlin" },
  { id: "c3", kind: "symbol", label: "RateTable.lookup", detail: "function", tokens: 90 },
  { id: "c4", kind: "url", label: "Rate table notes", detail: "docs.example.com", tokens: 2100 },
  { id: "c5", kind: "terminal", label: "Last test run", detail: "InvoiceServiceTest, 1 failed", tokens: 620 },
];

const WO_NOOP = () => {};

export const WEB_OVERLAYS: ReferenceStory[] = [
  {
    id: "confirm-popover", component: "HzConfirmPopover", w: 320, h: 150, bg: "surface",
    render: () => (
      <div className="flex flex-col items-start p-5">
        <ConfirmPanel title="Delete branch feature/rate-table?" description="This can't be undone." confirm="Delete" tone="danger" />
      </div>
    ),
  },
  {
    id: "confirm-popover-accent", component: "HzConfirmPopover", w: 320, h: 120, bg: "surface",
    render: () => (
      <div className="flex flex-col items-start p-5">
        <ConfirmPanel title="Publish release 2.4.0?" confirm="Publish" tone="accent" />
      </div>
    ),
  },
  {
    /* HoverCard.tsx: the card `side="bottom" align="start" sideOffset={8}` under its trigger, `w-[300px] p-4`. */
    id: "hover-card", component: "HzHoverCard", w: 360, h: 230, bg: "surface",
    render: (): JSX.Element => (
      <div className="flex flex-col items-start gap-2 p-5">
        <HzW.ResourceChip name="payments-service" onClick={WO_NOOP} />
        <div className="w-[300px] rounded-hz-card bg-hz-overlay p-4 text-hz-fg shadow-hz-3">
          <div className="flex flex-col gap-3">
            <div>
              <div className="text-hz-md font-semibold">payments-service</div>
              <div className="mt-0.5 text-hz-md text-hz-fg-muted">Handles invoices, refunds and ledger sync.</div>
            </div>
            <div className="grid grid-cols-3 gap-2">
              {WO_STATS.map(([label, value]) => (
                <div key={label} className="flex flex-col gap-0.5">
                  <span className="text-hz-xs text-hz-fg-subtle">{label}</span>
                  <span className="text-hz-md font-medium hz-tabular">{value}</span>
                </div>
              ))}
            </div>
          </div>
        </div>
      </div>
    ),
  },
  {
    /* (A flex column around it, as the zgx story's: in a block the inline-flex root would sit on a line box.) */
    id: "selection-toolbar", component: "HzSelectionToolbar", w: 600, h: 120, bg: "canvas",
    render: () => (
      <div className="flex flex-col items-start p-5">
        <HzW.SelectionToolbar text="rates.lookup(currency)" actions={WO_ACTIONS} />
      </div>
    ),
  },
  {
    id: "selection-toolbar-below", component: "HzSelectionToolbar", w: 520, h: 120, bg: "canvas",
    render: () => (
      <div className="flex flex-col items-start p-5">
        <HzW.SelectionToolbar
          text="invoice.currency"
          anchor="below"
          actions={[
            { id: "ask", label: "Ask", ai: true, shortcut: "⌘L" },
            { id: "edit", label: "Edit", ai: true, shortcut: "⌘K" },
            { id: "copy", label: "Copy", shortcut: "⌘C" },
          ]}
        />
      </div>
    ),
  },
  {
    id: "context-tray", component: "HzContextTray", w: 680, h: 110, bg: "canvas",
    render: () => (
      <div className="p-5">
        <HzW.ContextTray items={WO_CONTEXT.slice(0, 3)} />
      </div>
    ),
  },
  {
    id: "context-tray-grid", component: "HzContextTray", w: 680, h: 180, bg: "canvas",
    render: () => (
      <div className="p-5">
        <HzW.ContextTray items={WO_CONTEXT} layout="grid" />
      </div>
    ),
  },
  {
    /* Collapsible.tsx's demo, open. */
    id: "collapsible", component: "HzCollapsible", w: 360, h: 110, bg: "surface",
    render: () => (
      <div className="p-5">
        <HzW.Collapsible title="Advanced options" defaultOpen>
          <p className="px-2 py-1 text-hz-base text-hz-fg-muted">Timeout 30 s · Retries 3 · Verbose logging off</p>
        </HzW.Collapsible>
      </div>
    ),
  },
  {
    id: "collapsible-variants", component: "HzCollapsible", w: 360, h: 150, bg: "surface",
    render: () => (
      <div className="flex flex-col gap-3 p-5">
        <HzW.Collapsible title="Workspace settings" meta="4 settings"><p>Hidden</p></HzW.Collapsible>
        <HzW.Collapsible title="Request headers" variant="caps"><p>Hidden</p></HzW.Collapsible>
        <HzW.Collapsible title="Show stack trace" variant="link"><p>Hidden</p></HzW.Collapsible>
      </div>
    ),
  },
  {
    /* Shot with reduced motion: bars and dots at full, nothing turned, the labels' sweeps at rest. */
    id: "loader", component: "HzLoader", w: 260, h: 150, bg: "surface",
    render: () => (
      <div className="flex flex-col items-start gap-3 p-5">
        <HzW.Loader label="Loading workspace" />
        <HzW.Loader variant="dots" label="Indexing files" />
        <HzW.Loader variant="orbit" tone="ai" label="Connecting" />
        <HzW.Loader variant="arc" tone="ai" label="Thinking" />
      </div>
    ),
  },
  {
    id: "skeleton", component: "HzSkeleton", w: 320, h: 140, bg: "surface",
    render: () => (
      <div className="flex flex-col gap-4 p-5">
        <div className="flex items-center gap-3">
          <HzW.Skeleton width={32} height={32} radius="full" />
          <div className="flex-1"><HzW.Skeleton lines={2} width="70%" /></div>
        </div>
        <HzW.Skeleton />
      </div>
    ),
  },
];
