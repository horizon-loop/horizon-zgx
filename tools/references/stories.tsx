/* The web references: for each gallery story (gallery/stories/*.luau), the same specimen built from horizon-ui's own
 * components and utilities, at the same CSS size, on the same background colour. `bg` is the colour token's name
 * without its prefix (`surface` is --color-hz-surface, `$horizon.color.surface` in zgx).
 *
 * Components come from the web library's sources (`@horizonloop/ui`); utility classes used here are compiled with the
 * library's stylesheet (render-references.mjs adds this folder to Tailwind's sources). */
import type { JSX } from "react";
import { Groove, Tray } from "@horizonloop/ui";

export interface ReferenceStory {
  /** The gallery story's id: reference files are docs/reference/<id>-<theme>.png. */
  id: string;
  /** The component(s) it is the target for (CONTRACT.md names). */
  component: string;
  /** CSS size of the box (the gallery story's w and h in points). */
  w: number;
  h: number;
  /** The background colour token behind it. */
  bg: string;
  render: () => JSX.Element;
}

/* ---- Structure (HzListGroup/HzRow, HzCard, HzSectionLabel, HzLargeTitle, HzNavBar, HzTabBar) ---- */
import * as HzS from "@horizonloop/ui";

/* HzRow's web stand-in: horizon-ui has no list group (closest TrackList), so a row is built from utilities at
 * desktop scale: min-h-hz-list-row, pl-3, a control-size lead tile in the tone's tint, the text column carrying the
 * hairline (hz-hairline-t) on every row after the first. */
function StructureRow(p: { title: string; subtitle?: string; lead?: JSX.Element; tint?: string; chevron?: boolean;
  trailing?: string; first?: boolean }) {
  return (
    <div className="flex min-h-hz-list-row items-center gap-3 pl-3">
      {p.lead && (
        <span className={`grid size-hz-control-md shrink-0 place-items-center rounded-hz-control ${p.tint}`}>{p.lead}</span>
      )}
      <div className={`flex min-w-0 flex-1 items-center gap-3 self-stretch py-2 pr-3 ${p.first ? "" : "hz-hairline-t"}`}>
        <div className="min-w-0 flex-1">
          <div className="truncate text-hz-base font-medium text-hz-fg">{p.title}</div>
          {p.subtitle && <div className="truncate text-hz-sm text-hz-fg-muted">{p.subtitle}</div>}
        </div>
        {p.trailing && <span className="shrink-0 text-hz-base text-hz-fg-muted">{p.trailing}</span>}
        {p.chevron && <HzS.Icons.ChevronRight className="shrink-0 text-hz-fg-muted" />}
      </div>
    </div>
  );
}

/* HzNavBar's stand-in (no web counterpart; closest TitleBar): IconButtons and text utilities, h-hz-key, px-2, gap-1. */
function StructureNavBar(p: { title: string; subtitle?: string; action?: boolean }) {
  return (
    <div className="flex h-hz-key items-center gap-1 px-2">
      <HzS.IconButton icon={<HzS.Icons.ChevronLeft />} label="Back" tooltip={false} />
      <div className="flex min-w-0 flex-1 basis-0 flex-col items-center justify-center">
        <div className={`truncate font-semibold text-hz-fg ${p.subtitle ? "text-hz-base" : "text-hz-md"}`}>{p.title}</div>
        {p.subtitle && <div className="truncate text-hz-xs text-hz-fg-muted">{p.subtitle}</div>}
      </div>
      {p.action && <HzS.IconButton icon={<HzS.Icons.MoreHorizontal />} label="More" tooltip={false} />}
    </div>
  );
}

/* HzTabBar's stand-in (no web counterpart; closest Tabs pill): a pill Tray, padding sm, gap-1; the selected tab an
 * hz-key pill; a danger badge hanging 2px right of the tab's centre, its bottom on the centre line. */
function StructureTab(p: { title: string; icon: JSX.Element; on?: boolean; badge?: string }) {
  return (
    <div className={`relative flex h-hz-key min-w-0 flex-1 basis-0 flex-col items-center justify-center gap-0.5 rounded-full ${p.on ? "hz-key text-hz-fg" : "text-hz-fg-muted"}`}>
      {p.icon}
      <span className="truncate text-hz-xs font-medium">{p.title}</span>
      {p.badge && (
        <span className="absolute top-1/2 left-1/2">
          <span className="absolute bottom-0 left-0.5 flex h-4 min-w-4 items-center justify-center rounded-full bg-hz-danger px-1 text-hz-xs font-semibold text-hz-on-fill">{p.badge}</span>
        </span>
      )}
    </div>
  );
}

const STRUCTURE: ReferenceStory[] = [
  {
    id: "list-group",
    component: "HzListGroup",
    w: 400,
    h: 162,
    bg: "canvas",
    render: () => (
      <div className="p-5">
        <div className="flex flex-col overflow-hidden rounded-hz-card bg-hz-surface shadow-hz-1">
          <StructureRow first title="Inbox" subtitle="12 unread conversations" lead={<HzS.Icons.Inbox />}
            tint="bg-hz-accent-tint text-hz-accent-fg" chevron />
          <StructureRow title="Settings" lead={<HzS.Icons.Settings />} tint="bg-hz-hover text-hz-fg" chevron />
          <StructureRow title="Version" trailing="1.4.2" />
        </div>
      </div>
    ),
  },
  {
    id: "card-elevations",
    component: "HzCard",
    w: 640,
    h: 124,
    bg: "canvas",
    render: () => (
      <div className="flex items-start gap-4 p-6">
        {(["flat", "card", "raised", "popover"] as const).map((name, i) => (
          <div key={name} className="w-[136px]">
            <HzS.Card elevation={i as 0 | 1 | 2 | 3} title="Build #1284" description={name} />
          </div>
        ))}
      </div>
    ),
  },
  {
    id: "card-footer",
    component: "HzCard",
    w: 400,
    h: 200,
    bg: "canvas",
    render: () => (
      <div className="p-6">
        <HzS.Card title="Build #1284" description="main · 2m 14s" footer="Deployed to production">
          <p className="text-hz-md text-hz-fg-muted">All 42 checks passed. Ready to deploy.</p>
        </HzS.Card>
      </div>
    ),
  },
  {
    // No web counterpart: the playground's specimen labels (hz-caps text-hz-xs text-hz-fg-muted), px-1 pt-6 pb-2.
    id: "section-label",
    component: "HzSectionLabel",
    w: 360,
    h: 96,
    bg: "surface",
    render: () => (
      <div className="px-5">
        <div className="hz-caps truncate px-1 pt-6 pb-2 text-hz-xs text-hz-fg-muted">Recent projects</div>
        <div className="px-1 text-hz-base text-hz-fg">Horizon Desktop</div>
      </div>
    ),
  },
  {
    // No web counterpart: text-hz-2xl font-semibold tracking-tight over text-hz-md text-hz-fg-muted, gap-1.
    id: "large-title",
    component: "HzLargeTitle",
    w: 400,
    h: 104,
    bg: "surface",
    render: () => (
      <div className="flex flex-col gap-1 p-6">
        <div className="text-hz-2xl font-semibold tracking-tight text-hz-fg">Projects</div>
        <div className="text-hz-md text-hz-fg-muted">4 running · 12 this week</div>
      </div>
    ),
  },
  {
    id: "nav-bar",
    component: "HzNavBar",
    w: 400,
    h: 112,
    bg: "surface",
    render: () => (
      <div className="flex flex-col gap-2 py-2">
        <StructureNavBar title="Settings" action />
        <StructureNavBar title="horizon-zgx" subtitle="main · 3 changes" />
      </div>
    ),
  },
  {
    id: "tab-bar",
    component: "HzTabBar",
    w: 400,
    h: 92,
    bg: "surface",
    render: () => (
      <div className="p-5">
        <HzS.Tray padding="sm" radius="full" className="flex w-full gap-1">
          <StructureTab title="Home" icon={<HzS.Icons.Inbox />} />
          <StructureTab title="Agents" icon={<HzS.Icons.Bot />} on />
          <StructureTab title="Activity" icon={<HzS.Icons.Profiler />} badge="3" />
          <StructureTab title="Settings" icon={<HzS.Icons.Settings />} />
        </HzS.Tray>
      </div>
    ),
  },
];
/* ---- end Structure ---- */

/* ---- Controls (HzButton, HzIconButton, HzSegmented, HzChip, HzTag, HzSwitch, HzField) ---- */
import * as HzC from "@horizonloop/ui";

const CONTROL_ROW = "flex items-center gap-2 p-5";
const SEGMENTS = [
  { value: "code", label: "Code" },
  { value: "split", label: "Split" },
  { value: "preview", label: "Preview" },
];

/* HzChip's stand-in (horizon-ui has no chip; closest ToggleButton): CONTRACT's recipe, hz-key on and bg-hz-hover
 * off, rounded-full, h-hz-control-md, px-3, gap-1.5; the count in mono 600 sm in the danger ink. */
function ControlChip(p: { title: string; on?: boolean; count?: string }) {
  return (
    <span className={`inline-flex h-hz-control-md shrink-0 items-center gap-1.5 rounded-full px-3 text-hz-base font-medium text-hz-fg ${p.on ? "hz-key" : "bg-hz-hover"}`}>
      {p.title}
      {p.count && <span className="font-hz-mono text-hz-sm font-semibold text-hz-danger-fg">{p.count}</span>}
    </span>
  );
}

/* HzTag: Badge soft md. Two tones differ from the web Badge's by CONTRACT (native inks): neutral is bg-hz-hover with
 * fg, ai's ink is ai-text-2. The dot (no web counterpart) is a 6px pill in the ink. */
function ControlTag(p: { text: string; tone: "neutral" | "success" | "danger" | "warning" | "accent" | "ai" | "info"; dot?: boolean; className?: string }) {
  return (
    <HzC.Badge tone={p.tone} className={p.className}>
      {p.dot && <span className="size-1.5 shrink-0 rounded-full bg-current" />}
      {p.text}
    </HzC.Badge>
  );
}

const CONTROLS: ReferenceStory[] = [
  {
    id: "button-variants",
    component: "HzButton",
    w: 680,
    h: 70,
    bg: "surface",
    render: () => (
      <div className={CONTROL_ROW}>
        <HzC.Button variant="primary">Primary</HzC.Button>
        <HzC.Button variant="accent">Accent</HzC.Button>
        <HzC.Button>Secondary</HzC.Button>
        <HzC.Button variant="soft">Soft</HzC.Button>
        <HzC.Button variant="ghost">Ghost</HzC.Button>
        <HzC.Button variant="danger">Danger</HzC.Button>
        <HzC.Button variant="ai" leading={<HzC.Icons.Sparkles />}>Ask AI</HzC.Button>
      </div>
    ),
  },
  {
    id: "button-sizes",
    component: "HzButton",
    w: 520,
    h: 76,
    bg: "surface",
    render: () => (
      <div className={CONTROL_ROW}>
        <HzC.Button size="sm" leading={<HzC.Icons.Plus />}>Small</HzC.Button>
        <HzC.Button leading={<HzC.Icons.Plus />}>Medium</HzC.Button>
        <HzC.Button size="lg" leading={<HzC.Icons.Plus />}>Large</HzC.Button>
        <HzC.Button size="lg" variant="primary" trailing={<HzC.Icons.ChevronRight />}>Deploy</HzC.Button>
      </div>
    ),
  },
  {
    id: "button-states",
    component: "HzButton",
    w: 520,
    h: 70,
    bg: "surface",
    render: () => (
      <div className={CONTROL_ROW}>
        <HzC.Button disabled>Disabled</HzC.Button>
        <HzC.Button variant="primary" disabled>Disabled</HzC.Button>
        <HzC.Button trailing={<HzC.Icons.ChevronDown />}>Options</HzC.Button>
        <HzC.Button variant="ghost" leading={<HzC.Icons.Copy />}>Copy</HzC.Button>
      </div>
    ),
  },
  {
    id: "icon-button",
    component: "HzIconButton",
    w: 400,
    h: 76,
    bg: "surface",
    render: () => (
      <div className={CONTROL_ROW}>
        <HzC.IconButton icon={<HzC.Icons.Settings />} label="Settings" tooltip={false} />
        <HzC.IconButton icon={<HzC.Icons.Settings />} label="Settings" variant="secondary" tooltip={false} />
        <HzC.IconButton icon={<HzC.Icons.Sparkles />} label="Ask AI" variant="ai" tooltip={false} />
        <HzC.IconButton icon={<HzC.Icons.Bell />} label="Notifications" selected tooltip={false} />
        <HzC.IconButton icon={<HzC.Icons.Bell />} label="Notifications" variant="secondary" selected tooltip={false} />
        <HzC.IconButton icon={<HzC.Icons.Sparkles />} label="Ask AI" variant="ai" selected tooltip={false} />
        <HzC.IconButton icon={<HzC.Icons.Copy />} label="Copy" size="sm" tooltip={false} />
        <HzC.IconButton icon={<HzC.Icons.Plus />} label="Add" variant="secondary" size="lg" tooltip={false} />
      </div>
    ),
  },
  {
    id: "segmented-control",
    component: "HzSegmented",
    w: 320,
    h: 160,
    bg: "surface",
    render: () => (
      <div className="flex flex-col items-start gap-4 p-5">
        <HzC.SegmentedControl options={SEGMENTS} defaultValue="code" size="sm" aria-label="View" />
        <HzC.SegmentedControl options={SEGMENTS} defaultValue="split" aria-label="View" />
        <HzC.SegmentedControl options={SEGMENTS} defaultValue="preview" size="lg" aria-label="View" />
      </div>
    ),
  },
  {
    id: "chip",
    component: "HzChip",
    w: 400,
    h: 70,
    bg: "surface",
    render: () => (
      <div className={CONTROL_ROW}>
        <ControlChip title="All" />
        <ControlChip title="Failing" on count="3" />
        <ControlChip title="Flaky" count="12" />
        <ControlChip title="Mine" on />
      </div>
    ),
  },
  {
    id: "tag",
    component: "HzTag",
    w: 520,
    h: 62,
    bg: "surface",
    render: () => (
      <div className={CONTROL_ROW}>
        <ControlTag text="Draft" tone="neutral" className="bg-hz-hover text-hz-fg" />
        <ControlTag text="Passing" tone="success" dot />
        <ControlTag text="Failed" tone="danger" dot />
        <ControlTag text="Flaky" tone="warning" />
        <ControlTag text="New" tone="accent" />
        <ControlTag text="Suggested" tone="ai" className="text-hz-ai-text-2" />
        <ControlTag text="Queued" tone="info" />
      </div>
    ),
  },
  {
    id: "switch",
    component: "HzSwitch",
    w: 480,
    h: 60,
    bg: "surface",
    render: () => (
      <div className="flex items-center gap-6 p-5">
        <HzC.Switch aria-label="Off">{null}</HzC.Switch>
        <HzC.Switch aria-label="On" defaultChecked>{null}</HzC.Switch>
        <HzC.Switch aria-label="Off" size="sm">{null}</HzC.Switch>
        <HzC.Switch aria-label="On" size="sm" defaultChecked>{null}</HzC.Switch>
        <HzC.Switch defaultChecked>Auto-save</HzC.Switch>
        <HzC.Switch aria-label="Disabled" defaultChecked disabled>{null}</HzC.Switch>
      </div>
    ),
  },
  {
    id: "text-field",
    component: "HzField",
    w: 360,
    h: 256,
    bg: "surface",
    render: () => (
      <div className="flex flex-col gap-3 p-5">
        <HzC.TextField placeholder="Search files" leading={<HzC.Icons.Search />} />
        <HzC.TextField placeholder="Project name" />
        <HzC.TextField placeholder="Search" leading={<HzC.Icons.Search />} className="rounded-full" />
        <HzC.TextField placeholder="Small" size="sm" />
        <HzC.TextField placeholder="Large" size="lg" />
      </div>
    ),
  },
];
/* ---- end Controls ---- */

