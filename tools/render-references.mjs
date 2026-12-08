/* Renders the web references: docs/reference/<story-id>-<theme>.png (2x) and docs/reference/manifest.json.
 *
 * Usage: node tools/render-references.mjs [--list] [<story-id>...]
 *   (no args)    every story in tools/references/stories.tsx, light and dark; reference PNGs no story produces are
 *                deleted
 *   <story-id>   only these stories (the manifest keeps the others' entries)
 *   --list       print the stories (id, component, CSS size, background) and render nothing
 *
 * Each story is the gallery story of the same id (gallery/stories/*.luau) built from horizon-ui's own components and
 * utilities, alone in a box of its CSS size on its background colour (tools/references/main.tsx). Shot at
 * deviceScaleFactor 2 with reduced motion, as horizon-native's and horizon-gpui's references are, so entry
 * animations and loops are at rest.
 *
 * Source: the web library next to this repo (../horizon-ui, or HORIZON_UI_DIR) with its node_modules (vite,
 * @vitejs/plugin-react, tailwindcss, playwright). Nothing is written into it: its stylesheet is rebuilt from src/
 * into a temp dir (with tools/references/ added to Tailwind's sources), the page is built there and served with
 * `vite preview` on a free port, stopped at exit. Chromium: CHROMIUM_PATH (default /Applications/Chromium.app),
 * else Playwright's own.
 *
 * The manifest also names each story's horizon-gpui kitchensink counterpart (GPUI below), for the report sheets
 * (tools/compare.py shows it beside, unscored).
 */
import { createRequire } from "node:module";
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { createServer } from "node:net";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";

const HERE = import.meta.dirname;
const ROOT = resolve(HERE, "..");
const PAGES = join(HERE, "references");
const OUT = join(ROOT, "docs/reference");
const WEB = resolve(process.env.HORIZON_UI_DIR ?? join(ROOT, "../horizon-ui"));
const CHROMIUM = process.env.CHROMIUM_PATH ?? "/Applications/Chromium.app/Contents/MacOS/Chromium";
const THEMES = ["light", "dark"];
/* The locale A2UI's DateTimeInput (a browser date input) formats in: `24.12.2026`. Pinned so references don't follow the
 * machine; the harness pins the gallery to the same (harness/src/lib.rs `LOCALE`). German, not English: on macOS
 * Chromium formats in the system's own locale, region settings and all, when the asked-for language is the system's. */
const LOCALE = "de-DE";

/* Each story's horizon-gpui kitchensink counterpart (`kitchensink shot <Component/Story>`), where one exists: shown
 * beside the web and zgx shots in the report sheets, never scored (the web is the reference; GPUI sits 1 to 5% off
 * it). Not the same specimen: the closest story of the same component. */
