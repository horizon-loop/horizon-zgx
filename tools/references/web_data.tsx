/* Web data (ZgxWebData) web references: HzChangeTable, HzFilteredTable, HzMinimap, HzAgentLiveView and the layout
 * primitives HzStack/HzInline, HzDivider and HzScrollArea, each from the web component of the same name with the
 * specimens of horizon-ui's design previews (.design-sync/previews/*.tsx) that their zgx stories
 * (gallery/stories/{stack,divider,scroll_area,change_table,filtered_table,minimap,agent_live_view}.luau) show.
 * Listed in stories.tsx's STORIES. */
import * as HzW from "@horizonloop/ui";
import type { ReferenceStory } from "./stories";

/* ---- Layout: Stack, Inline, Divider, ScrollArea (previews Stack.tsx, Inline.tsx, Divider.tsx, ScrollArea.tsx) ---- */
const WD_CHIP = "bg-hz-inset rounded-hz-chip px-2 py-1 text-hz-sm text-hz-fg";
const WD_BOX = { boxShadow: "inset 0 0 0 1px var(--color-hz-line)" } as const;
const WD_FILES = [
  "billing/InvoiceService.kt", "billing/RateTable.kt", "billing/RateTableTest.kt", "billing/TaxRule.kt",
  "billing/Currency.kt", "billing/LineItem.kt", "billing/Discount.kt", "billing/InvoiceRepository.kt",
  "billing/PaymentGateway.kt", "billing/Refund.kt", "billing/Statement.kt", "billing/Ledger.kt",
  "billing/Proration.kt", "billing/Subscription.kt", "billing/Webhook.kt", "billing/Audit.kt",
];

/* ---- Data: ChangeTable, FilteredTable (previews ChangeTable.tsx, FilteredTable.tsx) ---- */
const WD_CONFIG: HzW.DiffRow[] = [
  { id: "1", field: "replicas", before: "2", after: "4", change: "modified" },
  { id: "2", field: "timeout", before: "30s", after: "45s", change: "modified" },
  { id: "3", field: "retry.backoff", before: "-", after: "exponential", change: "added" },
  { id: "4", field: "feature.legacyAuth", before: "true", after: "-", change: "removed" },
  { id: "5", field: "region", before: "eu-west", after: "eu-west", change: "unchanged" },
  { id: "6", field: "log.level", before: "info", after: "debug", change: "modified" },
];

type WdRun = { id: string; name: string; status: "passing" | "failing" | "running" | "flaky"; ms: number; owner: string; updated: string };
const WD_RUNS: WdRun[] = [
  { id: "r1", name: "InvoiceServiceTest", status: "passing", ms: 1240, owner: "Ada Lovelace", updated: "2 min ago" },
  { id: "r2", name: "PaymentGatewayTest", status: "failing", ms: 3870, owner: "Grace Hopper", updated: "4 min ago" },
  { id: "r3", name: "LedgerMigrationTest", status: "running", ms: 920, owner: "Alan Turing", updated: "just now" },
  { id: "r4", name: "AuthTokenRefreshTest", status: "passing", ms: 410, owner: "Edsger Dijkstra", updated: "11 min ago" },
  { id: "r5", name: "WebhookRetryTest", status: "flaky", ms: 2210, owner: "Barbara Liskov", updated: "18 min ago" },
  { id: "r6", name: "CurrencyRoundingTest", status: "passing", ms: 160, owner: "Donald Knuth", updated: "26 min ago" },
  { id: "r7", name: "RateTableTest", status: "failing", ms: 780, owner: "Grace Hopper", updated: "1 h ago" },
  { id: "r8", name: "ReportExportTest", status: "passing", ms: 5120, owner: "Ada Lovelace", updated: "1 h ago" },
];
const WD_TONE = { passing: "success", failing: "danger", running: "accent", flaky: "warning" } as const;
const wdMs = (ms: number) => (ms >= 1000 ? `${(ms / 1000).toFixed(2)} s` : `${ms} ms`);
const WD_COLUMNS: HzW.Column<WdRun>[] = [
  { key: "name", header: "Test", sortable: true, mono: true, minWidth: 180, accessor: (r) => r.name },
  { key: "status", header: "Status", sortable: true, width: 110, accessor: (r) => r.status, render: (r) => <HzW.Badge tone={WD_TONE[r.status]}>{r.status}</HzW.Badge> },
  { key: "ms", header: "Duration", sortable: true, align: "right", mono: true, width: 120, accessor: (r) => r.ms, render: (r) => wdMs(r.ms) },
  { key: "owner", header: "Owner", sortable: true, minWidth: 150, accessor: (r) => r.owner, render: (r) => (
    <span style={{ display: "flex", alignItems: "center", gap: 8, minWidth: 0 }}><HzW.Avatar name={r.owner} size={20} /><span className="truncate">{r.owner}</span></span>
  ) },
  { key: "updated", header: "Updated", width: 110, accessor: (r) => r.updated },
];