/* ---- Composite (HzSheet, HzToast, HzComposer, HzActionBar, HzCodeBlock) ---- */
import * as HzX from "@horizonloop/ui";
import { useState } from "react";

/* The page's theme, for HorizonProvider: a Portal re-wraps what it portals in the provider's theme (light without one). */
const PAGE_THEME = () => (document.documentElement.getAttribute("data-hz-theme") === "dark" ? "dark" : "light");

const COMPOSER_PLACEHOLDER = "Ask Apollo to change code, explain, or run a task…";
/* HzComposer has attach only (native `onAttach`); the web's Mention button is hidden. */
const NO_MENTION = "[&_button[aria-label='Mention_file']]:hidden";
/* horizon-ui's demo snippet (components/ai/fixtures.ts DEMO_CODE). */
const RATE_TABLE = `package com.example.billing

class RateTable(private val source: RateSource) {
    private val cache = HashMap<Currency, Rate>()

    fun lookup(currency: Currency): Rate? {
        cache[currency]?.let { return it }
        val rate = source.fetch(currency) ?: return null
        cache[currency] = rate
        return rate
    }

    fun clear() = cache.clear()
}`;

/* The web Sheet open in the story's box (non-modal, portalled into a transformed box, so its `fixed` panel and scrim
 * are the box's): the panel against the right edge over the scrim. */
function SheetStory() {
  const [box, setBox] = useState<HTMLDivElement | null>(null);
  return (
    <div ref={setBox} className="relative h-full w-full overflow-hidden [transform:translateZ(0)]">
      {box && (
        <HzX.Sheet
          open
          modal={false}
          trigger={null}
          container={box}
          title="Settings"
          description="Changes apply to this workspace."
          footer={<><HzX.Button variant="ghost">Cancel</HzX.Button><HzX.Button variant="primary">Save</HzX.Button></>}
        >
          <p className="text-hz-fg-muted">The workspace builds with Gradle and deploys from main. Reviews need one approval.</p>
        </HzX.Sheet>
      )}
    </div>
  );
}

/* HzCodeBlock's native diff lines (HzDiffLine, HzDiffHunk) have no web component: built on CodeBlock's own markup
 * and classes (header, inset body, gutter) with the native's 16-wide sign column and hunk header, the code coloured
 * by the web's highlight(). */
type DiffRow = { hunk: string } | { text: string; kind?: "add" | "remove"; number: number };
const DIFF: DiffRow[] = [
  { hunk: "@@ -3,5 +3,6 @@ class RateTable" },
  { text: "    private val cache = HashMap<Currency, Rate>()", kind: "remove", number: 4 },
  { text: "    private val cache = LruCache<Currency, Rate>(64)", kind: "add", number: 4 },
  { text: "    private val ttl = Duration.ofMinutes(5)", kind: "add", number: 5 },
  { text: "", number: 6 },
  { text: "    fun lookup(currency: Currency): Rate? {", number: 7 },
];
const SIGN = { context: [" ", "text-hz-fg-muted"], add: ["+", "text-hz-success-fg"], remove: ["\u2212", "text-hz-danger-fg"] } as const;
const TINT = { context: "", add: "bg-hz-success-tint", remove: "bg-hz-danger-tint" } as const;

function DiffStory() {
  return (
    <div className="p-4">
      <div className="flex min-w-0 flex-col overflow-hidden rounded-hz-card bg-hz-inset text-hz-fg">
        <div className="flex h-8 shrink-0 items-center gap-2 bg-hz-panel pl-3 pr-1.5">
          <HzX.FileIcon kind="file" />
          <span className="min-w-0 truncate text-hz-sm font-medium text-hz-fg">RateTable.kt</span>
          <span className="hz-caps shrink-0 text-hz-xs text-hz-fg-subtle">kotlin</span>
          <span className="flex-1" />
          <HzX.Badge tone="neutral">+2 −1</HzX.Badge>
          <HzX.Button size="sm" variant="ghost" leading={<HzX.Icons.Copy aria-hidden="true" />}>Copy</HzX.Button>
        </div>
        <pre className="py-2.5 font-hz-mono text-hz-sm leading-5">
          <code className="block min-w-max">
            {DIFF.map((row, i) => {
              if ("hunk" in row) {
                return <span key={i} className="flex bg-hz-hover px-3 hz-hairline-t py-1.5 text-hz-fg-muted">{row.hunk}</span>;
              }
              const kind = row.kind ?? "context";
              const tokens = HzX.highlight(row.text, "kotlin")[0]?.tokens ?? [];
              return (
                <span key={i} className={`flex ${TINT[kind]}`}>
                  <span className="w-9 shrink-0 select-none pr-3 text-right text-hz-xs text-hz-fg-subtle hz-tabular">{row.number}</span>
                  <span className="flex min-w-0 flex-1 pr-3 whitespace-pre">
                    <span className={`w-4 shrink-0 ${SIGN[kind][1]}`}>{SIGN[kind][0]}</span>
                    <span>{tokens.length === 0 ? " " : tokens.map((t, ti) => <span key={ti} className={HzX.SYNTAX_CLASS[t.kind ?? "plain"]}>{t.text}</span>)}</span>
                  </span>
                </span>
              );
            })}
          </code>
        </pre>
      </div>
    </div>
  );
}

const COMPOSITE: ReferenceStory[] = [
  {
    id: "sheet",
    component: "HzSheet",
    w: 640,
    h: 400,
    bg: "canvas",
    render: () => (
      <HzX.HorizonProvider theme={PAGE_THEME()} className="h-full bg-transparent">
        <SheetStory />
      </HzX.HorizonProvider>
    ),
  },
  {
    id: "toast",
    component: "HzToast",
    w: 392,
    h: 288,
    bg: "canvas",
    render: () => <HzX.Toaster demo className="p-4" />,
  },
  {
    id: "prompt-composer",
    component: "HzComposer",
    w: 480,
    h: 220,
    bg: "surface",
    render: () => (
      /* (Its icon buttons have tooltips, which need HorizonProvider's tooltip provider; the page's theme kept, no fill.) */
      <HzX.HorizonProvider theme={PAGE_THEME()} className="bg-transparent">
      <div className="flex flex-col gap-4 p-4">
        <HzX.PromptComposer variant="pill" placeholder={COMPOSER_PLACEHOLDER} className={NO_MENTION} />
        <HzX.PromptComposer variant="rounded" placeholder={COMPOSER_PLACEHOLDER} className={NO_MENTION} />
      </div>
      </HzX.HorizonProvider>
    ),
  },
  {
    /* The native HzActionBar (two full-width buttons in a pill tray) from hz-tray and Button: the web ActionBar is a
     * tray of icon keys. */
    id: "action-bar",
    component: "HzActionBar",
    w: 400,
    h: 84,
    bg: "surface",
    render: () => (
      <div className="p-4">
        <div className="hz-tray flex items-center gap-2 rounded-full p-2">
          <HzX.Button size="lg" fullWidth className="flex-1">Cancel</HzX.Button>
          <HzX.Button size="lg" variant="primary" fullWidth className="flex-1">Save</HzX.Button>
        </div>
      </div>
    ),
  },
  {
    id: "code-block",
    component: "HzCodeBlock",
    w: 520,
    h: 360,
    bg: "surface",
    render: () => (
      <div className="p-4">
        <HzX.CodeBlock code={RATE_TABLE} language="kotlin" filename="RateTable.kt" />
      </div>
    ),
  },
  { id: "code-block-diff", component: "HzCodeBlock", w: 520, h: 236, bg: "surface", render: () => <DiffStory /> },
];
/* ---- end Composite ---- */

/* ---- Shell (ZgxShell: HzAppFrame, HzTitleBar, HzSplitPane, HzDockBar/HzDockPanel, HzEditorTabs, HzStatusBar,
 * HzProblemsList, HzSettingsLayout, HzPathBar, HzRunControl, HzCodeEditor, HzTerminal, HzGroove) ---- */
import * as HzSh from "@horizonloop/ui";

// HzCodeEditor / HzTerminal (ZgxShell.ShellEditor): the shell fixtures' demo data (fixtures.ts DEMO_CODE_LINES,
// DEMO_EDITOR_STATE, DEMO_TERMINAL, internal there), passed explicitly as the zgx stories pass it.
const SHELL_EDITOR_CODE = `@Service
class InvoiceService(
    private val rates: RateTable,
    private val ledger: Ledger,
) {

    /** Converts and posts a single line item. */
    fun post(item: LineItem, currency: String): Receipt {
        val rate = rates.lookup(currency)
            ?: error("no rate for $currency")
        val amount = item.minor * rate.factor
        return ledger.record(amount, currency)
    }

    companion object {
        // hard ceiling, see billing RFC-114
        const val MAX_MINOR = 50_000_00
    }
}`;
const SHELL_EDITOR_LINES: HzSh.CodeLine[] = (() => {
  const lines = HzSh.highlight(SHELL_EDITOR_CODE, "kotlin").map((line, i): HzSh.CodeLine =>
    i === 7 || i === 8 ? { ...line, marker: "modified" } : i === 9 ? { ...line, marker: "added" } : line);
  lines.splice(11, 0, { tokens: [], ghost: "        require(amount <= MAX_MINOR)" });
  return lines;
})();
const SHELL_TERMINAL: HzSh.TerminalLine[] = [
  { text: "./build test", prompt: true },
  { text: "Compiling 14 sources", tone: "muted" },
  { text: "✓ InvoiceServiceTest › posts a converted line item  (42 ms)", tone: "success" },
  { text: "✓ InvoiceServiceTest › rounds half up  (18 ms)", tone: "success" },
  { text: "✗ InvoiceServiceTest › missing rate throws MissingRateException", tone: "danger" },
  { text: "    expected MissingRateException, but nothing was thrown", tone: "danger" },
  { text: "    at InvoiceService.post (InvoiceService.kt:10)", tone: "muted" },
  { text: "! 1 test skipped: LegacyAdapterTest", tone: "warning" },
  { text: "6 checks · 5 ok · 1 failed", tone: "info" },
  { text: "Apollo can suggest a fix for the failing test", tone: "accent" },
  { text: "" },
];

/* HzProblemsList: the web's DEMO_PROBLEMS (shell/fixtures.ts, not exported), passed explicitly. */
const SHELL_PROBLEMS: HzSh.Problem[] = [
  { id: "p1", severity: "error", message: "Cannot find 'lookup' in RateTable", file: "InvoiceService.kt", line: 9, column: 26, source: "compiler", quickFix: "Import RateTable.lookup" },
  { id: "p2", severity: "error", message: "Type mismatch: expected Money, found Long", file: "InvoiceService.kt", line: 11, column: 17, source: "compiler" },
  { id: "p3", severity: "warning", message: "Variable 'amount' is used only once", file: "InvoiceService.kt", line: 11, column: 13, source: "lint", quickFix: "Use the value directly" },
  { id: "p4", severity: "warning", message: "Missing @param for 'currency' in the doc comment", file: "InvoiceService.kt", line: 7, column: 5, source: "lint" },
  { id: "p5", severity: "error", message: "Unexpected token in JSON at line 14", file: "rates.json", line: 14, column: 5, source: "schema" },
  { id: "p6", severity: "warning", message: "Duplicate key \"EUR\"", file: "rates.json", line: 9, column: 5, source: "schema" },
  { id: "p7", severity: "warning", message: "Function 'refresh' is too long (62 lines)", file: "RateTable.kt", line: 31, column: 5, source: "lint", quickFix: "Split into smaller functions" },
];

/* HzSettingsLayout: the web's DEFAULT_TREE (SettingsLayout.tsx, not exported), and a page of the ModelsForm's switches
 * as its children (its Select, Slider and NumberField left out on both sides). */