const GPUI = {
  depth: "Tray/ToolbarTray",
  // Controls.
  "button-variants": "Button/Variants",
  "button-sizes": "Button/Sizes",
  "button-states": "Button/States",
  "icon-button": "IconButton/Variants",
  "segmented-control": "SegmentedControl/Sizes",
  chip: "ToggleButton/OffAndOn",
  tag: "Badge/Soft",
  switch: "Switch/Sizes",
  "text-field": "TextField/Sizes",
  // Structure (list, labels, titles and bars have no GPUI counterpart).
  "card-elevations": "Card/Elevations",
  "card-footer": "Card/Interactive",
  // Composite (the sheet's GPUI stories are viewport shots).
  sheet: "Sheet/Right",
  toast: "Toaster/Stack",
  "prompt-composer": "PromptComposer/Resting",
  "action-bar": "ActionBar/Default",
  "code-block": "CodeBlock/Default",
  "code-block-diff": "CodeBlock/Diff",
  // Shell (ZgxShell).
  groove: "Groove/VerticalInTray",
  "split-pane": "SplitPane/Horizontal",
  "title-bar": "TitleBar/MacIdle",
  "title-bar-windows": "TitleBar/WindowsBuilding",
  "run-control": "RunControl/Statuses",
  "dock-bar": "DockBar/LeftAndRight",
  "dock-panel": "DockPanel/ConsoleWithTabs",
  "editor-tabs": "EditorTabs/DirtyPreviewPinned",
  "path-bar": "PathBar/Default",
  "status-bar": "StatusBar/Default",
  "problems-list": "ProblemsList/GroupedByFile",
  "problems-list-flat": "ProblemsList/FlatEverySeverity",
  "settings-layout": "SettingsLayout/ApolloModels",
  "code-editor": "CodeEditor/DiffAndErrorLens",
  terminal: "Terminal/AnsiOutput",
  "app-frame": "AppFrame/Defaults",
  "status-bar-progress": "StatusBar/Progress",
  // end Shell
  // Navigation (ZgxNavigation.NavTabs).
  "tabs-pill": "Tabs/Pill",
  "tabs-underline": "Tabs/Underline",
  "tabs-sizes": "Tabs/DarkTheme",
  "tabs-closable": "Tabs/ClosableEditorTabs",
  breadcrumbs: "Breadcrumbs/Sizes",
  "breadcrumbs-collapsed": "Breadcrumbs/Default",
  // end Navigation (NavTabs)
  // Navigation (ZgxNavigation.NavBars).
  tray: "Tray/ToolbarTray",
  toolbar: "Toolbar/CanvasTools",
  "toolbar-sm": "Toolbar/Compact",
  sidebar: "Sidebar/NestedProjects",
  "sidebar-collapsed": "Sidebar/CollapsedRail",
  // end Navigation (NavBars)
  // Navigation (ZgxNavigation.NavSteps).
  accordion: "Accordion/Plain",
  "accordion-card": "Accordion/CardSingle",
  stepper: "Stepper/Default",
  "progress-steps": "ProgressSteps/Horizontal",
  "progress-steps-vertical": "ProgressSteps/Vertical",
  "empty-state": "EmptyState/WithActions",
  "empty-state-sm": "EmptyState/NoResults",
  // end Navigation (NavSteps)
  // Display (ZgxDisplay; attachment chips and the caret have no GPUI story).
  badge: "Badge/Soft",
  avatar: "Avatar/Sizes",
  "file-icon": "FileIcon/Languages",
  "status-pill": "StatusPill/Statuses",
  "resource-chip": "ResourceChip/Colors",
  "progress-bar": "ProgressBar/Tones",
  "progress-ring": "ProgressRing/Tones",
  stat: "Stat/WithSparkline",
  "delta-pill": "DeltaPill/BySign",
  sparkline: "Sparkline/Tones",
  // end Display
  // Navigation (ZgxNavigation.NavLists).
  tree: "Tree/ProjectTree",
  "tree-flat": "Tree/UnfocusedSelection",
  "track-list": "TrackList/Projects",
  "track-list-dense": "TrackList/Dense",
  "session-list": "SessionList/Selected",
  // end Navigation (NavLists)
  // Agent: Blueprint (ZgxBig.ZgxBlueprint).
  blueprint: "Blueprint/Wide",
  "blueprint-flow": "Blueprint/Wide",
  "blueprint-group": "Blueprint/GroupOpened",
  "blueprint-narrow": "Blueprint/PhoneOneLevel",
  "blueprint-own": "Blueprint/YourOwnDiagram",
  // end Agent: Blueprint
  // Agent: Review (ZgxBig.ZgxReview).
  "diff-review": "DiffReview/Unified",
  "diff-review-split": "DiffReview/Split",
  "diff-review-statuses": "DiffReview/HunkStatuses",
  "workflow-graph": "WorkflowGraph/Vertical",
  "insight-carousel": "InsightCarousel/PageOne",
  // end Agent: Review
  // Agent: cards (ZgxBig).
  question: "Question/OneAnswer",
  "question-multiple": "Question/SeveralAnswers",
  "question-answered": "Question/Answered",
  "question-narrow": "Question/Phone",
  "decision-card": "DecisionCard/Recommended",
  "decision-card-other": "DecisionCard/AnotherOptionSelected",
  "review-finding": "ReviewFinding/Blocker",
  "review-finding-narrow": "ReviewFinding/Phone",
  // end Agent: cards
  // Inputs (ZgxInputs).
  checkbox: "Checkbox/States",
  "radio-group": "RadioGroup/Vertical",
  slider: "Slider/RangeAndMarks",
  "search-field": "SearchField/Sizes",
  "text-area": "TextArea/Default",
  "number-field": "NumberField/States",
  "tag-input": "TagInput/Default",
  "form-field": "FormField/Validation",
  "file-drop": "FileDrop/Progress",
  "parameter-panel": "ParameterPanel/Generation",
  link: "Link/Variants",
  // end Inputs
  // Feedback/Data (ZgxFeedbackData)
  banner: "Banner/Default",
  "inline-alert": "InlineAlert/Default",
  "error-card": "ErrorCard/Default",
  "data-grid": "DataGrid/SortedWithSelection",
  "resource-table": "ResourceTable/Resources",
  // end Feedback/Data
  // Agent: chat and agent state (ZgxAgent; tool runs, the permission prompt, agent status and plan have none).
  "chat-thread": "ChatThread/Conversation",
  "chat-thread-empty": "ChatThread/EmptyState",
  "chat-message": "ChatMessage/ErrorWithRetry",
  markdown: "Markdown/Answer",
  "streamed-answer": "StreamedAnswer/ShortWithCitations",
  "thought-trace": "ThoughtTrace/StepsInProgress",
  "context-meter": "ContextMeter/Levels",
  "token-usage": "TokenUsage/Today",
  // end Agent: chat and agent state
  // Overlays (ZgxOverlays).
  kbd: "Kbd/Sizes",
  key: "Key/SizesAndShapes",
  spinner: "Spinner/Tones",
  tooltip: "Tooltip/WithShortcutBelow",
  popover: "Popover/Default",
  dialog: "Dialog/RenameFile",
  menu: "DropdownMenu/Default",
  "command-palette": "CommandPalette/EmptyQueryGrouped",
  "command-palette-query": "CommandPalette/QueryWithMatches",
  "model-picker": "ModelPicker/Open",
  select: "Select/Default",
  "select-open": "Select/Open",
  "split-button": "SplitButton/Variants",
  "button-group": "ButtonGroup/Attached",
  // end Overlays
  // Web inputs (ZgxWebInputs).
  combobox: "Combobox/Default",
  "combobox-open": "Combobox/Open",
  "inline-edit": "InlineEdit/Default",
  "inline-suggestion": "InlineSuggestion/SecondOfThree",
  "shortcut-input": "ShortcutInput/Default",
  "color-swatch-picker": "ColorSwatchPicker/States",
  pagination: "Pagination/Positions",
  counter: "Counter/Tones",
  // end Web inputs
  // Web data (ZgxWebData).
  stack: "Stack/BuildSummary",
  "stack-gaps": "Stack/Gaps",
  "inline-justify": "Inline/Justify",
  "inline-wrap": "Inline/Wrap",
  "inline-icons": "Inline/IconAndLabel",
  divider: "Divider/DarkTheme",
  "divider-label": "Divider/WithLabel",
  "scroll-area": "ScrollArea/FileListScroll",
  "scroll-area-log": "ScrollArea/LogOutput",
  "change-table": "ChangeTable/AllFields",
  "change-table-changes": "ChangeTable/ChangesOnly",
  "filtered-table": "FilteredTable/OneChip",
  "filtered-table-empty": "FilteredTable/NoMatch",
  minimap: "Minimap/Viewports",
  "agent-live-view": "AgentLiveView/Acting",
  "agent-live-view-done": "AgentLiveView/Done",
  // end Web data
  // Web overlays (ZgxWebOverlays).
  "confirm-popover": "ConfirmPopover/Danger",
  "confirm-popover-accent": "ConfirmPopover/Accent",
  "hover-card": "HoverCard/Default",
  "selection-toolbar": "SelectionToolbar/Above",
  "selection-toolbar-below": "SelectionToolbar/BelowWithShortcuts",
  "context-tray": "ContextTray/Row",
  "context-tray-grid": "ContextTray/Grid",
  collapsible: "Collapsible/Open",
  "collapsible-variants": "Collapsible/CapsGroup",
  loader: "Loader/Variants",
  skeleton: "Skeleton/ListItem",
  // end Web overlays
  // A2UI (ZgxA2uiCore): horizon-gpui's A2UI kitchensink stories (crates/kitchensink/src/stories/a2ui).
  "a2ui-basic-catalog-all": "A2UI/BasicCatalogAll",
  "a2ui-contact-form": "A2UI/ContactForm",
  "a2ui-approval-card": "A2UI/ApprovalCard",
  "a2ui-run-summary": "A2UI/RunSummary",
  "a2ui-settings-form": "A2UI/SettingsForm",
  "a2ui-diff-review": "A2UI/DiffReview",
  "a2ui-blueprint": "A2UI/Blueprint",
  "a2ui-question": "A2UI/Question",
  "a2ui-review-finding": "A2UI/ReviewFinding",
  // end A2UI
  // OpenUI (ZgxOpenUI): horizon-gpui's OpenUI kitchensink stories (crates/kitchensink/src/stories/openui).
  "openui-basic-catalog-all": "OpenUI/BasicCatalogAll",
  "openui-contact-form": "OpenUI/ContactForm",
  "openui-approval-card": "OpenUI/ApprovalCard",
  "openui-run-summary": "OpenUI/RunSummary",
  "openui-settings-form": "OpenUI/SettingsForm",
  "openui-diff-review": "OpenUI/DiffReview",
  "openui-blueprint": "OpenUI/Blueprint",
  "openui-question": "OpenUI/Question",
  "openui-review-finding": "OpenUI/ReviewFinding",
  // end OpenUI
};

