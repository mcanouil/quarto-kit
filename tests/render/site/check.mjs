/**
 * Render checks of a website.
 * The code before the name of a check is its finding.
 *
 * Usage: node check.mjs <browser>, from this folder, after the render.
 *
 * @license MIT
 * @copyright 2026 Mickaël Canouil
 * @author Mickaël Canouil
 */
import { addContrast, browser, check, finish, weakRings } from "../lib.mjs";

const { evaluate, open } = browser;

// The website.
await open("_site/index.html");
await addContrast();
check("C14 focus-ring-site", await weakRings(".navbar a[href], .navbar button, #title-block-header a[href]"));
for (const file of ["index", "untitled", "list"]) {
  await open(`_site/${file}.html`);
  check(`C23 names-exist-${file}`, await evaluate(() =>
    [...document.querySelectorAll("[aria-labelledby]")].flatMap((element) =>
      element.getAttribute("aria-labelledby").split(/\s+/).filter((id) => !document.getElementById(id)))));
}
check("C27 listing-status", await evaluate(async () => {
  document.querySelector(".quarto-listing-category .category[data-category]:not([data-category=''])").click();
  await new Promise((resolve) => setTimeout(resolve, 500));
  const status = document.querySelector("main .kit-listing-status[role='status']");
  return status && /\b1\b/.test(status.textContent) ? "" : "the filter has no status";
}));

await finish();