const SHELL_SETTINGS_TREE: HzSh.SettingsNode[] = [
  { id: "workspace", label: "Workspace", children: [
    { id: "workspace-appearance", label: "Appearance" },
    { id: "workspace-shortcuts", label: "Shortcuts" },
  ] },
  { id: "editor", label: "Editor", children: [
    { id: "editor-general", label: "General" },
    { id: "editor-font", label: "Font" },
    { id: "editor-theme", label: "Theme" },
    { id: "editor-formatting", label: "Formatting" },
  ] },
  { id: "extensions", label: "Extensions", badge: <HzSh.Badge size="sm" tone="neutral">12</HzSh.Badge> },
  { id: "source", label: "Source control", children: [
    { id: "source-git", label: "Git" },
    { id: "source-remotes", label: "Remotes" },
  ] },
  { id: "build", label: "Build" },
  { id: "apollo", label: "Apollo", children: [
    { id: "apollo-models", label: "Models" },
    { id: "apollo-context", label: "Context" },
    { id: "apollo-permissions", label: "Permissions" },
  ] },
];

/* ZgxShell's own stories (the frame, bars, stripes, panels, tabs, path, status, groove, split). Components that show
 * tooltips or menus (keys, icon buttons, the run control's dropdown) need HorizonProvider's tooltip provider: the page's
 * theme kept, no fill. Data is passed explicitly (a component with content props shows no demo data). */
function ShellProvider(p: { children: React.ReactNode }) {
  const theme = document.documentElement.getAttribute("data-hz-theme") === "dark" ? "dark" : "light";
  return <HzSh.HorizonProvider theme={theme} className="h-full bg-transparent">{p.children}</HzSh.HorizonProvider>;
}
const SHELL_RUN_CONFIGS = ["InvoiceServiceTest", "RateTableTest", "Application"];
const SHELL_STRIPE_LEFT = {
  top: [
    { id: "files", label: "Files", icon: <HzSh.Icons.FolderTree /> },
    { id: "history", label: "History", icon: <HzSh.Icons.GitCommit /> },
    { id: "outline", label: "Outline", icon: <HzSh.Icons.Tree /> },
  ],
  bottom: [
    { id: "console", label: "Console", icon: <HzSh.Icons.Terminal /> },
    { id: "issues", label: "Issues", icon: <HzSh.Icons.Warning />, badge: 3 },
  ],
};
const SHELL_STRIPE_RIGHT = {
  top: [
    { id: "apollo", label: "Apollo", icon: <HzSh.Icons.Sparkles /> },
    { id: "database", label: "Database", icon: <HzSh.Icons.Database /> },
    { id: "build", label: "Build", icon: <HzSh.Icons.Build /> },
  ],
  bottom: [{ id: "notifications", label: "Notifications", icon: <HzSh.Icons.Bell />, badge: 2 }],
};
const SHELL_TABS: HzSh.EditorTab[] = [
  { id: "invoice", label: "InvoiceService.kt", kind: "kotlin", dirty: true },
  { id: "rates", label: "RateTable.kt", kind: "kotlin" },
  { id: "json", label: "rates.json", kind: "json", preview: true },
  { id: "readme", label: "README.md", kind: "md", pinned: true },
];
const SHELL_SEGMENTS: HzSh.PathBarSegment[] = [
  { label: "billing", kind: "module" },
  { label: "service", kind: "folder" },
  { label: "InvoiceService", kind: "kotlin" },
  { label: "post()" },
];
const SHELL_OWN: ReferenceStory[] = [
  {
    id: "groove",
    component: "HzGroove",
    w: 320,
    h: 120,
    bg: "surface",
    render: () => (
      <div className="flex flex-col items-start gap-5 p-5">
        <HzSh.Tray>
          <span className="hz-key rounded-hz-key size-hz-key" />
          <span className="hz-key rounded-hz-key size-hz-key" />
          <HzSh.Groove />
          <span className="hz-key rounded-hz-key size-hz-key" />
          <span className="hz-key rounded-hz-key size-hz-key" />
        </HzSh.Tray>
        <div className="w-60"><HzSh.Groove orientation="horizontal" /></div>
      </div>
    ),
  },
  {
    id: "split-pane",
    component: "HzSplitPane",
    w: 480,
    h: 220,
    bg: "surface",
    render: () => (
      <HzSh.SplitPane
        defaultSize={180} min={120} max={320} aria-label="Resize sidebar" first="Explorer"
        second={<HzSh.SplitPane orientation="vertical" fixed="second" defaultSize={72} min={48} max={160} aria-label="Resize console" first="Editor" second="Console" />}
      />
    ),
  },
  {
    id: "title-bar",
    component: "HzTitleBar",
    w: 900,
    h: 44,
    bg: "canvas",
    render: () => (
      <ShellProvider>
        <HzSh.TitleBar project="kotlin-service" branch="feature/rate-table" runWidget={<HzSh.RunControl configurations={SHELL_RUN_CONFIGS} />} />
      </ShellProvider>
    ),
  },
  {
    id: "title-bar-windows",
    component: "HzTitleBar",
    w: 900,
    h: 44,
    bg: "canvas",
    render: () => (
      <ShellProvider>
        <HzSh.TitleBar
          project="kotlin-service" branch="feature/rate-table" platform="windows" aiActive onStop={() => {}}
          runWidget={<HzSh.RunControl configurations={SHELL_RUN_CONFIGS} status="building" />}
        />
      </ShellProvider>
    ),
  },
  {
    id: "run-control",
    component: "HzRunControl",
    w: 320,
    h: 176,
    bg: "canvas",
    render: () => (
      <ShellProvider>
        <div className="flex flex-col items-start gap-3 p-3">
          <HzSh.RunControl configurations={SHELL_RUN_CONFIGS} />
          <HzSh.RunControl configurations={SHELL_RUN_CONFIGS} status="running" />
          <HzSh.RunControl configurations={SHELL_RUN_CONFIGS} status="debugging" configuration="RateTableTest" />
          <HzSh.RunControl configurations={SHELL_RUN_CONFIGS} status="building" configuration="Application" />
        </div>
      </ShellProvider>
    ),
  },
  {
    id: "dock-bar",
    component: "HzDockBar",
    w: 160,
    h: 300,
    bg: "canvas",
    render: () => (
      <ShellProvider>
        <div className="flex h-full justify-between">
          <HzSh.DockBar side="left" top={SHELL_STRIPE_LEFT.top} bottom={SHELL_STRIPE_LEFT.bottom} pressed={["files", "console"]} />
          <HzSh.DockBar side="right" top={SHELL_STRIPE_RIGHT.top} bottom={SHELL_STRIPE_RIGHT.bottom} pressed={["apollo"]} />
        </div>
      </ShellProvider>
    ),
  },
  {
    id: "dock-panel",
    component: "HzDockPanel",
    w: 420,
    h: 240,
    bg: "canvas",
    render: () => (
      <ShellProvider>
        <div className="flex h-full flex-col p-3">
          <HzSh.DockPanel
            title="Console" className="flex-1"
            tabs={[{ id: "output", label: "Output" }, { id: "problems", label: "Problems", count: 3 }, { id: "terminal", label: "Terminal" }]}
          >
            <div className="flex flex-col gap-1 p-3">
              <span className="text-hz-fg-muted">Compiling 14 sources</span>
              <span className="text-hz-fg-muted">BUILD SUCCESSFUL in 2s</span>
            </div>
          </HzSh.DockPanel>
        </div>
      </ShellProvider>
    ),
  },
  {
    id: "editor-tabs",
    component: "HzEditorTabs",
    w: 680,
    h: 40,
    bg: "surface",
    render: () => <HzSh.EditorTabs tabs={SHELL_TABS} onClose={() => {}} />,
  },
  { id: "path-bar", component: "HzPathBar", w: 480, h: 28, bg: "surface", render: () => <HzSh.PathBar segments={SHELL_SEGMENTS} /> },
  {
    id: "status-bar",
    component: "HzStatusBar",
    w: 760,
    h: 30,
    bg: "canvas",
    render: () => <ShellProvider><HzSh.StatusBar /></ShellProvider>,
  },
  {
    id: "status-bar-progress",
    component: "HzStatusBar",
    w: 960,
    h: 30,
    bg: "canvas",
    render: () => <ShellProvider><HzSh.StatusBar progress={{ label: "Indexing", value: 40 }} /></ShellProvider>,
  },
  {
    id: "app-frame",
    component: "HzAppFrame",
    w: 1000,
    h: 600,
    bg: "surface",
    render: () => (
      <ShellProvider>
        <HzSh.AppFrame
          titleBar={<HzSh.TitleBar project="kotlin-service" branch="feature/rate-table" runWidget={null} />}
          left={<HzSh.DockPanel title="Project"><p className="p-3 text-hz-base text-hz-fg-muted">billing / service</p></HzSh.DockPanel>}
          bottom={<HzSh.DockPanel title="Console"><p className="p-3 text-hz-base text-hz-fg-muted">Compiling 14 sources</p></HzSh.DockPanel>}
          statusBar={<HzSh.StatusBar />}
        >
          <HzSh.EditorTabs tabs={SHELL_TABS.slice(0, 2)} />
          <HzSh.PathBar segments={[SHELL_SEGMENTS[0], SHELL_SEGMENTS[2], SHELL_SEGMENTS[3]]} />
        </HzSh.AppFrame>
      </ShellProvider>
    ),
  },
];

const SHELL: ReferenceStory[] = [
  ...SHELL_OWN,
  {
    id: "code-editor",
    component: "HzCodeEditor",
    w: 640,
    h: 420,
    bg: "surface",
    render: () => <HzSh.CodeEditor lines={SHELL_EDITOR_LINES} caretLine={11} breakpoints={[8]} className="h-full" />,
  },
  {
    id: "terminal",
    component: "HzTerminal",
    w: 560,
    h: 260,
    bg: "inset",
    render: () => <HzSh.Terminal lines={SHELL_TERMINAL} cwd="~/kotlin-service" className="h-full" />,
  },
  {
    id: "problems-list",
    component: "HzProblemsList",
    w: 560,
    h: 320,
    bg: "surface",
    /* (Its lightbulbs are IconButtons with tooltips: HorizonProvider's tooltip provider, the page's theme kept.) */
    render: () => (
      <HzSh.HorizonProvider theme={PAGE_THEME()} className="h-full bg-transparent">
        <HzSh.ProblemsList problems={SHELL_PROBLEMS} className="h-full" />
      </HzSh.HorizonProvider>
    ),
  },
  {
    id: "problems-list-flat",
    component: "HzProblemsList",
    w: 640,
    h: 240,
    bg: "surface",
    render: () => (
      <HzSh.HorizonProvider theme={PAGE_THEME()} className="h-full bg-transparent">
        <HzSh.ProblemsList problems={SHELL_PROBLEMS} groupByFile={false} className="h-full" />
      </HzSh.HorizonProvider>
    ),
  },
  {
    id: "settings-layout",
    component: "HzSettingsLayout",
    w: 760,
    h: 460,
    bg: "canvas",
    render: () => (
      <HzSh.HorizonProvider theme={PAGE_THEME()} className="h-full bg-transparent p-4">
        <HzSh.SettingsLayout tree={SHELL_SETTINGS_TREE} defaultSelected="apollo-models" className="h-full">
          <div className="flex flex-col items-start gap-3">
            <HzSh.Switch defaultChecked>Include open files as context</HzSh.Switch>
            <HzSh.Switch defaultChecked>Stream responses</HzSh.Switch>
            <HzSh.Switch>Ask before running commands</HzSh.Switch>
          </div>
        </HzSh.SettingsLayout>
      </HzSh.HorizonProvider>
    ),
  },
];
/* ---- end Shell ---- */

/* ---- Navigation: Tabs, Breadcrumbs (ZgxNavigation.NavTabs: HzTabs/HzTabPanel, HzBreadcrumbs) ---- */
import * as HzNT from "@horizonloop/ui";

const NAV_TABS_DEMO = [
  { value: "overview", label: "Overview" },
  { value: "changes", label: "Changes", count: 12 },
  { value: "checks", label: "Checks" },
  { value: "files", label: "Files" },
];

/* Breadcrumbs.tsx DEFAULT_ITEMS. */
const NAV_CRUMBS = [
  { label: "kotlin-service", icon: <HzNT.Icons.Folder />, href: "#" },
  { label: "src", href: "#" },
  { label: "main", href: "#" },
  { label: "kotlin", href: "#" },
  { label: "InvoiceService.kt", icon: <HzNT.Icons.FileCode /> },
];

