import { $, $$, reduced, whenSeen } from "./dom.js";

/** The stills' arrows, and the edges that close into the b at the end of the page. */
export function film() {
  const reel = $(".reel");
  for (const button of $$("[data-reel]")) {
    button.addEventListener("click", () => {
      const by = reel.firstElementChild.offsetWidth * Number(button.dataset.reel);
      reel.scrollBy({ left: by, behavior: reduced() ? "auto" : "smooth" });
    });
  }
  const mark = $(".mark");
  whenSeen(mark, (seen) => mark.classList.toggle("closed", seen), { rootMargin: "0px 0px -18% 0px" });
}
