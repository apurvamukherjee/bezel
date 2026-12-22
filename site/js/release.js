// The newest version, straight from GitHub. The page already reads right without it:
// the buttons lead to the latest release, and no version is claimed until one is known.
import { $$ } from "./dom.js";

const LATEST = "https://api.github.com/repos/apurvamukherjee/bezel/releases/latest";
const KEY = "bezel-release";

async function latest() {
  const kept = sessionStorage.getItem(KEY);
  if (kept) return JSON.parse(kept);
  const response = await fetch(LATEST, { headers: { Accept: "application/vnd.github+json" } });
  if (!response.ok) throw new Error(`GitHub answered ${response.status}`);
  const { tag_name: tag, published_at: published, assets } = await response.json();
  const dmg = assets.find((asset) => asset.name.endsWith(".dmg"));
  if (!dmg) throw new Error("the latest release has no DMG");
  const found = { version: tag.replace(/^v/, ""), published, size: dmg.size, url: dmg.browser_download_url };
  sessionStorage.setItem(KEY, JSON.stringify(found));
  return found;
}

export async function release() {
  try {
    const { version, published, size, url } = await latest();
    const day = new Date(published).toLocaleDateString("en", { day: "numeric", month: "short", year: "numeric" });
    for (const el of $$("[data-release]")) el.textContent = `Version ${version}, ${(size / 1e6).toFixed(1)} MB, ${day}`;
    for (const link of $$("[data-download]")) link.href = url;
  } catch (error) {
    console.info(`Latest version not shown: ${error.message}`);
  }
}