const NAV_TABS: ReferenceStory[] = [
  {
    id: "tabs-pill",
    component: "HzTabs",
    w: 400,
    h: 106,
    bg: "surface",
    render: () => (
      <div className="flex flex-col p-5">
        <HzNT.Tabs items={NAV_TABS_DEMO} defaultValue="changes" aria-label="Run">
          <HzNT.TabPanel value="overview">Overview of the current run.</HzNT.TabPanel>
          <HzNT.TabPanel value="changes">12 files changed in this run.</HzNT.TabPanel>
        </HzNT.Tabs>
      </div>
    ),
  },
  {
    id: "tabs-underline",
    component: "HzTabs",
    w: 400,
    h: 108,
    bg: "surface",
    render: () => (
      <div className="flex flex-col p-5">
        <HzNT.Tabs
          variant="underline"
          defaultValue="runs"
          aria-label="Workspace"
          items={[
            { value: "agents", label: "Agents", icon: <HzNT.Icons.Bot /> },
            { value: "runs", label: "Runs", icon: <HzNT.Icons.Play />, count: 4 },
            { value: "evals", label: "Evals", icon: <HzNT.Icons.Test /> },
          ]}
        >
          <HzNT.TabPanel value="runs">Four runs in the last hour.</HzNT.TabPanel>
        </HzNT.Tabs>
      </div>
    ),
  },
  {
    id: "tabs-sizes",
    component: "HzTabs",
    w: 400,
    h: 118,
    bg: "surface",
    render: () => (
      <div className="flex flex-col gap-4 p-5">
        <HzNT.Tabs items={NAV_TABS_DEMO} defaultValue="overview" size="sm" aria-label="Run" />
        <HzNT.Tabs items={NAV_TABS_DEMO} defaultValue="checks" size="sm" variant="underline" aria-label="Run" />
      </div>
    ),
  },
  {
    id: "tabs-closable",
    component: "HzTabs",
    w: 420,
    h: 72,
    bg: "surface",
    render: () => (
      <div className="flex flex-col p-5">
        <HzNT.Tabs
          variant="underline"
          size="sm"
          defaultValue="invoice"
          aria-label="Open files"
          items={[
            { value: "invoice", label: "InvoiceService.kt", icon: <HzNT.Icons.FileCode />, closable: true },
            { value: "rates", label: "RateTable.kt", icon: <HzNT.Icons.FileCode />, closable: true },
            { value: "config", label: "build.config", icon: <HzNT.Icons.File />, disabled: true },
          ]}
        />
      </div>
    ),
  },
  {
    id: "breadcrumbs",
    component: "HzBreadcrumbs",
    w: 600,
    h: 100,
    bg: "surface",
    render: () => (
      <div className="flex flex-col items-start gap-3 p-5">
        <HzNT.Breadcrumbs items={NAV_CRUMBS} maxItems={10} />
        <HzNT.Breadcrumbs items={NAV_CRUMBS} maxItems={10} size="sm" />
      </div>
    ),
  },
  {
    id: "breadcrumbs-collapsed",
    component: "HzBreadcrumbs",
    w: 500,
    h: 64,
    bg: "surface",
    render: () => (
      <div className="flex flex-col items-start p-5">
        <HzNT.Breadcrumbs items={NAV_CRUMBS} />
      </div>
    ),
  },
];
/* ---- end Navigation: Tabs, Breadcrumbs ---- */

/* ---- Navigation: Tray, Toolbar, Sidebar (ZgxNavigation.NavBars: HzTray, HzToolbar/HzToolbarSeparator/
 * HzToolbarSearch, HzSidebar) ---- */
import * as HzNB from "@horizonloop/ui";

const NAV_BARS_KEYS = (
  <>
    <span className="hz-key rounded-hz-key size-hz-key" />
    <span className="hz-key rounded-hz-key size-hz-key" />
    <span className="hz-key rounded-hz-key size-hz-key" />
  </>
);

const NAV_BARS_SECTIONS: HzNB.SidebarSection[] = [
  { id: "top", items: [
    { id: "new-chat", label: "New chat", icon: <HzNB.Icons.Plus /> },
    { id: "search", label: "Search", icon: <HzNB.Icons.Search />, badge: <HzNB.Kbd keys={["⌘", "K"]} />, shortcut: ["⌘", "K"] },
  ] },
  { id: "workspace", title: "Workspace", items: [
    { id: "agents", label: "Agents", icon: <HzNB.Icons.Bot /> },
    { id: "runs", label: "Runs", icon: <HzNB.Icons.Play />, badge: "3" },
    { id: "evals", label: "Evals", icon: <HzNB.Icons.Test />, defaultOpen: true, children: [
      { id: "smoke", label: "Smoke" },
      { id: "regression", label: "Regression" },
    ] },
  ] },
  { id: "recents", title: "Recents", items: [
    { id: "chat-flaky", label: "Fix flaky checkout test" },
    { id: "chat-retry", label: "Explain retry backoff" },
  ] },
];

/* The story's header and footer slots (gallery/stories/sidebar.luau), from the web's DefaultHeader and a plain
 * initials avatar. */
const NavBarsMark = () => (
  <span className="grid size-6 shrink-0 place-items-center rounded-hz-chip bg-hz-ink-fill text-hz-xs font-semibold text-hz-on-ink">H</span>
);
const NavBarsAvatar = () => (
  <span className="grid size-6 shrink-0 place-items-center rounded-full bg-hz-accent-tint text-hz-xs font-semibold text-hz-accent-fg">AL</span>
);
const navBarsSidebar = (collapsed: boolean, h: number) => (
  /* (Its icon button and the rail's rows have tooltips: HorizonProvider's tooltip provider, the page's theme kept.) */
  <HzNB.HorizonProvider theme={PAGE_THEME()} className="bg-transparent">
  <div className="flex" style={{ height: h }}>
    <HzNB.Sidebar
      sections={NAV_BARS_SECTIONS}
      defaultValue="agents"
      collapsed={collapsed}
      header={collapsed ? <div className="flex justify-center"><NavBarsMark /></div> : (
        <div className="flex min-w-0 items-center gap-2">
          <NavBarsMark />
          <span className="min-w-0 flex-1 truncate text-hz-base font-medium text-hz-fg">Horizon Loop</span>
          <HzNB.Icons.ChevronsUpDown aria-hidden="true" className="size-3.5 shrink-0 text-hz-fg-subtle" />
        </div>
      )}
      footer={collapsed ? <div className="flex justify-center"><NavBarsAvatar /></div> : (
        <div className="flex min-w-0 items-center gap-2">
          <NavBarsAvatar />
          <span className="min-w-0 flex-1">
            <span className="block truncate text-hz-base text-hz-fg">Ada Lovelace</span>
            <span className="block truncate text-hz-xs text-hz-fg-subtle">ada@example.com</span>
          </span>
        </div>
      )}
    />
  </div>
  </HzNB.HorizonProvider>
);

const NAV_BARS: ReferenceStory[] = [
  {
    id: "tray",
    component: "HzTray",
    w: 560,
    h: 96,
    bg: "surface",
    render: () => (
      <div className="flex items-center gap-6 p-5">
        <HzNB.Tray padding="md" radius="tray">{NAV_BARS_KEYS}</HzNB.Tray>
        <HzNB.Tray padding="sm" radius="key">{NAV_BARS_KEYS}</HzNB.Tray>
        <HzNB.Tray padding="md" radius="full">{NAV_BARS_KEYS}</HzNB.Tray>
      </div>
    ),
  },
  {
    id: "toolbar",
    component: "HzToolbar",
    w: 640,
    h: 96,
    bg: "surface",
    render: () => (
      <HzNB.HorizonProvider theme={PAGE_THEME()} className="flex bg-transparent p-5">
        <HzNB.Toolbar>
          <HzNB.Key label="Select" icon={<HzNB.Icons.Pointer />} />
          <HzNB.Key label="Text" icon={<HzNB.Icons.Type />} />
          <HzNB.Key label="Note" icon={<HzNB.Icons.StickyNote />} defaultPressed live />
          <HzNB.Key label="Image" icon={<HzNB.Icons.Image />} />
          <HzNB.ToolbarSeparator />
          <HzNB.Key label="Grid" icon={<HzNB.Icons.Grid />} />
          <HzNB.ToolbarSeparator />
          <HzNB.ToolbarSearch shortcut={["⌘", "K"]} />
          <HzNB.ToolbarSeparator />
          <HzNB.Key label="Zoom out" icon={<HzNB.Icons.ZoomOut />} />
          <HzNB.Key label="Zoom in" icon={<HzNB.Icons.ZoomIn />} />
        </HzNB.Toolbar>
      </HzNB.HorizonProvider>
    ),
  },
  {
    id: "toolbar-sm",
    component: "HzToolbar",
    w: 400,
    h: 82,
    bg: "surface",
    render: () => (
      <HzNB.HorizonProvider theme={PAGE_THEME()} className="flex bg-transparent p-5">
        <HzNB.Toolbar size="sm">
          <HzNB.Key label="Select" icon={<HzNB.Icons.Pointer />} defaultPressed />
          <HzNB.Key label="Text" icon={<HzNB.Icons.Type />} />
          <HzNB.Key label="Link" icon={<HzNB.Icons.Link />} />
          <HzNB.ToolbarSeparator />
          <HzNB.ToolbarSearch width={180} shortcut={["⌘", "K"]} />
        </HzNB.Toolbar>
      </HzNB.HorizonProvider>
    ),
  },
  { id: "sidebar", component: "HzSidebar", w: 240, h: 520, bg: "canvas", render: () => navBarsSidebar(false, 520) },
  { id: "sidebar-collapsed", component: "HzSidebar", w: 48, h: 340, bg: "canvas", render: () => navBarsSidebar(true, 340) },
];
/* ---- end Navigation: Tray, Toolbar, Sidebar ---- */

/* ---- Navigation: Accordion, Stepper, ProgressSteps, EmptyState (ZgxNavigation.NavSteps: HzAccordion, HzStepper,
 * HzProgressSteps, HzEmptyState; web-only components, no HorizonDesktop counterpart) ---- */
import * as HzN from "@horizonloop/ui";

/* horizon-ui's Accordion demo items (DEFAULT_ITEMS). */
const NAV_STEPS_ITEMS = [
  { value: "workspace", title: "Workspace", icon: <HzN.Icons.Edit />, meta: "4 settings", content: "Font size 13 px, line height 1.5, ligatures on, wrap long lines off." },
  { value: "appearance", title: "Appearance", icon: <HzN.Icons.Palette />, meta: "Dark", content: "Theme follows the system. Density is compact. Reduce motion is off." },
  { value: "shortcuts", title: "Shortcuts", icon: <HzN.Icons.Keyboard />, content: "12 custom shortcuts. Open the command palette with ⌘K." },
  { value: "agents", title: "Agents", icon: <HzN.Icons.Bot />, meta: "Apollo Balanced", content: "Apollo asks before running commands and before writing outside the workspace." },
];

const NAV_STEPS: ReferenceStory[] = [
  {
    id: "accordion",
    component: "HzAccordion",
    w: 440,
    h: 252,
    bg: "surface",
    render: () => (
      <div className="p-5">
        <HzN.Accordion items={NAV_STEPS_ITEMS} defaultValue={["workspace"]} />
      </div>
    ),
  },
  {
    id: "accordion-card",
    component: "HzAccordion",
    w: 440,
    h: 276,
    bg: "canvas",
    render: () => (
      <div className="p-5">
        <HzN.Accordion items={NAV_STEPS_ITEMS} type="single" variant="card" defaultValue={["appearance"]} />
      </div>
    ),
  },
  {
    id: "stepper",
    component: "HzStepper",
    w: 600,
    h: 220,
    bg: "surface",
    render: () => (
      <div className="p-5">
        <HzN.Stepper
          defaultCurrent={1}
          steps={[
            { id: "repo", label: "Connect repository", description: "Pick where the code lives" },
            { id: "agent", label: "Configure agent", description: "Model and instructions" },
            { id: "permissions", label: "Review permissions", description: "What Apollo may touch" },
            { id: "launch", label: "Launch", description: "Start the first run" },
          ]}
        />
      </div>
    ),
  },
  {
    id: "progress-steps",
    component: "HzProgressSteps",
    w: 560,
    h: 88,
    bg: "surface",
    render: () => (
      <div className="p-5">
        <HzN.ProgressSteps
          steps={[
            { id: "deps", label: "Resolve dependencies", status: "done" },
            { id: "compile", label: "Compile", status: "done" },
            { id: "test", label: "Run tests", status: "active" },
            { id: "package", label: "Package", status: "pending" },
          ]}
        />
      </div>
    ),
  },
  {
    id: "progress-steps-vertical",
    component: "HzProgressSteps",
    w: 320,
    h: 240,
    bg: "surface",
    render: () => (
      <div className="p-5">
        <HzN.ProgressSteps
          orientation="vertical"
          steps={[
            { id: "build", label: "Build image", description: "2 min 14 s", status: "done" },
            { id: "push", label: "Push to registry", description: "38 s", status: "done" },
            { id: "migrate", label: "Run migrations", description: "Lock timeout on users", status: "error" },
            { id: "deploy", label: "Deploy", status: "pending" },
          ]}
        />
      </div>
    ),
  },
  {
    id: "empty-state",
    component: "HzEmptyState",
    w: 400,
    h: 260,
    bg: "surface",
    render: () => (
      <HzN.EmptyState
        icon={<HzN.Icons.Inbox />}
        title="No problems found"
        description="Run checks to analyze the project."
        actions={<HzN.Button variant="primary">Run checks</HzN.Button>}
      />
    ),
  },
  {
    id: "empty-state-sm",
    component: "HzEmptyState",
    w: 320,
    h: 168,
    bg: "surface",
    render: () => (
      <HzN.EmptyState size="sm" icon={<HzN.Icons.Search />} title="No results" description="Nothing matches “deploy”. Try another search." actions={null} />
    ),
  },
];
/* ---- end Navigation: Accordion, Stepper, ProgressSteps, EmptyState ---- */

/* ---- Navigation: Tree, TrackList, SessionList (ZgxNavigation.NavLists: HzTree, HzTrackList, HzSessionList) ---- */
import * as HzNL from "@horizonloop/ui";
import { useLayoutEffect, useRef } from "react";

/* The playground's `Hovered` wrapper: a pointer move over one row as the story mounts, so the glide's raised
 * highlight rests under it (the zgx story pins it with `highlighted`). Shot with reduced motion: it appears in place. */
function NavHovered(p: { row: string; children: JSX.Element }) {
  const ref = useRef<HTMLDivElement>(null);
  useLayoutEffect(() => {
    const row = ref.current?.querySelector(`[data-node-id="${p.row}"], [data-item-id="${p.row}"]`);
    row?.dispatchEvent(new PointerEvent("pointermove", { bubbles: true }));
  }, [p.row]);
  return <div ref={ref} className="contents">{p.children}</div>;
}

/* The web's Highlight (internal to horizon-ui: CommandPalette, SettingsLayout), its markup copied: a match semibold,
 * underlined 2px in the success colour, 2px under. Ranges 0-based, end exclusive. */
function NavMatch(p: { text: string; from: number; to: number }) {
  return (
    <>
      {p.text.slice(0, p.from)}
      <span className="font-semibold underline decoration-hz-success decoration-2 underline-offset-2">{p.text.slice(p.from, p.to)}</span>
      {p.text.slice(p.to)}
    </>
  );
}

