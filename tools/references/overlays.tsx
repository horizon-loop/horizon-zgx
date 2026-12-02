/* Overlays (ZgxOverlays) web references: HzKbd, HzKey, HzSpinner/HzLiveDot, HzTooltip, HzPopover, HzDialog, HzMenu,
 * HzCommandPalette, HzModelPicker, HzSelect, HzSplitButton, HzButtonGroup/HzToggleButton, each the specimen its zgx
 * story (gallery/stories/<module>.luau) shows. Open overlays are the web components opened in place (portalled under
 * the story's box) where they can be; the menu, the tooltip bubble and the popover panel are composed from the
 * components' own classes (inputs/list.ts, Tooltip.tsx, Popover.tsx SURFACE), since their Radix content only renders
 * anchored to a trigger. Listed in stories.tsx's STORIES. */
import { useState } from "react";
import type { JSX } from "react";
import * as HzO from "@horizonloop/ui";
import type { ReferenceStory } from "./stories";

/* The page's theme, for HorizonProvider: a Portal re-wraps what it portals in the provider's theme. */
const theme = () => (document.documentElement.getAttribute("data-hz-theme") === "dark" ? "dark" : "light");

const SDK_OPTIONS = [
  { value: "runtime-21", label: "Runtime 21 · LTS" },
  { value: "runtime-17", label: "Runtime 17 · LTS" },
  { value: "native-image", label: "Native image" },
  { value: "native-preview", label: "Native preview", disabled: true },
];

const MODELS = [
  { id: "apollo-deep", name: "Apollo Deep", description: "Hardest refactors and long investigations", context: "200K", badge: "Most capable", speed: 1 as const, intelligence: 3 as const },
  { id: "apollo-balanced", name: "Apollo Balanced", description: "Everyday edits, reviews and tests", context: "200K", speed: 2 as const, intelligence: 2 as const },
  { id: "apollo-fast", name: "Apollo Fast", description: "Quick questions and small fixes", context: "128K", badge: "Fastest", speed: 3 as const, intelligence: 1 as const },
];

/* inputs/list.ts (TRAY, MENU_ROW, MENU_ROW_DANGER, GROUP_LABEL) and Menu.tsx (SLOT, SHORTCUT, SEPARATOR), as literals. */
const ROW = "relative flex cursor-default select-none items-center rounded-hz-key outline-none h-hz-list-row gap-2 px-2.5 text-hz-md";
const SLOT = "flex size-4 shrink-0 items-center justify-center";
const SHORTCUT = "ml-auto pl-6 font-hz-mono text-hz-sm text-hz-fg-subtle";
const SEPARATOR = "h-px bg-hz-groove mx-2.5 my-[8.5px]";

function MenuRow(p: { icon?: JSX.Element; label: string; shortcut?: string; sub?: boolean; danger?: boolean; check?: boolean; lit?: boolean }) {
  return (
    <div className={`${ROW} ${p.danger ? "text-hz-danger-fg" : "text-hz-fg"} ${p.lit ? "bg-hz-key shadow-hz-key" : ""}`}>
      <span className={`${SLOT} ${p.icon && !p.danger ? "text-hz-fg-muted" : ""}`}>{p.check ? <HzO.Icons.Check className="size-4 text-hz-fg" /> : p.icon}</span>
      <span className="min-w-0 flex-1 truncate">{p.label}</span>
      {p.shortcut && <span className={SHORTCUT}>{p.shortcut}</span>}
      {p.sub && <HzO.Icons.ChevronRight className="size-4 shrink-0 text-hz-fg-subtle" />}
    </div>
  );
}

/* The web Dialog open in the story's box (non-modal, portalled into a transformed box), as SheetStory. */
function DialogStory() {
  const [box, setBox] = useState<HTMLDivElement | null>(null);
  /* (The portal re-wraps in the provider's theme: light without one.) */
  return (
    <HzO.HorizonProvider theme={theme()} className="h-full bg-transparent">
    <div ref={setBox} className="relative h-full w-full overflow-hidden [transform:translateZ(0)]">
      {box && (
        <HzO.Dialog
          open
          modal={false}
          trigger={null}
          container={box}
          size="sm"
          title="Rename file"
          description="Update references in 4 files."
          footer={<><HzO.Button variant="ghost">Cancel</HzO.Button><HzO.Button variant="primary">Rename</HzO.Button></>}
        >
          <HzO.FormField label="New name"><HzO.TextField defaultValue="invoice-service.ts" /></HzO.FormField>
        </HzO.Dialog>
      )}
    </div>
    </HzO.HorizonProvider>
  );
}

