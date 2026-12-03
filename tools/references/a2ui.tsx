/* The A2UI stories' web references (gallery/stories/a2ui.luau): horizon-ui's own A2UI renderer
 * (`@horizonloop/a2ui`, packages/a2ui/src: `createHorizonProcessor` and `HorizonA2UISurface`) drawing the same message
 * streams, framed as its preview page frames a fixture (packages/a2ui/preview/main.tsx: a 760 column, 24 padding, on
 * the canvas; basic-catalog-all and HorizonUI's seven fixtures, a2ui/fixtures) and, for the contact form, as
 * horizon-gpui's kitchensink story does (560 wide, 16 padding). */
import type { JSX } from "react";
import { useMemo } from "react";
import { HorizonA2UISurface, createHorizonProcessor } from "@horizonloop/a2ui";
import type { ProcessableMessagePayload as Messages } from "@a2ui/web_core";
import basicCatalogAll from "../../../horizon-native/ios/Tests/HorizonA2UITests/Fixtures/basic-catalog-all.json";
import approvalCard from "../../../horizon-ui/a2ui/fixtures/approval-card.json";
import runSummary from "../../../horizon-ui/a2ui/fixtures/run-summary.json";
import settingsForm from "../../../horizon-ui/a2ui/fixtures/settings-form.json";
import diffReview from "../../../horizon-ui/a2ui/fixtures/diff-review.json";
import blueprint from "../../../horizon-ui/a2ui/fixtures/blueprint.json";
import question from "../../../horizon-ui/a2ui/fixtures/question.json";
import reviewFinding from "../../../horizon-ui/a2ui/fixtures/review-finding.json";
import contactForm from "../../tests/a2ui/spec/specification/v1_0/test/cases/contact_form_example.jsonl?raw";
import type { ReferenceStory } from "./stories";

/** All but the last line of the contact form stream (the last deletes the surface). */
const CONTACT_FORM = contactForm
  .split("\n")
  .filter((line: string) => line.trim())
  .slice(0, -1)
  .map((line: string) => JSON.parse(line)) as Messages;

function Surface({ messages, surfaceId, padding }: { messages: Messages; surfaceId: string; padding: number }): JSX.Element {
  const theme = new URLSearchParams(location.search).get("theme") === "dark" ? "dark" : "light";
  const surface = useMemo(() => {
    const processor = createHorizonProcessor(() => {});
    processor.processMessages(messages);
    return processor.model.surfacesMap.get(surfaceId)!;
  }, [messages, surfaceId]);
  return (
    <div style={{ padding }}>
      <HorizonA2UISurface surface={surface} theme={theme} />
    </div>
  );
}

/** HorizonUI's fixtures: story id (`a2ui-<file stem>`), stream, height (as gallery/stories/a2ui.luau). */
const FIXTURES: [string, unknown, number][] = [
  ["approval-card", approvalCard, 410],
  ["run-summary", runSummary, 920],
  ["settings-form", settingsForm, 640],
  ["diff-review", diffReview, 630],
  ["blueprint", blueprint, 610],
  ["question", question, 720],
  ["review-finding", reviewFinding, 1030],
];

/** A fixture's surface: the first message's (`createSurface`), as the preview page picks it. */
function fixtureSurface(messages: unknown): string {
  return (messages as { createSurface?: { surfaceId: string } }[])[0].createSurface!.surfaceId;
}

export const A2UI: ReferenceStory[] = [
  {
    id: "a2ui-basic-catalog-all",
    component: "HzA2uiSurface",
    w: 760,
    h: 900,
    bg: "canvas",
    render: () => <Surface messages={basicCatalogAll as Messages} surfaceId="basic-catalog-all" padding={24} />,
  },
  {
    id: "a2ui-contact-form",
    component: "HzA2uiSurface",
    w: 560,
    h: 720,
    bg: "canvas",
    render: () => <Surface messages={CONTACT_FORM} surfaceId="contact_form_1" padding={16} />,
  },
  ...FIXTURES.map(([stem, messages, h]): ReferenceStory => ({
    id: `a2ui-${stem}`,
    component: "HzA2uiSurface",
    w: 760,
    h,
    bg: "canvas",
    render: () => <Surface messages={messages as Messages} surfaceId={fixtureSurface(messages)} padding={24} />,
  })),
];