const NAV_P = "kotlin-service/src/main/kotlin/com/horizonloop/billing";
/* Search hits: no icon (the native `showsIcons: false` is the web's empty `icon`), meta, a neutral sm badge. */
const NAV_HITS: HzNL.TreeNode[] = [
  { id: "invoice", label: <NavMatch text="InvoiceService.kt" from={0} to={7} />, icon: <></>, meta: "billing" },
  { id: "invoice-test", label: <NavMatch text="InvoiceServiceTest.kt" from={0} to={7} />, icon: <></>, meta: "test" },
  { id: "invoices", label: <NavMatch text="invoices.sql" from={0} to={7} />, icon: <></>, meta: "db",
    badge: <HzNL.Badge tone="neutral" size="sm">3</HzNL.Badge> },
  { id: "legacy", label: <NavMatch text="LegacyInvoice.kt" from={6} to={13} />, icon: <></>, status: "deleted" },
  { id: "archived", label: <NavMatch text="InvoiceArchive.kt" from={0} to={7} />, icon: <></>, disabled: true },
];
const NAV_PROJECTS: HzNL.TrackItem[] = [
  { id: "kotlin-service", label: "kotlin-service", description: "~/work/kotlin-service" },
  { id: "web-console", label: "web-console", description: "~/work/web-console" },
  { id: "billing-api", label: "billing-api", description: "~/work/billing-api" },
  { id: "data-pipeline", label: "data-pipeline", description: "~/work/data/pipeline" },
  { id: "design-system", label: "design-system", description: "~/dev/design-system" },
  { id: "infra", label: "infra", description: "~/work/infra" },
];
const NAV_MENU: HzNL.TrackItem[] = [
  { id: "open", label: "Open project", trailing: "⌘O" },
  { id: "recent", label: "Recent", description: "6 items" },
  { id: "clone", label: "Clone repository", trailing: "⌘⇧C" },
  { id: "close", label: "Close project", disabled: true },
];
/* The first four of the web's DEMO_SESSIONS. */
const NAV_SESSIONS: NonNullable<HzNL.SessionListProps["sessions"]> = [
  { id: "s1", title: "Move InvoiceService onto RateTable", status: "acting", updated: "now", branch: "rate-table-refactor", changes: { added: 42, removed: 31 } },
  { id: "s2", title: "Approve the ledger export change", status: "waiting", updated: "2m", branch: "ledger-export", changes: { added: 8, removed: 2 }, unread: true },
  { id: "s3", title: "Fix flaky currency rounding test", status: "error", updated: "14m", branch: "fix-rounding-test", changes: { added: 3, removed: 3 } },
  { id: "s4", title: "Document the RateTable cache", status: "done", updated: "1h", branch: "docs-rate-table", changes: { added: 64, removed: 0 } },
];

const NAV_LISTS: ReferenceStory[] = [
  {
    id: "tree",
    component: "HzTree",
    w: 280,
    h: 376,
    bg: "surface",
    /* The demo project, its open folders and selected file. */
    render: () => <NavHovered row={`${NAV_P}/PaymentGateway.kt`}><HzNL.Tree /></NavHovered>,
  },
  {
    id: "tree-flat",
    component: "HzTree",
    w: 280,
    h: 146,
    bg: "surface",
    render: () => (
      <HzNL.Tree nodes={NAV_HITS} defaultSelected="invoice-test" focused={false} indentGuides={false} aria-label="Results" />
    ),
  },
  {
    id: "track-list",
    component: "HzTrackList",
    w: 320,
    h: 232,
    bg: "surface",
    render: () => (
      <div className="p-2">
        <NavHovered row="billing-api"><HzNL.TrackList items={NAV_PROJECTS} defaultValue="kotlin-service" aria-label="Projects" /></NavHovered>
      </div>
    ),
  },
  {
    id: "track-list-dense",
    component: "HzTrackList",
    w: 240,
    h: 120,
    bg: "surface",
    render: () => (
      <div className="p-2">
        <HzNL.TrackList items={NAV_MENU} defaultValue="recent" dense aria-label="File" />
      </div>
    ),
  },
  {
    id: "session-list",
    component: "HzSessionList",
    w: 340,
    h: 280,
    bg: "surface",
    /* (Its New session button has a tooltip: HorizonProvider's tooltip provider, the page's theme kept, no fill.) */
    render: () => (
      <HzNL.HorizonProvider theme={PAGE_THEME()} className="bg-transparent">
        <div className="p-2">
          <NavHovered row="s3"><HzNL.SessionList sessions={NAV_SESSIONS} defaultValue="s1" /></NavHovered>
        </div>
      </HzNL.HorizonProvider>
    ),
  },
];
/* ---- end Navigation: Tree, TrackList, SessionList ---- */

/* ---- Display (ZgxDisplay): Badge, Avatar, FileIcon, StatusPill, ResourceChip, AttachmentChip, ProgressBar, Stat,
 * DeltaPill, Sparkline, Caret ---- */
import * as HzD from "@horizonloop/ui";

const D_ROW = "flex items-center gap-2 p-5";
const D_TONES = ["neutral", "accent", "success", "warning", "danger", "info", "ai"] as const;
const D_PEOPLE = [{ name: "Ada Lovelace" }, { name: "Grace Hopper" }, { name: "Alan Turing" }, { name: "Edsger Dijkstra" }, { name: "Barbara Liskov" }];
const D_SERIES = [12, 14, 13, 16, 15, 18, 17, 20, 19, 22, 21, 24, 23, 26, 25, 29];
const D_FALLING = [30, 28, 29, 26, 27, 24, 25, 22, 23, 20];
const D_SPARK = [4, 6, 5, 8, 7, 9, 8, 11, 10, 9, 12, 14, 13, 12, 15, 14, 17, 16, 19, 21];
const D_DOWN = [21, 19, 20, 16, 17, 14, 15, 12, 13, 9, 10, 8, 6, 7, 5];

function DisplayBadges(p: { variant: "soft" | "solid" | "outline"; size?: "sm" }) {
  return (
    <div className="flex items-center gap-2">
      {D_TONES.map((t) => (
        <HzD.Badge key={t} tone={t} variant={p.variant} size={p.size} icon={p.size ? <HzD.Icons.Sparkles /> : undefined}>
          {t[0].toUpperCase() + t.slice(1)}
        </HzD.Badge>
      ))}
    </div>
  );
}

/* AttachmentChip isn't exported by the library: its markup (components/ai/AttachmentChip.tsx) with the exported
 * FileIcon, at rest (the pop-in rests under reduced motion). */
function DisplayAttachment(p: { name: string; detail?: string; remove?: boolean }) {
  return (
    <span className={`inline-flex h-6 max-w-56 items-center gap-1.5 rounded-hz-key bg-hz-key text-hz-sm text-hz-fg shadow-hz-key ${p.remove ? "pl-2 pr-1" : "px-2"}`}>
      <HzD.FileIcon kind={HzD.fileKindFromName(p.name)} />
      <span className="truncate">{p.name}</span>
      {p.detail && <span className="shrink-0 text-hz-fg-subtle hz-tabular">{p.detail}</span>}
      {p.remove && (
        <span className="flex size-4 shrink-0 items-center justify-center rounded-full text-hz-fg-subtle">
          <HzD.Icons.Close aria-hidden="true" className="size-3" />
        </span>
      )}
    </span>
  );
}

const DISPLAY: ReferenceStory[] = [
  {
    id: "badge",
    component: "HzBadge",
    w: 560,
    h: 160,
    bg: "surface",
    render: () => (
      <div className="flex flex-col items-start gap-3 p-5">
        <DisplayBadges variant="soft" />
        <DisplayBadges variant="solid" />
        <DisplayBadges variant="outline" />
        <DisplayBadges variant="soft" size="sm" />
      </div>
    ),
  },
  {
    id: "avatar",
    component: "HzAvatar",
    w: 520,
    h: 80,
    bg: "surface",
    render: () => (
      <div className={D_ROW}>
        <HzD.Avatar name="Ada Lovelace" size={16} />
        <HzD.Avatar name="Grace Hopper" size={20} />
        <HzD.Avatar name="Alan Turing" size={24} status="online" />
        <HzD.Avatar name="Edsger Dijkstra" size={32} status="busy" />
        <HzD.Avatar name="Barbara Liskov" size={40} status="away" />
        <HzD.Avatar name="Claude" size={32} bot />
        <HzD.Avatar name="Linus" size={24} status="offline" />
        <HzD.AvatarStack people={D_PEOPLE} />
        <HzD.AvatarStack people={D_PEOPLE} max={4} size={32} />
      </div>
    ),
  },
  {
    id: "file-icon",
    component: "HzFileIcon",
    w: 400,
    h: 56,
    bg: "surface",
    render: () => (
      <div className={D_ROW}>
        {(["folder", "folder-open", "module", "test-folder", "image", "file", "ts", "kotlin", "html", "rust", "json", "python", "sql", "md", "swift", "docker"] as const).map((k) => (
          <HzD.FileIcon key={k} kind={k} />
        ))}
      </div>
    ),
  },
  {
    id: "status-pill",
    component: "HzStatusPill",
    w: 600,
    h: 136,
    bg: "surface",
    render: () => (
      <div className="flex flex-col items-start gap-3 p-5">
        <div className="flex gap-2">
          <HzD.StatusPill status="ok" label="Synced" detail="2m ago" />
          <HzD.StatusPill status="warning" label="Degraded" />
          <HzD.StatusPill status="error" label="Offline" detail="retrying" />
        </div>
        <div className="flex gap-2">
          <HzD.StatusPill status="ai" label="Agent" detail="planning" />
          <HzD.StatusPill status="idle" label="Idle" />
        </div>
      </div>
    ),
  },
  {
    id: "resource-chip",
    component: "HzResourceChip",
    w: 560,
    h: 64,
    bg: "surface",
    render: () => (
      <div className={D_ROW}>
        <HzD.ResourceChip name="payments-service" />
        <HzD.ResourceChip name="web-app" color="cat-1" />
        <HzD.ResourceChip name="Data Platform" color="cat-5" />
        <HzD.ResourceChip name="horizon-ui" monogram="H" color="cat-7" />
        <HzD.ResourceChip name="billing" color="cat-3" onClick={() => {}} />
      </div>
    ),
  },
  {
    id: "attachment-chip",
    component: "HzAttachmentChip",
    w: 600,
    h: 104,
    bg: "surface",
    render: () => (
      <div className="flex flex-col items-start gap-2 p-5">
        <div className="flex gap-2">
          <DisplayAttachment name="Main.kt" detail="1.2k" />
          <DisplayAttachment name="schema.sql" detail="860" />
          <DisplayAttachment name="screenshot.png" detail="248 KB" />
        </div>
        <div className="flex gap-2">
          <DisplayAttachment name="payments-reconciliation-report-2026.md" detail="84.2k" />
          <DisplayAttachment name="notes.txt" detail="2 KB" remove />
        </div>
      </div>
    ),
  },
  {
    id: "progress-bar",
    component: "HzProgressBar",
    w: 320,
    h: 128,
    bg: "surface",
    render: () => (
      <div className="flex flex-col gap-3 p-5">
        <HzD.ProgressBar value={62} size="xs" showValue={false} aria-label="Progress" />
        <HzD.ProgressBar value={62} showValue={false} aria-label="Progress" />
        <HzD.ProgressBar value={62} size="md" showValue={false} aria-label="Progress" />
        <HzD.ProgressBar value={40} tone="accent" showValue={false} aria-label="Progress" />
        <HzD.ProgressBar value={85} tone="success" showValue={false} aria-label="Progress" />
        <HzD.ProgressBar value={92} tone="danger" showValue={false} aria-label="Progress" />
        <HzD.ProgressBar value={30} tone="ai" showValue={false} aria-label="Progress" />
      </div>
    ),
  },
  {
    id: "progress-ring",
    component: "HzProgressRing",
    w: 320,
    h: 80,
    bg: "surface",
    render: () => (
      <div className="flex items-center gap-4 p-5">
        <HzD.ProgressRing value={72} />
        <HzD.ProgressRing value={40} size={40} tone="accent" />
        <HzD.ProgressRing value={85} tone="success" />
        <HzD.ProgressRing value={92} tone="danger" />
        <HzD.ProgressRing value={30} tone="ai" />
        <HzD.ProgressRing value={64} size={16} stroke={2} tone="warning">{null}</HzD.ProgressRing>
      </div>
    ),
  },
  {
    id: "stat",
    component: "HzStat",
    w: 680,
    h: 128,
    bg: "surface",
    render: () => (
      <div className="flex items-start gap-6 p-5">
        <HzD.Stat className="w-[200px]" label="Tokens today" value="184,203" delta={8.1} spark={D_SERIES} />
        <HzD.Stat className="w-[200px]" label="Latency" value="212" unit="ms" delta={-4.2} spark={D_FALLING} />
        <HzD.Stat className="w-[200px]" label="Agent runs" value="1,204" delta={12.4} tone="ai" icon={<HzD.Icons.Sparkles />} spark={D_SERIES} />
      </div>
    ),
  },
  {
    id: "delta-pill",
    component: "HzDeltaPill",
    w: 520,
    h: 60,
    bg: "surface",
    render: () => (
      <div className={D_ROW}>
        <HzD.DeltaPill value="1.2k" delta={12.4} />
        <HzD.DeltaPill value="$40" delta={-3.8} />
        <HzD.DeltaPill delta={0} />
        <HzD.DeltaPill delta={0.9} />
        <HzD.DeltaPill value="84" delta={5.2} tone="ai" />
        <HzD.DeltaPill delta={-1.5} tone="warning" />
      </div>
    ),
  },
  {
    id: "sparkline",
    component: "HzSparkline",
    w: 560,
    h: 120,
    bg: "surface",
    render: () => (
      <div className="flex flex-col gap-4 p-5">
        <div className="flex gap-4">
          <HzD.Sparkline data={D_SPARK} />
          <HzD.Sparkline data={D_SPARK} tone="success" />
          <HzD.Sparkline data={D_DOWN} tone="danger" area={false} />
          <HzD.Sparkline data={D_SPARK} tone="ai" />
        </div>
        <HzD.Sparkline data={D_DOWN} width="100%" height={24} tone="neutral" />
      </div>
    ),
  },
  {
    id: "caret",
    component: "HzCaret",
    w: 320,
    h: 60,
    bg: "surface",
    render: () => (
      /* Caret isn't exported by the library: its markup (components/ai/Caret.tsx) after md text. */
      <div className="p-5 text-hz-md text-hz-fg">
        The build passes on main
        <span aria-hidden="true" className="ml-0.5 inline-block h-4 w-0.5 translate-y-0.5 bg-hz-ai-2" />
      </div>
    ),
  },
];
/* ---- end Display ---- */

