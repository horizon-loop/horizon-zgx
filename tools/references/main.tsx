/* One reference story alone: `?story=<id>&theme=<dark|light>`, in a box `#story` of the story's CSS size on its
 * background colour. `?list=1` prints the stories as JSON in `#stories`. Built and shot by
 * tools/render-references.mjs; the CSS is the web library's, rebuilt from its sources.
 *
 * The box is an `hz-root` (what HorizonProvider renders around an app): Inter Variable at text-hz-base, the fg ink,
 * grayscale antialiasing and the root's font features. Without it the page's text falls back to the system font
 * (-apple-system), not Horizon's. */
import { createRoot } from "react-dom/client";
import "virtual:horizon-ui.css";
import { STORIES } from "./stories";

const params = new URLSearchParams(location.search);
const root = createRoot(document.getElementById("root")!);

function Page() {
  if (params.has("list")) {
    const list = STORIES.map(({ id, component, w, h, bg }) => ({ id, component, w, h, bg }));
    return <pre id="stories">{JSON.stringify(list)}</pre>;
  }
  const id = params.get("story");
  const story = STORIES.find((s) => s.id === id);
  if (!story) return <pre id="error">no story {id}</pre>;
  return (
    <div
      id="story"
      className="hz-root"
      style={{ width: story.w, height: story.h, background: `var(--color-hz-${story.bg})`, overflow: "hidden", position: "relative" }}
    >
      {story.render()}
    </div>
  );
}

document.documentElement.setAttribute("data-hz-theme", params.get("theme") === "dark" ? "dark" : "light");
root.render(<Page />);
requestAnimationFrame(() => document.body.setAttribute("data-ready", "true"));