/* ---- Minimap (preview Minimap.tsx) ---- */
const WD_RATE_TABLE = `class RateTable(private val source: RateSource) {
    private val cache = ConcurrentHashMap<String, Rate>()

    fun lookup(currency: String): Rate? =
        cache[currency] ?: source.fetch(currency)?.also { cache[currency] = it }

    fun refresh(at: Instant) {
        cache.clear()
        source.all(at).forEach { cache[it.currency] = it }
    }

    fun factorFor(currency: String, date: LocalDate): Double {
        val rate = lookup(currency) ?: throw MissingRateException(currency)
        return rate.factorOn(date)
    }
}`;
const WD_PANEL = "flex overflow-hidden rounded-hz-tray bg-hz-surface shadow-hz-2";

/* ---- AgentLiveView (preview AgentLiveView.tsx; the web's demo content for Acting) ---- */
const WD_DONE_LOG = [
  { time: "10:42:07", text: "Opened Billing, then Plans" },
  { time: "10:42:19", text: "Selected the Pro plan row" },
  { time: "10:42:26", text: "Changed the seat limit to 25" },
  { time: "10:42:31", text: "Saved the draft" },
  { time: "10:42:40", text: "Published the plan change" },
];
/* The preview's Frame: the MockBrowser without its cursor. */
const WdFrame = ({ url }: { url: string }) => (
  <div className="flex h-full min-h-60 flex-col overflow-hidden rounded-hz-card bg-hz-surface shadow-hz-2 ring-1 ring-hz-line">
    <div className="hz-hairline-b flex h-8 shrink-0 items-center gap-2 bg-hz-hover-2 px-3">
      <span className="flex gap-1.5">{[0, 1, 2].map((i) => <span key={i} className="size-2.5 rounded-full bg-hz-line-strong" />)}</span>
      <span className="mx-auto flex h-5 w-3/5 items-center justify-center rounded-full bg-hz-well px-3 font-hz-mono text-hz-xs text-hz-fg-subtle shadow-hz-well">{url}</span>
    </div>
    <div className="flex flex-1 flex-col gap-3 p-4">
      <HzW.Skeleton width={150} height={14} />
      <div className="grid grid-cols-3 gap-3">{[0, 1, 2].map((i) => <HzW.Skeleton key={i} height={58} radius="card" />)}</div>
      <HzW.Skeleton lines={4} />
    </div>
  </div>
);
const wdNoop = () => {};

