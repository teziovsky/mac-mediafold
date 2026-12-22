/**
 * The demo on the first screen. Both windows are in the page with every picture and every word
 * (components/Demo.astro); this switches one attribute and moves pictures between the two places they have.
 */

const demo = find("[data-demo]");
const app = find("[data-app]");
const archive = find("[data-archive]");
const button = find("[data-organize]");
const status = find("[data-status]");
const stacked = window.matchMedia("(max-width: 1080px)");
const still = window.matchMedia("(prefers-reduced-motion: reduce)");

function find(selector: string): HTMLElement {
  const element = document.querySelector<HTMLElement>(selector);
  if (!element) throw new Error(`The demo has no ${selector}`);
  return element;
}

const itemsIn = (place: HTMLElement) => [...place.querySelectorAll<HTMLElement>("[data-item]")];
/** In the order of the album, so pictures leave and return one after another. */
const inAlbum = itemsIn(app);
const inArchive = inAlbum.map((item) => find(`[data-archive] [data-item="${item.dataset["item"]}"]`));

button.addEventListener("click", () => {
  const organized = !demo.hasAttribute("data-organized");
  const [from, to] = organized ? [inAlbum, inArchive] : [inArchive, inAlbum];
  // Where the pictures are right now, also when they are still on their way.
  const starts = from.map((item) => item.getBoundingClientRect());
  for (const item of [...from, ...to]) for (const animation of item.getAnimations()) animation.cancel();

  demo.toggleAttribute("data-organized", organized);
  status.textContent = (organized ? status.dataset["organizedText"] : status.dataset["startedOverText"]) ?? "";

  if (!still.matches) {
    const ends = to.map((item) => item.getBoundingClientRect());
    to.forEach((item, index) => {
      const start = starts[index];
      const end = ends[index];
      if (start && end) fly(item, start, end, index * 40);
    });
  }
  // Side by side, both windows are on screen already.
  if (stacked.matches) (organized ? archive : app).scrollIntoView({ block: "nearest" });
});

/** Moves the picture from `start` to its own place, `end`. It rests there without any style, so a resize can't misplace it. */
function fly(item: HTMLElement, start: DOMRect, end: DOMRect, delay: number) {
  const x = start.left - end.left;
  const y = start.top - end.top;
  item.animate([{ transformOrigin: "0 0", transform: `translate(${x}px, ${y}px) scale(${start.width / end.width})` }, { transformOrigin: "0 0", transform: "none" }], {
    duration: 620,
    delay,
    easing: "cubic-bezier(0.3, 0.9, 0.3, 1)",
    fill: "backwards",
  });
}

export {};