/* ---- Agent: Blueprint (ZgxBig.ZgxBlueprint: HzBlueprint) ---- */
import * as HzBP from "@horizonloop/ui";
/* horizon-ui's demo diagram (components/ai/fixtures.ts DEMO_BLUEPRINT, which the library doesn't export). */
const DEMO_BLUEPRINT: { title: string; nodes: HzBP.BlueprintNode[]; groups: HzBP.BlueprintGroup[]; edges: HzBP.BlueprintEdge[]; flows: HzBP.BlueprintFlow[] } = {
  title: "How a reply reaches the screen",
  groups: [
    { id: "host", label: "Agent host" },
    { id: "client", label: "Client app" },
    { id: "renderer", label: "Renderer", parent: "client" },
  ],
  nodes: [
    { id: "model", label: "Model", detail: "tool use", kind: "agent", group: "host" },
    { id: "sdk", label: "A2UI SDK", detail: "catalog", kind: "service", group: "host" },
    { id: "tools", label: "Tool server", detail: "MCP", kind: "external" },
    { id: "stream", label: "SSE stream", detail: "JSONL", kind: "stream" },
    { id: "processor", label: "Processor", detail: "messages", kind: "function", group: "renderer" },
    { id: "registry", label: "Registry", detail: "by type", kind: "service", group: "renderer" },
    { id: "data", label: "Data model", detail: "bindings", kind: "store", group: "client" },
    { id: "views", label: "HorizonUI", detail: "67 views", kind: "library", group: "client" },
  ],
  edges: [
    { from: "model", to: "sdk", label: "emit()" },
    { from: "sdk", to: "stream", label: "JSONL" },
    { from: "model", to: "tools", label: "call", kind: "async" },
    { from: "stream", to: "processor", label: "createSurface" },
    { from: "processor", to: "registry", label: "type" },
    { from: "registry", to: "views", label: "Question", kind: "dependency" },
    { from: "processor", to: "data", label: "update" },
    { from: "data", to: "stream", label: "userAction", kind: "async" },
  ],
  flows: [
    {
      id: "render", label: "Render a reply",
      steps: [
        { from: "model", to: "sdk", text: "The model answers with a tool call; the SDK turns it into A2UI messages." },
        { from: "sdk", to: "stream", text: "The SDK writes the messages to the stream, one JSON line each." },
        { from: "stream", to: "processor", text: "The processor takes the stream's message and opens a surface." },
        { from: "processor", to: "registry", text: "The registry finds each component's view by its type." },
        { from: "registry", to: "views", text: "HorizonUI draws the Question with its own view." },
      ],
    },
    {
      id: "answer", label: "Send an answer",
      steps: [
        { from: "processor", to: "data", text: "The user's pick is written to the bound path in the data model." },
        { from: "data", to: "stream", text: "The action goes back up the stream with the answer in its context." },
      ],
    },
  ],
};

/* gpui's release diagram (kitchensink fixtures.rs `release_blueprint`), the "your own diagram" story's. */
const RELEASE_BLUEPRINT: typeof DEMO_BLUEPRINT = {
  title: "From push to release",
  groups: [{ id: "ci", label: "CI runner" }, { id: "cloud", label: "Cloud" }],
  nodes: [
    { id: "push", label: "Git push", detail: "main", kind: "external" },
    { id: "agent", label: "Review agent", detail: "reads the diff", kind: "agent", group: "ci" },
    { id: "tests", label: "Test suite", detail: "./build test", kind: "function", group: "ci" },
    { id: "queue", label: "Deploy queue", detail: "FIFO", kind: "stream", group: "cloud" },
    { id: "db", label: "Releases", detail: "Postgres", kind: "store", group: "cloud" },
  ],
  edges: [
    { from: "push", to: "agent", label: "webhook", kind: "async" },
    { from: "agent", to: "tests", label: "run" },
    { from: "tests", to: "queue", label: "enqueue" },
    { from: "queue", to: "db", label: "record", kind: "dependency" },
  ],
  flows: [{ id: "release", label: "Ship a release", steps: [
    { from: "push", to: "agent", text: "A push wakes the review agent." },
    { from: "agent", to: "tests", text: "The agent runs the tests on the change." },
    { from: "tests", to: "queue", text: "A green run queues the deploy." },
  ] }],
};

/* The same specimens as gallery/stories/blueprint.luau: the Blueprint with the diagram's props (steps from 0 here,
 * from 1 there), in a p-4 column on the canvas. */
function BlueprintStory(p: { d?: typeof DEMO_BLUEPRINT; flow?: string; step: number; level?: string; height?: number }) {
  const d = p.d ?? DEMO_BLUEPRINT;
  return (
    <div className="p-4">
      <HzBP.Blueprint title={d.title} nodes={d.nodes} groups={d.groups} edges={d.edges} flows={d.flows}
        defaultFlow={p.flow} defaultStep={p.step} defaultLevel={p.level} height={p.height} />
    </div>
  );
}

const BLUEPRINT: ReferenceStory[] = [
  { id: "blueprint", component: "HzBlueprint", w: 816, h: 556, bg: "canvas", render: () => <BlueprintStory step={2} /> },
  { id: "blueprint-flow", component: "HzBlueprint", w: 816, h: 556, bg: "canvas",
    render: () => <BlueprintStory flow="answer" step={1} /> },
  { id: "blueprint-group", component: "HzBlueprint", w: 816, h: 562, bg: "canvas",
    render: () => <BlueprintStory step={2} level="client" /> },
  { id: "blueprint-narrow", component: "HzBlueprint", w: 390, h: 624, bg: "canvas",
    render: () => <BlueprintStory step={2} level="client" /> },
  { id: "blueprint-own", component: "HzBlueprint", w: 816, h: 436, bg: "canvas",
    render: () => <BlueprintStory d={RELEASE_BLUEPRINT} step={1} height={300} /> },
];
/* ---- end Agent: Blueprint ---- */

/* ---- Agent: cards (ZgxBig: HzQuestion, HzDecisionCard, HzReviewFinding) ---- */
/* horizon-ui's own components with the design previews' specimens (.design-sync/previews/Question.tsx,
 * DecisionCard.tsx, ReviewFinding.tsx): the demo content where they show it (no data props), in a 16-padded box
 * inside HorizonProvider (its `hz-root` type: the trade-offs' inline caption sits in a `text-hz-base` line, as in
 * an app). The reviews are cropped at 900, the harness window's height. */
import * as HzAC from "@horizonloop/ui";

const AC_NOOP = () => {};
function AcBox({ children }: { children: JSX.Element }) {
  return (
    <HzAC.HorizonProvider theme={PAGE_THEME()} className="bg-transparent">
      <div className="p-4">{children}</div>
    </HzAC.HorizonProvider>
  );
}
const AC_FLAG = [
  { id: "flag", label: "Behind a flag", description: "Roll out to 5 % first." },
  { id: "ship", label: "No flag, ship it", description: "One change, no cleanup later." },
];
const AC_ROUNDING = [
  {
    id: "bigdecimal", title: "Switch to BigDecimal", recommended: true, effort: "high" as const,
    description: "Store amounts as BigDecimal with HALF_EVEN rounding at the ledger boundary.",
    pros: ["Exact for every currency", "Matches the finance export"], cons: ["Touches 14 call sites"],
  },
  {
    id: "cents", title: "Keep cents as Long", effort: "medium" as const,
    description: "Convert to minor units once in RateTable and keep integer maths everywhere else.",
    pros: ["Fast and simple"], cons: ["Breaks for 3-decimal currencies"],
  },
  {
    id: "round", title: "Round on display only", effort: "low" as const,
    description: "Leave the stored values alone and round in the invoice template.",
    pros: ["No schema change"], cons: ["Ledger totals still drift"],
  },
];

const AGENT_CARDS: ReferenceStory[] = [
  { id: "question", component: "HzQuestion", w: 752, h: 666, bg: "canvas",
    render: () => <AcBox><HzAC.Question onReply={AC_NOOP} /></AcBox> },
  { id: "question-multiple", component: "HzQuestion", w: 752, h: 310, bg: "canvas",
    render: () => (
      <AcBox>
        <HzAC.Question
          multiple title="Which platforms get the fix first?" description="Recommend web and Android: 80 % of checkouts. Pick any."
          options={[{ id: "web", label: "Web", recommended: true }, { id: "android", label: "Android", recommended: true },
            { id: "ios", label: "iOS" }, { id: "desktop", label: "Desktop" }]}
          defaultValue={["web", "android"]} onSubmit={AC_NOOP}
        />
      </AcBox>
    ) },
  { id: "question-answered", component: "HzQuestion", w: 752, h: 100, bg: "canvas",
    render: () => (
      <AcBox>
        <HzAC.Question title="Ship the fix behind a feature flag?" options={AC_FLAG} value={["ship"]} status="answered" thread={[{ author: "You", text: "Ship it." }]} />
      </AcBox>
    ) },
  { id: "question-narrow", component: "HzQuestion", w: 390, h: 852, bg: "canvas",
    render: () => <AcBox><HzAC.Question onReply={AC_NOOP} /></AcBox> },
  { id: "question-tell-me-more", component: "HzQuestion", w: 752, h: 320, bg: "canvas",
    render: () => (
      <AcBox>
        <HzAC.Question
          title="Where should notes live?" description="Recommend SQLite: search stays fast past a few thousand notes."
          options={[{ id: "sqlite", label: "SQLite", recommended: true }, { id: "json", label: "JSON files" }]}
          allowMore defaultValue={["more"]} defaultMoreText="How much slower is search with JSON files at 5,000 notes?"
          morePlaceholder="What should the agent explain?" onSubmit={AC_NOOP}
        />
      </AcBox>
    ) },
  { id: "decision-card", component: "HzDecisionCard", w: 640, h: 390, bg: "canvas",
    render: () => <AcBox><HzAC.DecisionCard onConfirm={AC_NOOP} /></AcBox> },
  { id: "decision-card-other", component: "HzDecisionCard", w: 640, h: 370, bg: "canvas",
    render: () => (
      <AcBox>
        <HzAC.DecisionCard title="How should invoice amounts be rounded?" options={AC_ROUNDING} defaultValue="cents" onConfirm={AC_NOOP} />
      </AcBox>
    ) },
  { id: "review-finding", component: "HzReviewFinding", w: 752, h: 900, bg: "canvas",
    render: () => <AcBox><HzAC.ReviewFinding onApplyFix={AC_NOOP} onReply={AC_NOOP} onDismiss={AC_NOOP} onReopen={AC_NOOP} /></AcBox> },
  { id: "review-finding-narrow", component: "HzReviewFinding", w: 390, h: 900, bg: "canvas",
    render: () => <AcBox><HzAC.ReviewFinding onApplyFix={AC_NOOP} onReply={AC_NOOP} onDismiss={AC_NOOP} onReopen={AC_NOOP} /></AcBox> },
];
/* ---- end Agent: cards ---- */

/* ---- Agent: Review (ZgxBig.ZgxReview: HzDiffReview, HzWorkflowGraph, HzInsightCarousel) ---- */
import * as HzR from "@horizonloop/ui";
import type { DiffFile as HzRDiffFile, DiffHunk as HzRDiffHunk, CodeLine as HzRCodeLine } from "@horizonloop/ui";