export const WEB_DATA: ReferenceStory[] = [
  {
    id: "stack", component: "HzStack, HzInline", w: 320, h: 126, bg: "surface",
    render: () => (
      <div style={{ padding: 16 }}>
        <HzW.Stack gap={3}>
          <HzW.Stack gap={1}>
            <span className="text-hz-md font-medium text-hz-fg">Build #1284</span>
            <span className="text-hz-xs text-hz-fg-subtle">Succeeded in 14s</span>
          </HzW.Stack>
          <HzW.Inline gap={2} justify="between">
            <span className="text-hz-sm text-hz-fg-muted">Branch</span>
            <span className="font-hz-mono text-hz-sm text-hz-fg">feature/rate-table</span>
          </HzW.Inline>
          <HzW.Inline gap={2} justify="between">
            <span className="text-hz-sm text-hz-fg-muted">Tests</span>
            <span className="font-hz-mono text-hz-sm text-hz-fg">42 passed</span>
          </HzW.Inline>
        </HzW.Stack>
      </div>
    ),
  },
  {
    id: "stack-gaps", component: "HzStack, HzInline", w: 379, h: 190, bg: "surface",
    render: () => (
      <div style={{ padding: 16 }}>
        <HzW.Inline gap={6} align="start">
          {([1, 3, 6] as const).map((g) => (
            <HzW.Stack key={g} gap={g}>
              <span className="font-hz-mono text-hz-xs text-hz-fg-subtle">gap {g}</span>
              <span className={WD_CHIP}>InvoiceService</span>
              <span className={WD_CHIP}>RateTable</span>
              <span className={WD_CHIP}>TaxRule</span>
            </HzW.Stack>
          ))}
        </HzW.Inline>
      </div>
    ),
  },
  {
    id: "inline-justify", component: "HzInline", w: 340, h: 216, bg: "canvas",
    render: () => (
      <div style={{ padding: 16 }}>
        <HzW.Stack gap={2}>
          {(["start", "center", "end", "between"] as const).map((j) => (
            <HzW.Inline key={j} gap={2} justify={j} className="bg-hz-surface rounded-hz-field p-2" style={WD_BOX}>
              <span className="font-hz-mono text-hz-xs text-hz-fg-subtle">{j}</span>
              <span className={WD_CHIP}>Run</span>
            </HzW.Inline>
          ))}
        </HzW.Stack>
      </div>
    ),
  },
  {
    id: "inline-wrap", component: "HzInline", w: 260, h: 120, bg: "surface",
    render: () => (
      <div style={{ padding: 16 }}>
        <HzW.Inline gap={2} wrap>
          {["billing", "invoices", "rate-table", "tax", "refactor", "tests", "api", "ledger"].map((t) => (
            <span key={t} className={WD_CHIP}>{t}</span>
          ))}
        </HzW.Inline>
      </div>
    ),
  },
  {
    id: "inline-icons", component: "HzInline", w: 340, h: 96, bg: "surface",
    render: () => (
      <div style={{ padding: 16 }}>
        <HzW.Stack gap={2}>
          <HzW.Inline gap={2} className="text-hz-sm text-hz-fg"><HzW.Icons.GitBranch size={14} /><span>feature/rate-table</span></HzW.Inline>
          <HzW.Inline gap={2} className="text-hz-sm text-hz-success"><HzW.Icons.Success size={14} /><span>42 tests passed</span></HzW.Inline>
          <HzW.Inline gap={2} className="text-hz-sm text-hz-fg-muted"><HzW.Icons.Clock size={14} /><span>Updated 2m ago</span></HzW.Inline>
        </HzW.Stack>
      </div>
    ),
  },
  {
    id: "divider", component: "HzDivider", w: 360, h: 120, bg: "surface",
    render: () => (
      <div style={{ padding: 16 }}>
        <HzW.Stack gap={4}>
          <HzW.Divider />
          <HzW.Divider variant="dashed" />
          <HzW.Divider label="Yesterday" />
          <HzW.Inline gap={3} className="h-6">
            <span className="text-hz-sm text-hz-fg-muted">Files</span>
            <HzW.Divider orientation="vertical" />
            <span className="text-hz-sm text-hz-fg-muted">Symbols</span>
          </HzW.Inline>
        </HzW.Stack>
      </div>
    ),
  },
  {
    id: "divider-label", component: "HzDivider", w: 360, h: 102, bg: "surface",
    render: () => (
      <div style={{ padding: 16 }}>
        <HzW.Stack gap={3}>
          <span className="text-hz-sm text-hz-fg-muted">Refactor RateTable lookup</span>
          <HzW.Divider label="Today" />
          <span className="text-hz-sm text-hz-fg-muted">Extract InvoiceService totals</span>
        </HzW.Stack>
      </div>
    ),
  },
  {
    id: "scroll-area", component: "HzScrollArea", w: 320, h: 194, bg: "surface",
    render: () => (
      <div style={{ padding: 16 }}>
        <HzW.ScrollArea className="rounded-hz-field bg-hz-inset" maxHeight={140}>
          <div className="p-3">
            {WD_FILES.map((f) => (
              <div key={f} className="flex items-center gap-2 py-0.5">
                <HzW.FileIcon kind="kotlin" size={14} />
                <span className="font-hz-mono text-hz-sm text-hz-fg-muted">{f}</span>
              </div>
            ))}
          </div>
        </HzW.ScrollArea>
        <div className="text-hz-xs text-hz-fg-subtle mt-2">16 files · maxHeight 140, scrollbar appears on hover</div>
      </div>
    ),
  },
  {
    id: "scroll-area-log", component: "HzScrollArea", w: 320, h: 152, bg: "surface",
    render: () => (
      <div style={{ padding: 16 }}>
        <HzW.ScrollArea className="rounded-hz-field bg-hz-panel" maxHeight={120}>
          <div className="p-3 font-hz-mono text-hz-xs text-hz-fg-muted">
            {Array.from({ length: 14 }, (_, i) => (
              <div key={i} className="py-0.5">
                <span className="text-hz-fg-subtle">12:04:{String(10 + i).padStart(2, "0")}</span> lookup tier {i + 1} <span className="text-hz-success">PASSED</span>
              </div>
            ))}
          </div>
        </HzW.ScrollArea>
      </div>
    ),
  },
  {
    id: "change-table", component: "HzChangeTable", w: 640, h: 222, bg: "canvas",
    render: () => <div style={{ padding: 16 }}><HzW.ChangeTable rows={WD_CONFIG} /></div>,
  },
  {
    id: "change-table-changes", component: "HzChangeTable", w: 640, h: 196, bg: "canvas",
    render: () => <div style={{ padding: 16 }}><HzW.ChangeTable rows={WD_CONFIG} showUnchanged={false} /></div>,
  },
  {
    id: "filtered-table", component: "HzFilteredTable", w: 734, h: 172, bg: "canvas",
    render: () => (
      <div style={{ padding: 16 }}>
        <HzW.FilteredTable columns={WD_COLUMNS} rows={WD_RUNS} defaultFilters={[{ id: "f1", field: "status", op: "is", value: "failing" }]} />
      </div>
    ),
  },
  {
    id: "filtered-table-empty", component: "HzFilteredTable", w: 734, h: 264, bg: "canvas",
    render: () => (
      <div style={{ padding: 16 }}>
        <HzW.FilteredTable columns={WD_COLUMNS} rows={WD_RUNS} defaultFilters={[
          { id: "a", field: "status", op: "is", value: "passing" },
          { id: "b", field: "owner", op: "contains", value: "Liskov" },
        ]} />
      </div>
    ),
  },
  {
    id: "minimap", component: "HzMinimap", w: 381, h: 172, bg: "canvas",
    render: () => (
      <div style={{ display: "flex", gap: 24, padding: 16, paddingBottom: 24, alignItems: "flex-start" }}>
        <div className="flex flex-col gap-2"><span className="text-hz-xs text-hz-fg-subtle">Top (lines 1-12)</span><div className={WD_PANEL} style={{ height: 110 }}><HzW.Minimap /></div></div>
        <div className="flex flex-col gap-2"><span className="text-hz-xs text-hz-fg-subtle">Middle (lines 7-14)</span><div className={WD_PANEL} style={{ height: 110 }}><HzW.Minimap viewport={{ from: 7, to: 14 }} /></div></div>
        <div className="flex flex-col gap-2"><span className="text-hz-xs text-hz-fg-subtle">RateTable.kt (lines 4-10)</span><div className={WD_PANEL} style={{ height: 110 }}><HzW.Minimap lines={HzW.highlight(WD_RATE_TABLE, "kotlin")} viewport={{ from: 4, to: 10 }} /></div></div>
      </div>
    ),
  },
  {
    id: "agent-live-view", component: "HzAgentLiveView", w: 760, h: 442, bg: "canvas",
    // (No content props: the web's demo, its MockBrowser with the cursor at rest under reduced motion.)
    render: () => <div style={{ padding: 16 }}><HzW.AgentLiveView onPause={wdNoop} onStop={wdNoop} onTakeOver={wdNoop} /></div>,
  },
  {
    id: "agent-live-view-done", component: "HzAgentLiveView", w: 760, h: 442, bg: "canvas",
    render: () => (
      <div style={{ padding: 16 }}>
        <HzW.AgentLiveView agentName="Apollo" state="done" task="Updated the billing dashboard" progress={100} log={WD_DONE_LOG} frame={<WdFrame url="billing.example.test/plans" />} onTakeOver={wdNoop} />
      </div>
    ),
  },
];
