/* Feedback/Data (ZgxFeedbackData) web references: HzBanner, HzInlineAlert, HzErrorCard, HzPropertyGrid, HzTimeline,
 * HzStatusDot, HzDataGrid, HzResourceTable, each from the web component of the same name with the data its zgx story
 * (gallery/stories/feedback_data.luau) shows. Listed in stories.tsx's STORIES. */
import * as HzFD from "@horizonloop/ui";
import type { ReferenceStory } from "./stories";

const FD_STACK = [
  "InvoiceService.kt:42 — cannot find RateTable",
  "    at com.example.billing.InvoiceService.price(InvoiceService.kt:42)",
  "    at com.example.billing.InvoiceService.total(InvoiceService.kt:31)",
  "    at com.example.billing.CheckoutController.submit(CheckoutController.kt:88)",
  "    at com.example.http.Router.dispatch(Router.kt:57)",
  "    at com.example.http.Server.handle(Server.kt:120)",
].join("\n");

type FdRun = { id: string; name: string; status: "passing" | "failing" | "running" | "flaky"; ms: number; owner: string; updated: string };
const FD_RUNS: FdRun[] = [
  { id: "r1", name: "InvoiceServiceTest", status: "passing", ms: 1240, owner: "Ada Lovelace", updated: "2 min ago" },
  { id: "r2", name: "PaymentGatewayTest", status: "failing", ms: 3870, owner: "Grace Hopper", updated: "4 min ago" },
  { id: "r3", name: "LedgerMigrationTest", status: "running", ms: 920, owner: "Alan Turing", updated: "just now" },
  { id: "r4", name: "AuthTokenRefreshTest", status: "passing", ms: 410, owner: "Edsger Dijkstra", updated: "11 min ago" },
  { id: "r5", name: "WebhookRetryTest", status: "flaky", ms: 2210, owner: "Barbara Liskov", updated: "18 min ago" },
  { id: "r6", name: "CurrencyRoundingTest", status: "passing", ms: 160, owner: "Donald Knuth", updated: "26 min ago" },
];
const FD_TONE = { passing: "success", failing: "danger", running: "accent", flaky: "warning" } as const;
const fdDuration = (ms: number) => (ms < 1000 ? `${Math.round(ms)}ms` : `${(ms / 1000).toFixed(1)}s`);
const FD_COLUMNS: HzFD.Column<FdRun>[] = [
  { key: "name", header: "Test", sortable: true, mono: true, minWidth: 180, accessor: (r) => r.name },
  { key: "status", header: "Status", sortable: true, width: 110, accessor: (r) => r.status, render: (r) => <HzFD.Badge tone={FD_TONE[r.status]}>{r.status}</HzFD.Badge> },
  { key: "ms", header: "Duration", sortable: true, align: "right", mono: true, width: 120, accessor: (r) => r.ms, render: (r) => fdDuration(r.ms) },
  { key: "owner", header: "Owner", sortable: true, minWidth: 150, accessor: (r) => r.owner, render: (r) => (
    <span className="flex min-w-0 items-center gap-2"><HzFD.Avatar name={r.owner} size={20} /><span className="truncate">{r.owner}</span></span>
  ) },
  { key: "updated", header: "Updated", width: 110, accessor: (r) => r.updated },
];

export const FEEDBACK_DATA: ReferenceStory[] = [
  {
    id: "banner", component: "HzBanner", w: 640, h: 224, bg: "canvas",
    render: () => (
      <div className="flex flex-col gap-2 p-4">
        <HzFD.Banner tone="info" title="Sync paused">Updating project dependencies.</HzFD.Banner>
        <HzFD.Banner tone="warning" action={<HzFD.Button size="sm">Upgrade</HzFD.Button>}>Your trial ends in 3 days.</HzFD.Banner>
        <HzFD.Banner tone="danger" title="Deploy failed">3 regions rolled back.</HzFD.Banner>
        <HzFD.Banner tone="ai" title="Agent working">Indexing 214 modules.</HzFD.Banner>
      </div>
    ),
  },
  {
    id: "inline-alert", component: "HzInlineAlert", w: 480, h: 222, bg: "surface",
    render: () => (
      <div className="flex flex-col gap-3 p-4">
        <HzFD.InlineAlert tone="warning" title="Unsaved changes">3 files have changes that aren't committed.</HzFD.InlineAlert>
        <HzFD.InlineAlert tone="danger" title="Request failed">The gateway timed out after 30 s.</HzFD.InlineAlert>
        <HzFD.InlineAlert tone="info">Builds on main run the full test suite.</HzFD.InlineAlert>
      </div>
    ),
  },
  {
    id: "error-card", component: "HzErrorCard", w: 560, h: 314, bg: "canvas",
    render: () => <div className="p-4"><HzFD.ErrorCard title="Build failed" message="Cannot find RateTable" stack={FD_STACK} defaultOpen /></div>,
  },
  {
    id: "property-grid", component: "HzPropertyGrid", w: 400, h: 240, bg: "surface",
    render: () => (
      <div className="p-4">
        <HzFD.PropertyGrid collapsibleGroups rows={[
          { key: "Name", value: "billing-service", group: "General", editable: true },
          { key: "Type", value: "Web service", group: "General" },
          { key: "Visibility", value: "Internal", group: "General" },
          { key: "Heap", value: "2.4 GB", mono: true, group: "Runtime" },
          { key: "Threads", value: "128", mono: true, group: "Runtime" },
          { key: "GC", value: "Concurrent", group: "Runtime" },
        ]} />
      </div>
    ),
  },
  {
    id: "timeline", component: "HzTimeline", w: 400, h: 292, bg: "surface",
    render: () => (
      <div className="p-4">
        <HzFD.Timeline items={[
          { id: "checkout", title: "Checkout", time: "12:01:04", description: "Cloned main at 9f3c2a1", status: "done" },
          { id: "build", title: "Build", time: "12:01:19", description: "Compiled 214 modules", status: "done" },
          { id: "test", title: "Test", time: "12:02:41", description: "1,284 tests passed", status: "done" },
          { id: "deploy", title: "Deploy", time: "12:03:05", description: "Rolling out to 3 of 8 regions", status: "active" },
          { id: "smoke", title: "Smoke test", description: "Waiting for deploy", status: "pending" },
        ]} />
      </div>
    ),
  },
  {
    id: "status-dot", component: "HzStatusDot", w: 560, h: 48, bg: "surface",
    render: () => (
      <div className="flex items-center gap-4 p-4">
        {(["idle", "running", "success", "warning", "error", "ai", "syncing"] as const).map((s) => <HzFD.StatusDot key={s} status={s} label={s} />)}
      </div>
    ),
  },
  {
    id: "data-grid", component: "HzDataGrid", w: 720, h: 282, bg: "canvas",
    render: () => (
      <div className="p-4">
        <HzFD.DataGrid<FdRun> aria-label="Test runs" columns={FD_COLUMNS} rows={FD_RUNS} selectable defaultSelected={["r2", "r5"]} defaultSort={{ key: "name", dir: "asc" }} />
      </div>
    ),
  },
  {
    id: "resource-table", component: "HzResourceTable", w: 640, h: 248, bg: "canvas",
    // (No props: the web's demo resources, the zgx story's rows.)
    render: () => <div className="p-4"><HzFD.ResourceTable /></div>,
  },
];