/* horizon-ui's DEMO_DIFF (components/ai/fixtures.ts; not exported from the library), built as fixtures.ts builds it. */
const REVIEW_KT = (text: string): HzRCodeLine => HzR.highlight(text, "kotlin")[0] ?? { tokens: [] };
const REVIEW_ADD = (text: string): HzRCodeLine => ({ ...REVIEW_KT(text), diff: "add" });
const REVIEW_DEL = (text: string): HzRCodeLine => ({ ...REVIEW_KT(text), diff: "remove" });
const REVIEW_HUNK = (id: string, header: string, lines: HzRCodeLine[]): HzRDiffHunk => ({ id, header, lines });
const REVIEW_FILE = (path: string, hunks: HzRDiffHunk[]): HzRDiffFile => ({
  path, kind: "kotlin", hunks,
  added: hunks.reduce((n, h) => n + h.lines.filter((l) => l.diff === "add").length, 0),
  removed: hunks.reduce((n, h) => n + h.lines.filter((l) => l.diff === "remove").length, 0),
});
const REVIEW_DIFF = (): HzRDiffFile[] => [
  REVIEW_FILE("billing/InvoiceService.kt", [
    REVIEW_HUNK("h1", "@@ -10,6 +10,5 @@ class InvoiceService", [
      REVIEW_KT("class InvoiceService("),
      REVIEW_KT("    private val ledger: Ledger,"),
      REVIEW_DEL("    private val rates: Map<Currency, Rate>,"),
      REVIEW_DEL("    private val defaultRate: Rate = Rate.ONE,"),
      REVIEW_ADD("    private val rateTable: RateTable,"),
      REVIEW_KT(") {"),
      REVIEW_KT("    private val log = Logger.get<InvoiceService>()"),
    ]),
    REVIEW_HUNK("h2", "@@ -41,6 +40,8 @@ fun post", [
      REVIEW_KT("    fun post(invoice: Invoice): Receipt {"),
      REVIEW_DEL("        val rate = rates[invoice.currency] ?: defaultRate"),
      REVIEW_ADD("        val rate = rateTable.lookup(invoice.currency)"),
      REVIEW_ADD("            ?: throw MissingRateException(invoice.currency)"),
      REVIEW_KT("        val amount = invoice.total.convert(rate)"),
      REVIEW_DEL("        ledger.record(invoice, amount)"),
      REVIEW_DEL("        return Receipt(invoice.id, amount)"),
      REVIEW_ADD("        val entry = ledger.record(invoice, amount)"),
      REVIEW_ADD("        log.info(\"posted \" + invoice.id + \" at \" + rate.value)"),
      REVIEW_ADD("        return Receipt(invoice.id, entry.amount)"),
      REVIEW_KT("    }"),
    ]),
  ]),
  REVIEW_FILE("billing/RateTable.kt", [
    REVIEW_HUNK("h3", "@@ -4,6 +4,16 @@ class RateTable", [
      REVIEW_KT("    private val cache = HashMap<Currency, Rate>()"),
      REVIEW_KT(""),
      REVIEW_KT("    fun lookup(currency: Currency): Rate? {"),
      REVIEW_DEL("        return cache[currency]"),
      REVIEW_DEL("    }"),
      REVIEW_ADD("        cache[currency]?.let { return it }"),
      REVIEW_ADD("        val rate = source.fetch(currency) ?: return null"),
      REVIEW_ADD("        cache[currency] = rate"),
      REVIEW_ADD("        return rate"),
      REVIEW_ADD("    }"),
      REVIEW_ADD(""),
      REVIEW_ADD("    /** Rate for the pair, or throws when none is published. */"),
      REVIEW_ADD("    fun require(currency: Currency): Rate ="),
      REVIEW_ADD("        lookup(currency) ?: throw MissingRateException(currency)"),
      REVIEW_ADD(""),
      REVIEW_ADD("    /** Drops every cached rate, used when the feed reconnects. */"),
      REVIEW_ADD("    fun clear() = cache.clear()"),
      REVIEW_KT("}"),
    ]),
  ]),
];
/* Every hunk decided: the first accepted, the second rejected, the third accepted. */
function reviewDecided(): HzRDiffFile[] {
  const [a, b] = REVIEW_DIFF();
  return [
    { ...a, hunks: [{ ...a.hunks[0], status: "accepted" }, { ...a.hunks[1], status: "rejected" }] },
    { ...b, hunks: [{ ...b.hunks[0], status: "accepted" }] },
  ];
}

const REVIEW: ReferenceStory[] = [
  { id: "diff-review", component: "HzDiffReview", w: 640, h: 556, bg: "surface",
    render: () => <div className="p-4"><HzR.DiffReview files={[REVIEW_DIFF()[0]]} /></div> },
  { id: "diff-review-split", component: "HzDiffReview", w: 860, h: 540, bg: "surface",
    render: () => <div className="p-4"><HzR.DiffReview files={[REVIEW_DIFF()[0]]} defaultView="split" /></div> },
  { id: "diff-review-statuses", component: "HzDiffReview", w: 560, h: 268, bg: "surface",
    render: () => <div className="p-4"><HzR.DiffReview files={reviewDecided()} /></div> },
  /* The demo flow (DEMO_FLOW): the web component's own demo content. */
  { id: "workflow-graph", component: "HzWorkflowGraph", w: 540, h: 524, bg: "surface",
    render: () => <div className="p-4"><HzR.WorkflowGraph /></div> },
  /* The demo insights (DEMO_INSIGHTS), three a page. */
  { id: "insight-carousel", component: "HzInsightCarousel", w: 860, h: 240, bg: "surface",
    render: () => <div className="p-4"><HzR.InsightCarousel /></div> },
];
/* ---- end Agent: Review ---- */

/* ---- Inputs (ZgxInputs: HzCheckbox, HzRadioGroup, HzSlider, HzSearchField, HzTextArea, HzNumberField, HzTagInput,
 * HzFormField, HzFileDrop, HzParameterPanel, HzLink) ---- */
import * as HzI from "@horizonloop/ui";

const INPUT_COLUMN = "flex flex-col gap-3 p-5";
const whole = (v: number) => String(Math.round(v));

const INPUTS: ReferenceStory[] = [
  {
    id: "checkbox", component: "HzCheckbox", w: 360, h: 206, bg: "surface",
    render: () => (
      <div className={`${INPUT_COLUMN} items-start`}>
        <HzI.Checkbox>Optimize imports on the fly</HzI.Checkbox>
        <HzI.Checkbox defaultChecked>Format on save</HzI.Checkbox>
        <HzI.Checkbox defaultChecked="indeterminate">Select all files</HzI.Checkbox>
        <HzI.Checkbox defaultChecked description="Draw spaces and tabs as faint marks">Show whitespace</HzI.Checkbox>
        <HzI.Checkbox defaultChecked disabled>Sync settings</HzI.Checkbox>
      </div>
    ),
  },
  {
    id: "radio-group", component: "HzRadioGroup", w: 400, h: 220, bg: "surface",
    render: () => (
      <div className="flex flex-col items-start gap-6 p-5">
        <HzI.RadioGroup aria-label="Merge strategy" defaultValue="rebase" options={[
          { value: "merge", label: "Merge", description: "Keep every commit and add a merge commit" },
          { value: "rebase", label: "Rebase", description: "Replay commits on top of the target branch" },
          { value: "squash", label: "Squash and merge", description: "Combine all commits into one" },
        ]} />
        <HzI.RadioGroup aria-label="Density" orientation="horizontal" defaultValue="comfortable" options={[
          { value: "comfortable", label: "Comfortable" },
          { value: "compact", label: "Compact" },
          { value: "dense", label: "Dense", disabled: true },
        ]} />
      </div>
    ),
  },
  {
    id: "slider", component: "HzSlider", w: 360, h: 160, bg: "surface",
    render: () => (
      <div className="flex flex-col gap-4 p-5">
        <HzI.Slider defaultValue={[0.7]} aria-label="Temperature" />
        <HzI.Slider defaultValue={[1.4]} tone="ai" aria-label="Creativity" />
        <HzI.Slider defaultValue={[20, 80]} min={0} max={100} step={1} marks={[25, 50, 75]} format={whole} aria-label="Budget" />
        <HzI.Slider defaultValue={[0.4]} disabled aria-label="Top p" />
      </div>
    ),
  },
  {
    id: "search-field", component: "HzSearchField", w: 360, h: 206, bg: "surface",
    render: () => (
      <div className={INPUT_COLUMN}>
        <HzI.SearchField shortcut={["⌘", "K"]} />
        <HzI.SearchField defaultValue="rate table" />
        <HzI.SearchField placeholder="Filter files" size="sm" />
        <HzI.SearchField placeholder="Search everything" size="lg" />
      </div>
    ),
  },
  {
    id: "text-area", component: "HzTextArea", w: 360, h: 300, bg: "surface",
    render: () => (
      <div className={INPUT_COLUMN}>
        <HzI.TextArea placeholder="Describe the change…" />
        <HzI.TextArea placeholder="Commit message" defaultValue={"Fix the rate table's rounding\n\nRates now round half to even."} />
        <HzI.TextArea placeholder="Paste a stack trace" mono minRows={2} />
      </div>
    ),
  },
  {
    id: "number-field", component: "HzNumberField", w: 240, h: 214, bg: "surface",
    render: () => (
      <div className={INPUT_COLUMN}>
        <HzI.NumberField defaultValue={4} aria-label="Retries" />
        <HzI.NumberField defaultValue={16} unit="px" aria-label="Padding" />
        <HzI.NumberField defaultValue={0.5} step={0.1} max={1} aria-label="Opacity" />
        <HzI.NumberField defaultValue={8} max={8} disabled aria-label="Workers" />
      </div>
    ),
  },
  {
    id: "tag-input", component: "HzTagInput", w: 360, h: 186, bg: "surface",
    render: () => (
      <div className={INPUT_COLUMN}>
        <HzI.TagInput defaultValue={["frontend", "urgent"]} />
        <HzI.TagInput defaultValue={["backend", "infra", "docs", "bug", "feature", "design"]} />
        <HzI.TagInput defaultValue={[]} placeholder="Add reviewers…" />
      </div>
    ),
  },
  {
    id: "form-field", component: "HzFormField", w: 420, h: 284, bg: "surface",
    render: () => (
      <div className="flex flex-col gap-5 p-5">
        <HzI.FormField label="Branch name" hint="Lowercase, words joined by dashes" required>
          <HzI.TextField placeholder="feature/rate-table" />
        </HzI.FormField>
        <HzI.FormField label="Remote" message="No remote named upstream" validation="error">
          <HzI.TextField placeholder="origin" defaultValue="upstream" />
        </HzI.FormField>
        <HzI.FormField label="Timeout" hint="Seconds" message="Long timeouts slow CI down" validation="warning" orientation="horizontal">
          <HzI.TextField placeholder="30" defaultValue="600" />
        </HzI.FormField>
      </div>
    ),
  },
  {
    id: "file-drop", component: "HzFileDrop", w: 400, h: 404, bg: "surface",
    render: () => (
      <div className={INPUT_COLUMN}>
        <HzI.FileDrop title="Drop files to add context" hint="or click to browse · up to 20 MB" />
        <HzI.FileDrop title="Uploading report.pdf" hint="2.4 of 4 MB" status="uploading" progress={60} />
        <HzI.FileDrop title="report.pdf added" hint="4 MB" status="done" />
      </div>
    ),
  },
  /* The web's demo panel (ai/fixtures.ts DEMO_PARAMS), as the gallery story spells it out. */
  {
    id: "parameter-panel", component: "HzParameterPanel", w: 400, h: 344, bg: "canvas",
    render: () => <div className="p-5"><HzI.ParameterPanel /></div>,
  },
  /* Link inherits its size: the web root's text-hz-base (base.css .hz-root). */
  {
    id: "link", component: "HzLink", w: 520, h: 60, bg: "surface",
    render: () => (
      <div className="flex items-center gap-6 p-5 text-hz-base">
        <HzI.Link href="https://example.com/docs">Open documentation</HzI.Link>
        <HzI.Link href="https://example.com/status" muted>Status page</HzI.Link>
        <HzI.Link href="https://example.com/notes" external>Release notes</HzI.Link>
      </div>
    ),
  },
];
/* ---- end Inputs ---- */

/* ---- Agent: chat and agent state (ZgxAgent: HzChatThread, HzChatMessage, HzMarkdown, HzStreamedAnswer,
 * HzThoughtTrace, HzToolRun/HzToolRunGroup, HzPermissionPrompt, HzAgentStatus, HzContextMeter, HzTokenUsage,
 * HzPlanChecklist). The web components with explicit props, horizon-ui's demo data (components/ai/fixtures.ts) copied
 * as gallery/stories/agent_demo.luau has it, never the demo mode (it simulates). Wrapped in HorizonProvider for the
 * icon buttons' tooltips. ---- */
import * as HzA from "@horizonloop/ui";

const A_ANSWER = `I moved the rate handling in **InvoiceService.kt** onto \`RateTable\`. \`post()\` now fails fast when a rate is missing instead of falling back to 1.0.

### What changed

- Removed the inline rate map and the \`defaultRate\` fallback
- \`post()\` calls \`rateTable.lookup(currency)\` and throws \`MissingRateException\`
- Added a test for the missing-rate path

\`\`\`kotlin
fun post(invoice: Invoice): Receipt {
    val rate = rateTable.lookup(invoice.currency)
        ?: throw MissingRateException(invoice.currency)
    return ledger.record(invoice, rate)
}
\`\`\`

| File | Change |
|---|---|
| InvoiceService.kt | use RateTable |
| InvoiceServiceTest.kt | missing-rate test |

> A missing rate used to be silent. Check the ledger export before deploying.

Details are in the [rate table notes](https://docs.example.com/billing/rate-table).`;
const A_SOURCES = [
  { id: "1", title: "RateTable.kt", url: "https://docs.example.com/billing/rate-table" },
  { id: "2", title: "InvoiceServiceTest.kt", url: "https://docs.example.com/billing/invoice-service-test" },
];
const A_FOLLOW_UPS = ["Run InvoiceServiceTest", "Show the diff", "Update the other call sites"];
const A_SUGGESTIONS = [
  "Explain how InvoiceService posts a ledger entry",
  "Add a test for the missing-rate path",
  "Refactor RateTable to cache per currency pair",
  "Find call sites that still use defaultRate",
];
const A_STEPS: HzA.ThoughtStep[] = [
  { id: "read", label: "Reading InvoiceService.kt", detail: "214 lines, one hard-coded rate map", status: "done" },
  { id: "find", label: "Finding RateTable usages", detail: "3 call sites in billing/", status: "done" },
  { id: "plan", label: "Planning the edit", detail: "Replace the rate map with RateTable.lookup", status: "active" },
  { id: "tests", label: "Choosing tests to run", status: "pending" },
];
const A_REASONING =
  "InvoiceService.post() builds the rate map inline on every call. RateTable already caches lookups per currency pair, so the map can go. A missing rate should fail fast with a typed error instead of falling back to 1.0, which is what let the March ledger drift.";