if (!existsSync(join(WEB, "package.json"))) throw new Error(`no horizon-ui at ${WEB} (set HORIZON_UI_DIR)`);
const require = createRequire(join(WEB, "package.json"));
const { chromium } = require("playwright");
process.env.VITE_CONFIG_NATIVE_IGNORE_WARNING ??= "true";
const vite = await import(pathToFileURL(require.resolve("vite")).href);
const react = (await import(pathToFileURL(require.resolve("@vitejs/plugin-react")).href)).default;

function freePort() {
  return new Promise((res, rej) => {
    const s = createServer();
    s.unref();
    s.on("error", rej);
    s.listen(0, "127.0.0.1", () => { const { port } = s.address(); s.close(() => res(port)); });
  });
}

function run(cmd, args, opts = {}) {
  const r = spawnSync(cmd, args, { stdio: "inherit", ...opts });
  if (r.status !== 0) throw new Error(`${cmd} ${args.join(" ")} failed (${r.status ?? r.signal})`);
}

/** Builds the library CSS (plus this folder's classes) and the reference page into `tmp`, and serves it. */
async function serve(tmp) {
  const entry = join(tmp, "entry.css");
  const css = join(tmp, "horizon-ui.css");
  // The A2UI references draw with horizon-ui's A2UI renderer (packages/a2ui/src): its classes are compiled too.
  writeFileSync(
    entry,
    `@import "${join(WEB, "src/styles/index.css")}";\n@source "${PAGES}";\n@source "${join(WEB, "packages/a2ui/src")}";\n`,
  );
  run(join(WEB, "node_modules/.bin/tailwindcss"), ["-i", entry, "-o", css], { cwd: WEB, stdio: "ignore" });
  const modules = join(WEB, "node_modules");
  const inline = {
    configFile: false,
    root: PAGES,
    base: "./",
    logLevel: "warn",
    plugins: [react()],
    resolve: {
      alias: [
        { find: "virtual:horizon-ui.css", replacement: css },
        { find: "@horizonloop/ui", replacement: join(WEB, "src/index.ts") },
        // The A2UI and OpenUI renderers from their sources (the package's `main` is its unbuilt dist/).
        { find: "@horizonloop/a2ui/openui", replacement: join(WEB, "packages/a2ui/src/openui.tsx") },
        { find: "@horizonloop/a2ui", replacement: join(WEB, "packages/a2ui/src/index.ts") },
        // The page's own imports resolve to the web repo's React, the one its components use.
        { find: /^react(\/.*)?$/, replacement: `${join(modules, "react")}$1` },
        { find: /^react-dom(\/.*)?$/, replacement: `${join(modules, "react-dom")}$1` },
      ],
      dedupe: ["react", "react-dom"],
    },
    build: { outDir: join(tmp, "site"), emptyOutDir: true, chunkSizeWarningLimit: 1e9 },
  };
  await vite.build(inline);
  const port = await freePort();
  const server = await vite.preview({ ...inline, preview: { port, strictPort: true, host: "127.0.0.1" } });
  return { server, base: `http://127.0.0.1:${port}/` };
}

