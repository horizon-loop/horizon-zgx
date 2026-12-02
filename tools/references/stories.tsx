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
];