const A_THOUGHT_SOURCES = [
  { title: "RateTable.kt", url: "https://docs.example.com/billing/rate-table" },
  { title: "Ledger drift postmortem", url: "https://docs.example.com/postmortems/ledger-drift" },
  { title: "Currency rounding rules" },
  { title: "InvoiceServiceTest.kt", url: "https://docs.example.com/billing/invoice-service-test" },
];
const A_TOOL_CALLS: HzA.ToolRunData[] = [
  {
    id: "t1", tool: "read_file", title: "Read InvoiceService.kt", status: "success", durationMs: 120,
    args: { path: "billing/InvoiceService.kt", lines: "1-214" },
    result: "class InvoiceService(\n    private val ledger: Ledger,\n    private val rateTable: RateTable,\n) {\n    fun post(invoice: Invoice): Receipt {", resultKind: "code",
  },
  {
    id: "t2", tool: "edit_file", title: "Edit InvoiceService.kt", status: "success", durationMs: 340,
    args: { path: "billing/InvoiceService.kt", replacements: 1 },
    result: "@@ InvoiceService.kt\n-    val rate = rates[invoice.currency] ?: defaultRate\n+    val rate = rateTable.lookup(invoice.currency)\n+        ?: throw MissingRateException(invoice.currency)", resultKind: "diff",
  },
  {
    id: "t3", tool: "bash", title: "./build test --only InvoiceServiceTest", status: "success", durationMs: 4200,
    args: { command: "./build test --only InvoiceServiceTest", cwd: "billing/" },
    result: "InvoiceServiceTest\n  posts a ledger entry ........ ok\n  missing rate throws ......... ok\n2 passed, 0 failed",
  },
];
const A_MESSAGES: HzA.ChatMessageData[] = [
  { id: "m1", role: "user", content: "Refactor InvoiceService to use RateTable and fail fast when a rate is missing.", attachments: [{ id: "a1", name: "InvoiceService.kt", kind: "kotlin", tokens: 1850 }], createdAt: "10:42" },
  {
    id: "m2", role: "assistant", model: "Apollo Deep", createdAt: "10:42",
    thinking: {
      variant: "steps", simulate: false, elapsedMs: 8000,
      steps: [
        { id: "read", label: "Reading InvoiceService.kt", status: "done" },
        { id: "find", label: "Finding RateTable usages", status: "done" },
        { id: "plan", label: "Planning the edit", status: "done" },
      ],
    },
    toolCalls: [
      { id: "t1", tool: "read_file", title: "Read InvoiceService.kt", status: "success", durationMs: 120 },
      { id: "t2", tool: "edit_file", title: "Edit InvoiceService.kt", status: "success", durationMs: 340 },
    ],
    content: A_ANSWER,
  },
];
const A_PLAN: HzA.PlanItem[] = [
  { id: "p1", label: "Read InvoiceService and its call sites", status: "done" },
  { id: "p2", label: "Replace the inline rate map with RateTable.lookup", status: "done", detail: "billing/InvoiceService.kt" },
  { id: "p3", label: "Throw MissingRateException when a rate is absent", status: "active", detail: "Editing post()" },
  { id: "p4", label: "Add a test for the missing-rate path", status: "pending" },
  { id: "p5", label: "Run InvoiceServiceTest", status: "pending" },
];
const A_NESTED: HzA.PlanItem[] = [
  { id: "p1", label: "Read InvoiceService and its call sites", status: "done" },
  {
    id: "p2", label: "Replace the inline rate map with RateTable.lookup", status: "active", detail: "billing/InvoiceService.kt",
    children: [
      { id: "p2a", label: "Remove defaultRate", status: "done" },
      { id: "p2b", label: "Keep the legacy map", status: "skipped" },
    ],
  },
  { id: "p3", label: "Run InvoiceServiceTest", status: "failed", detail: "1 test failed" },
  { id: "p4", label: "Update the other call sites", status: "pending" },
];
const A_HISTORY = [820, 940, 760, 1100, 1240, 980, 410, 360, 1180, 1320, 1450, 1210, 1560, 1420];
const A_BREAKDOWN: HzA.ContextBreakdown[] = [
  { label: "System", tokens: 6_000, tone: "cat-1" },
  { label: "Files", tokens: 52_000, tone: "cat-2" },
  { label: "Chat", tokens: 22_000, tone: "cat-3" },
  { label: "Tools", tokens: 4_200, tone: "cat-4" },
];
const A_ACTION: HzA.PermissionAction = {
  tool: "bash", summary: "Run the InvoiceService tests", command: "./build test --only InvoiceServiceTest", files: ["billing/InvoiceServiceTest.kt"], risk: "medium",
};
const A_DESCRIPTION = "The run checks the InvoiceService change. Nothing is written outside the workspace.";

function AgentPage({ children, className = "flex flex-col p-4" }: { children: JSX.Element | JSX.Element[]; className?: string }) {
  return (
    <HzA.HorizonProvider theme={PAGE_THEME()} className="h-full bg-transparent">
      <div className={className}>{children}</div>
    </HzA.HorizonProvider>
  );
}

const AGENT_CHAT: ReferenceStory[] = [
  {
    id: "chat-thread",
    component: "HzChatThread",
    w: 640,
    h: 560,
    bg: "surface",
    render: () => (
      <AgentPage className="flex h-full flex-col">
        <HzA.ChatThread messages={A_MESSAGES} />
      </AgentPage>
    ),
  },
  {
    id: "chat-thread-empty",
    component: "HzChatThread",
    w: 640,
    h: 360,
    bg: "surface",
    render: () => (
      <AgentPage className="flex h-full flex-col">
        <HzA.ChatThread messages={[]} suggestions={A_SUGGESTIONS} />
      </AgentPage>
    ),
  },
  {
    id: "chat-message",
    component: "HzChatMessage",
    w: 560,
    h: 470,
    bg: "surface",
    render: () => (
      <AgentPage className="flex flex-col gap-6 p-4">
        <HzA.ChatMessage message={{ id: "u", role: "user", content: "Can you make post() fail fast when a rate is missing?", attachments: [{ id: "a1", name: "InvoiceService.kt", kind: "kotlin", tokens: 1850 }], createdAt: "10:42" }} />
        <HzA.ChatMessage message={{ id: "s", role: "system", content: "Apollo Deep joined the session" }} />
        <HzA.ChatMessage message={{ id: "a", role: "assistant", model: "Apollo Deep", createdAt: "10:43", toolCalls: [{ id: "t1", tool: "read_file", title: "Read InvoiceService.kt", status: "success", durationMs: 120 }], content: "Done. `post()` now throws **MissingRateException** instead of falling back to 1.0." }} />
        <HzA.ChatMessage message={{ id: "e", role: "assistant", content: "", error: "The model is overloaded. Try again in a moment." }} onRetry={() => {}} />
      </AgentPage>
    ),
  },
  {
    id: "markdown",
    component: "HzMarkdown",
    w: 560,
    h: 600,
    bg: "surface",
    render: () => (
      <AgentPage>
        <HzA.Markdown source={A_ANSWER} />
      </AgentPage>
    ),
  },
  {
    id: "streamed-answer",
    component: "HzStreamedAnswer",
    w: 560,
    h: 248,
    bg: "surface",
    render: () => (
      <AgentPage className="flex flex-col gap-6 p-4">
        <HzA.StreamedAnswer content="I moved the rate handling onto `RateTable`. A missing rate now **fails" streaming simulate={false} />
        <HzA.StreamedAnswer content="Done: `post()` throws `MissingRateException` when a rate is absent." simulate={false} sources={A_SOURCES} followUps={A_FOLLOW_UPS} />
      </AgentPage>
    ),
  },
  {
    id: "thought-trace",
    component: "HzThoughtTrace",
    w: 560,
    h: 460,
    bg: "surface",
    render: () => (
      <AgentPage className="flex flex-col gap-5 p-4">
        <HzA.ThoughtTrace steps={A_STEPS} simulate={false} />
        <HzA.ThoughtTrace variant="reasoning" reasoning={A_REASONING} elapsedMs={12000} defaultCollapsed simulate={false} />
        <HzA.ThoughtTrace variant="search" sources={A_THOUGHT_SOURCES} elapsedMs={3000} simulate={false} />
      </AgentPage>
    ),
  },
  {
    id: "tool-run",
    component: "HzToolRun",
    w: 560,
    h: 520,
    bg: "surface",
    render: () => (
      <AgentPage className="flex flex-col gap-4 p-4">
        <HzA.ToolRunGroup calls={A_TOOL_CALLS} defaultOpen />
        <HzA.ToolRun call={A_TOOL_CALLS[0]} defaultOpen />
        <HzA.ToolRunGroup
          calls={[
            { id: "r1", tool: "search", title: "Search for defaultRate", status: "running" },
            { id: "r2", tool: "web", title: "Fetch currency table", status: "error", durationMs: 1800 },
          ]}
          defaultOpen={false}
        />
      </AgentPage>
    ),
  },
  {
    id: "permission-prompt",
    component: "HzPermissionPrompt",
    w: 560,
    h: 336,
    bg: "surface",
    render: () => (
      <AgentPage className="flex flex-col gap-4 p-4">
        <HzA.PermissionPrompt action={A_ACTION} description={A_DESCRIPTION} />
        <HzA.PermissionPrompt action={A_ACTION} description={A_DESCRIPTION} decided="allow-once" />
      </AgentPage>
    ),
  },
  {
    id: "agent-status",
    component: "HzAgentStatus",
    w: 480,
    h: 312,
    bg: "surface",
    render: () => (
      <AgentPage className="flex flex-col gap-4 p-4">
        <HzA.AgentStatus name="Apollo" state="acting" detail="Editing InvoiceService.kt" elapsedMs={84000} model="apollo-deep" />
        <HzA.AgentStatus name="Apollo" state="waiting" detail="Needs approval to run tests" />
        <HzA.AgentStatus name="Apollo" state="error" detail="Rate limited" model="apollo-deep" />
        <HzA.AgentStatus name="Apollo" state="done" elapsedMs={312000} />
        <HzA.AgentStatus name="Apollo" state="thinking" detail="Reading RateTable.kt" compact />
        <HzA.AgentStatus name="Apollo" state="idle" elapsedMs={5000} compact />
      </AgentPage>
    ),
  },
  {
    id: "context-meter",
    component: "HzContextMeter",
    w: 360,
    h: 216,
    bg: "surface",
    render: () => (
      <AgentPage className="flex flex-col gap-5 p-4">
        <HzA.ContextMeter used={84_200} limit={200_000} breakdown={A_BREAKDOWN} />
        <HzA.ContextMeter used={172_000} limit={200_000} />
        <div className="flex gap-2">
          <HzA.ContextMeter used={84_200} limit={200_000} compact />
          <HzA.ContextMeter used={172_000} limit={200_000} compact />
          <HzA.ContextMeter used={194_000} limit={200_000} compact />
        </div>
      </AgentPage>
    ),
  },
  {
    id: "token-usage",
    component: "HzTokenUsage",
    w: 416,
    h: 340,
    bg: "canvas",
    render: () => (
      <AgentPage>
        <HzA.TokenUsage input={1_240_000} output={182_000} cached={640_000} cost={18.42} period="Today" history={A_HISTORY} budget={50} />
      </AgentPage>
    ),
  },
  {
    id: "plan-checklist",
    component: "HzPlanChecklist",
    w: 560,
    h: 400,
    bg: "surface",
    render: () => (
      <AgentPage className="flex flex-col gap-6 p-4">
        <HzA.PlanChecklist title="Plan" items={A_NESTED} />
        <HzA.PlanChecklist title="Plan" items={A_PLAN} variant="capsules" />
      </AgentPage>
    ),
  },
];
/* ---- end Agent: chat and agent state ---- */

import { FEEDBACK_DATA } from "./feedback_data"; // Feedback/Data
import { OVERLAYS } from "./overlays"; // Overlays
import { WEB_INPUTS } from "./web_inputs"; // Web inputs
import { WEB_DATA } from "./web_data"; // Web data
import { WEB_OVERLAYS } from "./web_overlays"; // Web overlays
import { A2UI } from "./a2ui"; // A2UI
import { OPENUI } from "./openui"; // OpenUI

export const STORIES: ReferenceStory[] = [
  {
    id: "depth",
    component: "hzDepth",
    w: 640,
    h: 184,
    bg: "surface",
    render: () => (
      <div className="flex flex-col items-start gap-6 p-5">
        <Tray>
          <span className="hz-key rounded-hz-key size-hz-key" />
          <span className="hz-key rounded-hz-key size-hz-key" />
          <Groove />
          <span className="hz-key rounded-hz-key size-hz-key" />
          <span className="hz-key rounded-hz-key size-hz-key" data-pressed="true" />
        </Tray>
        <div className="flex items-center gap-4">
          <span className="hz-well rounded-hz-field block h-hz-field w-40" />
          <span className="block h-16 w-30 rounded-hz-card bg-hz-raised shadow-hz-2" />
          <span className="block h-16 w-30 rounded-hz-card bg-hz-inset shadow-hz-inset" />
          <span className="block h-16 w-30 rounded-hz-card bg-hz-surface shadow-hz-1" />
        </div>
      </div>
    ),
  },
  ...CONTROLS,
  ...STRUCTURE,
  ...COMPOSITE,
  ...SHELL,
  ...NAV_TABS,
  ...NAV_BARS,
  ...NAV_STEPS,
  ...DISPLAY,
  ...NAV_LISTS,
  ...BLUEPRINT, // Agent: Blueprint
  ...AGENT_CARDS, // Agent: cards
  ...REVIEW, // Agent: Review
  ...AGENT_CHAT, // Agent: chat and agent state
  ...INPUTS, // Inputs
  ...FEEDBACK_DATA, // Feedback/Data (tools/references/feedback_data.tsx)
  ...OVERLAYS, // Overlays (tools/references/overlays.tsx)
  ...WEB_INPUTS, // Web inputs (tools/references/web_inputs.tsx)
  ...WEB_DATA, // Web data (tools/references/web_data.tsx)
  ...WEB_OVERLAYS, // Web overlays (tools/references/web_overlays.tsx)
  ...A2UI, // A2UI (tools/references/a2ui.tsx)
  ...OPENUI, // OpenUI (tools/references/openui.tsx)
];