export const OVERLAYS: ReferenceStory[] = [
  {
    id: "kbd", component: "HzKbd", w: 300, h: 66, bg: "surface",
    render: () => (
      <div className="flex items-center gap-4 p-5">
        <HzO.Kbd keys={["⌘", "K"]} />
        <HzO.Kbd keys={["⇧", "⌘", "P"]} />
        <HzO.Kbd size="md" keys={["↵"]} />
        <HzO.Kbd size="md" keys={["⌘K"]} />
      </div>
    ),
  },
  {
    id: "key", component: "HzKey", w: 380, h: 80, bg: "surface",
    render: () => (
      <HzO.HorizonProvider theme={theme()} className="flex items-center gap-3 bg-transparent p-5">
        <HzO.Key icon={<HzO.Icons.Pointer />} label="Select" />
        <HzO.Key icon={<HzO.Icons.Grid />} label="Grid" defaultPressed />
        <HzO.Key icon={<HzO.Icons.Pointer />} label="Select" size="sm" />
        <HzO.Key icon={<HzO.Icons.Pointer />} label="Select" shape="round" look="ghost" state="hover" />
        <HzO.Key icon={<HzO.Icons.Grid />} label="Grid" shape="round" look="ghost" defaultPressed />
        <HzO.Key icon={<HzO.Icons.Sparkles />} label="Assist" tone="ai" live="ai" />
      </HzO.HorizonProvider>
    ),
  },
  {
    id: "spinner", component: "HzSpinner, HzLiveDot", w: 260, h: 60, bg: "surface",
    render: () => (
      <div className="flex items-center gap-4 p-5 text-hz-fg">
        <HzO.Spinner />
        <HzO.Spinner tone="accent" />
        <HzO.Spinner tone="ai" />
        <HzO.Spinner size={20} />
        <span className="hz-live-dot" />
        <span className="hz-live-dot-ai" />
      </div>
    ),
  },
  {
    /* Tooltip.tsx's content classes: the bubble as Radix shows it. */
    id: "tooltip", component: "HzTooltip", w: 280, h: 70, bg: "surface",
    render: () => (
      <div className="flex items-start gap-4 p-5">
        <div className="inline-flex items-center gap-2 rounded-hz-control bg-hz-tooltip px-2.5 py-1.5 text-hz-sm text-hz-tooltip-fg shadow-hz-3">
          Run tests
          <span className="inline-flex gap-0.5 font-hz-mono opacity-60"><span>⌘</span><span>R</span></span>
        </div>
        <div className="inline-flex items-center gap-2 rounded-hz-control bg-hz-tooltip px-2.5 py-1.5 text-hz-sm text-hz-tooltip-fg shadow-hz-3">Settings</div>
      </div>
    ),
  },
  {
    /* Popover.tsx's content: `p-3 text-hz-md` on SURFACE, `width` 280. */
    id: "popover", component: "HzPopover", w: 320, h: 150, bg: "surface",
    render: () => (
      <div className="flex flex-col items-start p-5">
        <div className="w-[280px] rounded-hz-card bg-hz-overlay p-3 text-hz-md text-hz-fg shadow-hz-3">
          <div className="flex flex-col gap-3">
            <p className="text-hz-fg-muted">Show only the issues assigned to you.</p>
            <div className="flex justify-end gap-2">
              <HzO.Button variant="ghost" size="sm">Reset</HzO.Button>
              <HzO.Button variant="primary" size="sm">Apply</HzO.Button>
            </div>
          </div>
        </div>
      </div>
    ),
  },
  { id: "dialog", component: "HzDialog", w: 600, h: 340, bg: "canvas", render: () => <DialogStory /> },
  {
    /* Menu.tsx DEFAULT_MENU_ITEMS in MenuPanel's tray, the first row under the raised highlight. */
    id: "menu", component: "HzMenu, HzDropdownMenu", w: 300, h: 310, bg: "surface",
    render: () => (
      <div className="flex flex-col items-start p-5">
        <div className="hz-tray min-w-[240px] rounded-hz-tray p-2 text-hz-fg">
          <MenuRow lit icon={<HzO.Icons.Copy />} label="Copy path" shortcut="⌘⇧C" />
          <MenuRow icon={<HzO.Icons.Link />} label="Copy link" />
          <MenuRow icon={<HzO.Icons.ExternalLink />} label="Open in new window" />
          <MenuRow icon={<HzO.Icons.Edit />} label="Edit" sub />
          <div className={SEPARATOR} />
          <MenuRow check label="Wrap lines" />
          <div className={SEPARATOR} />
          <MenuRow icon={<HzO.Icons.Trash />} label="Delete" danger />
        </div>
      </div>
    ),
  },
  {
    id: "command-palette", component: "HzCommandPalette", w: 600, h: 588, bg: "canvas",
    render: () => <div className="flex flex-col items-start p-5"><HzO.CommandPalette inline hotkey={false} /></div>,
  },
  {
    id: "command-palette-query", component: "HzCommandPalette", w: 600, h: 400, bg: "canvas",
    render: () => <div className="flex flex-col items-start p-5"><HzO.CommandPalette inline hotkey={false} defaultQuery="rate" /></div>,
  },
  {
    /* Opened in place: the popover portalled 6 under its trigger, pinned to its side. */
    id: "model-picker", component: "HzModelPicker", w: 360, h: 330, bg: "surface",
    render: () => (
      <HzO.HorizonProvider theme={theme()} className="flex flex-col items-start bg-transparent p-5">
        <HzO.ModelPicker models={MODELS} defaultValue="apollo-deep" defaultOpen avoidCollisions={false} />
      </HzO.HorizonProvider>
    ),
  },
  {
    id: "select", component: "HzSelect", w: 520, h: 74, bg: "surface",
    render: () => (
      <div className="flex gap-3 p-5">
        <div className="w-[220px]"><HzO.Select options={SDK_OPTIONS} placeholder="Select SDK" /></div>
        <div className="w-[220px]"><HzO.Select options={SDK_OPTIONS} defaultValue="runtime-21" /></div>
      </div>
    ),
  },
  {
    id: "select-open", component: "HzSelect", w: 300, h: 250, bg: "surface",
    render: () => (
      <HzO.HorizonProvider theme={theme()} className="flex flex-col bg-transparent p-5">
        <div className="w-[260px]"><HzO.Select options={SDK_OPTIONS} defaultValue="runtime-21" defaultOpen /></div>
      </HzO.HorizonProvider>
    ),
  },
  {
    id: "split-button", component: "HzSplitButton", w: 300, h: 70, bg: "surface",
    render: () => (
      <HzO.HorizonProvider theme={theme()} className="flex items-center gap-3 bg-transparent p-5">
        <HzO.SplitButton>Run tests</HzO.SplitButton>
        <HzO.SplitButton variant="secondary">Deploy</HzO.SplitButton>
      </HzO.HorizonProvider>
    ),
  },
  {
    id: "button-group", component: "HzButtonGroup, HzToggleButton", w: 300, h: 162, bg: "surface",
    render: () => (
      <div className="flex flex-col items-start gap-4 p-5">
        <HzO.ButtonGroup><HzO.Button>Day</HzO.Button><HzO.Button>Week</HzO.Button><HzO.Button>Month</HzO.Button></HzO.ButtonGroup>
        <HzO.ButtonGroup attached><HzO.Button>Day</HzO.Button><HzO.Button>Week</HzO.Button><HzO.Button>Month</HzO.Button></HzO.ButtonGroup>
        <HzO.ButtonGroup attached>
          <HzO.ToggleButton defaultPressed>Bold</HzO.ToggleButton>
          <HzO.ToggleButton>Italic</HzO.ToggleButton>
          <HzO.ToggleButton>Underline</HzO.ToggleButton>
        </HzO.ButtonGroup>
      </div>
    ),
  },
];