async function settle(page) {
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(300);
  await page.waitForFunction(() => document.getAnimations().every((a) => a.playState !== "running" || a.effect?.getTiming().iterations === Infinity), null, { timeout: 5000 }).catch(() => {});
}

const args = process.argv.slice(2);
const only = args.filter((a) => !a.startsWith("--"));
const tmp = mkdtempSync(join(tmpdir(), "hz-zgx-ref-"));
process.on("exit", () => rmSync(tmp, { recursive: true, force: true }));
for (const signal of ["SIGINT", "SIGTERM"]) process.on(signal, () => process.exit(130));
let browser, server;
try {
  const served = await serve(tmp);
  server = served.server;
  const launch = { args: [`--lang=${LOCALE}`], ...(existsSync(CHROMIUM) ? { executablePath: CHROMIUM } : {}) };
  browser = await chromium.launch(launch);
  const page = await browser.newPage({ viewport: { width: 1280, height: 900 }, deviceScaleFactor: 2, reducedMotion: "reduce", locale: LOCALE });
  await page.goto(`${served.base}?list=1`);
  const stories = JSON.parse(await page.locator("#stories").textContent());
  if (args.includes("--list")) {
    for (const s of stories) console.log(`${s.id}  ${s.component}  ${s.w}x${s.h}  on ${s.bg}${GPUI[s.id] ? `  (gpui ${GPUI[s.id]})` : ""}`);
  } else {
    const unknown = only.filter((id) => !stories.some((s) => s.id === id));
    if (unknown.length) throw new Error(`unknown story id(s): ${unknown.join(", ")}`);
    const todo = only.length ? stories.filter((s) => only.includes(s.id)) : stories;
    mkdirSync(OUT, { recursive: true });
    const manifestPath = join(OUT, "manifest.json");
    const old = existsSync(manifestPath) ? JSON.parse(readFileSync(manifestPath, "utf8")).stories ?? {} : {};
    const entries = {};
    const written = [];
    for (const story of todo) {
      const files = {};
      for (const theme of THEMES) {
        await page.setViewportSize({ width: Math.max(1280, story.w + 40), height: Math.max(900, story.h + 40) });
        await page.goto(`${served.base}?story=${encodeURIComponent(story.id)}&theme=${theme}`);
        await page.waitForSelector('body[data-ready="true"]', { timeout: 20000 });
        if (await page.locator("#error").count()) throw new Error(await page.locator("#error").textContent());
        await settle(page);
        const file = `${story.id}-${theme}.png`;
        await page.locator("#story").screenshot({ path: join(OUT, file) });
        files[theme] = file;
        written.push(file);
      }
      entries[story.id] = {
        component: story.component,
        css: { width: story.w, height: story.h },
        background: story.bg,
        ...(GPUI[story.id] ? { gpui: GPUI[story.id] } : {}),
        files,
      };
      console.log(`reference: ${story.id} (${story.w}x${story.h}, ${THEMES.join(" + ")})`);
    }
    const merged = only.length ? { ...old, ...entries } : entries;
    const order = stories.map((s) => s.id).filter((id) => merged[id]);
    const manifest = {
      about: "Web references for horizon-zgx's gallery stories: horizon-ui components at the stories' CSS sizes, "
        + "deviceScaleFactor 2, reduced motion. Regenerate with tools/render-references.mjs; score with tools/compare.py.",
      scale: 2,
      themes: THEMES,
      stories: Object.fromEntries(order.map((id) => [id, merged[id]])),
    };
    writeFileSync(manifestPath, JSON.stringify(manifest, null, 2) + "\n");
    if (!only.length) {
      for (const f of readdirSync(OUT)) if (f.endsWith(".png") && !written.includes(f)) rmSync(join(OUT, f));
    }
  }
} finally {
  await browser?.close().catch(() => {});
  await server?.close?.().catch?.(() => {});
  server?.httpServer?.close();
}
process.exit(0);
