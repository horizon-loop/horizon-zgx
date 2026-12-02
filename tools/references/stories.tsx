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
];
