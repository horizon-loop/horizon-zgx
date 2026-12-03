/* The A2UI stories' web references (gallery/stories/a2ui.luau): horizon-ui's own A2UI renderer
 * (`@horizonloop/a2ui`, packages/a2ui/src: `createHorizonProcessor` and `HorizonA2UISurface`) drawing the same message
 * streams, framed as its preview page frames a fixture (packages/a2ui/preview/main.tsx: a 760 column, 24 padding, on
 * the canvas) and, for the contact form, as horizon-gpui's kitchensink story does (560 wide, 16 padding). */
import type { JSX } from "react";
import { useMemo } from "react";
import { HorizonA2UISurface, createHorizonProcessor } from "@horizonloop/a2ui";
import type { ProcessableMessagePayload as Messages } from "@a2ui/web_core";
import basicCatalogAll from "../../../horizon-native/ios/Tests/HorizonA2UITests/Fixtures/basic-catalog-all.json";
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
];
