/* The OpenUI stories' web references (gallery/stories/openui.luau): horizon-ui's own OpenUI Lang renderer
 * (`@horizonloop/a2ui/openui`, packages/a2ui/src/openui.tsx: `HorizonOpenUIRenderer`, OpenUI's `Renderer` with
 * `horizonOpenUILibrary`) drawing the same programs (horizon-ui openui/fixtures/program), framed as the A2UI stories
 * are (tools/references/a2ui.tsx: a 760 column, 24 padding, on the canvas; the contact form 560 wide, 16 padding). */
import type { JSX } from "react";
import { HorizonOpenUIRenderer } from "@horizonloop/a2ui/openui";
import approvalCard from "../../../horizon-ui/openui/fixtures/program/001-approval-card/input.oui?raw";
import blueprint from "../../../horizon-ui/openui/fixtures/program/002-blueprint/input.oui?raw";
import diffReview from "../../../horizon-ui/openui/fixtures/program/003-diff-review/input.oui?raw";
import question from "../../../horizon-ui/openui/fixtures/program/004-question/input.oui?raw";
import reviewFinding from "../../../horizon-ui/openui/fixtures/program/005-review-finding/input.oui?raw";
import runSummary from "../../../horizon-ui/openui/fixtures/program/006-run-summary/input.oui?raw";
import settingsForm from "../../../horizon-ui/openui/fixtures/program/007-settings-form/input.oui?raw";
import basicCatalogAll from "../../../horizon-ui/openui/fixtures/program/008-basic-catalog-all/input.oui?raw";
import contactForm from "../../../horizon-ui/openui/fixtures/program/009-contact-form/input.oui?raw";
import type { ReferenceStory } from "./stories";

function Program({ program, padding }: { program: string; padding: number }): JSX.Element {
  const theme = new URLSearchParams(location.search).get("theme") === "dark" ? "dark" : "light";
  return (
    <div style={{ padding }}>
      <HorizonOpenUIRenderer response={program} isStreaming={false} theme={theme} />
    </div>
  );
}

/** HorizonUI's fixtures: A2UI fixture stem (story id `openui-<stem>`), program, width, height, padding (as
 * gallery/stories/openui.luau). */
const FIXTURES: [string, string, number, number, number][] = [
  ["basic-catalog-all", basicCatalogAll, 760, 900, 24],
  ["contact-form", contactForm, 560, 720, 16],
  ["approval-card", approvalCard, 760, 410, 24],
  ["run-summary", runSummary, 760, 920, 24],
  ["settings-form", settingsForm, 760, 640, 24],
  ["diff-review", diffReview, 760, 630, 24],
  ["blueprint", blueprint, 760, 610, 24],
  ["question", question, 760, 720, 24],
  ["review-finding", reviewFinding, 760, 1030, 24],
];

export const OPENUI: ReferenceStory[] = FIXTURES.map(([stem, program, w, h, padding]): ReferenceStory => ({
  id: `openui-${stem}`,
  component: "HzOpenUISurface",
  w,
  h,
  bg: "canvas",
  render: () => <Program program={program} padding={padding} />,
}));
