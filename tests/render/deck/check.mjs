/**
 * Render checks of a Reveal.js deck, on screen and in a PDF export.
 * The code before the name of a check is its finding.
 *
 * Usage: node check.mjs <browser>, from this folder, after the render.
 *
 * @license MIT
 * @copyright 2026 Mickaël Canouil
 * @author Mickaël Canouil
 */
import { addContrast, browser, check, finish, words } from "../lib.mjs";

const { evaluate, open, pdf } = browser;

// The deck on screen.
const slides = ["wide", "tall", "very-tall", "column", "text", "short"];
for (const [width, height] of [[1280, 720], [1050, 700]]) {
  await open("deck.html", { width, height });
  for (const id of slides) {
    check(`V10 C16 slide-${id}-${width}`, await evaluate(async (id) => {
      const slide = document.getElementById(id);
      const { h, v } = Reveal.getIndices(slide);
      Reveal.slide(h, v);
      await new Promise((resolve) => setTimeout(resolve, 400));
      const problems = [];
      const floor = document.querySelector(".reveal > .footer").getBoundingClientRect().top;
      const visible = (element, rect) => {
        let { bottom, right } = rect;
        for (let node = element; node && node !== slide.parentElement; node = node.parentElement) {
          if (/auto|scroll/.test(getComputedStyle(node).overflowY)) {
            const box = node.getBoundingClientRect();
            bottom = Math.min(bottom, box.bottom);
            right = Math.min(right, box.right);
            if (node.scrollHeight - node.clientHeight > 1 && !(node.tabIndex === 0 && node.getAttribute("role") && (node.getAttribute("aria-label") || node.getAttribute("aria-labelledby"))))
              problems.push("a scroll box takes no focus or has no name");
          }
        }
        return { bottom, right };
      };
      const edge = slide.getBoundingClientRect().right;
      for (const element of slide.querySelectorAll("p, td, th, h2, li")) {
        const { bottom, right } = visible(element, element.getBoundingClientRect());
        if (bottom > floor + 0.5) problems.push(`"${element.textContent.slice(0, 20)}" ends ${Math.round(bottom - floor)} px under the footer`);
        if (right > edge + 0.5) problems.push(`"${element.textContent.slice(0, 20)}" leaves the slide`);
      }
      for (const table of slide.querySelectorAll("table")) {
        const size = parseFloat(getComputedStyle(table).fontSize) / parseFloat(getComputedStyle(slide).fontSize);
        if (size < 0.449) problems.push(`the text of the table is at ${size}`);
      }
      return [...new Set(problems)].slice(0, 5);
    }, id));
  }
}
check("V10 scroll-keys", await evaluate(async () => {
  const slide = document.getElementById("very-tall");
  const { h, v } = Reveal.getIndices(slide);
  Reveal.slide(h, v);
  await new Promise((resolve) => setTimeout(resolve, 400));
  const box = [slide, ...slide.querySelectorAll("*")].find((node) => node.scrollHeight - node.clientHeight > 1 && getComputedStyle(node).overflowY === "auto");
  if (!box) return "no scroll box";
  box.focus();
  return document.activeElement === box ? "" : "no focus";
}));
await browser.press("ArrowDown", "ArrowDown", 40);
await evaluate(() => new Promise((resolve) => setTimeout(resolve, 400)));
check("V10 scroll-keys-move", await evaluate(() => (document.activeElement.scrollTop > 0 ? "" : "the arrow key does not scroll the box")));
check("C25 deck-labels", await evaluate(() =>
  [...document.querySelectorAll(".reveal .controls button, .revealjs-a11y-skip-link")]
    .map((control) => control.getAttribute("aria-label")).filter((name) => /slide/i.test(name))));
check("C26 script-letters", await evaluate(() =>
  (window.MathJax.OutputJax["HTML-CSS"].fontInUse === "TeX" ? "" : `the maths font is ${window.MathJax.OutputJax["HTML-CSS"].fontInUse}`)));

// A diagram in forced colours.
for (const dark of [false, true]) {
  await open("deck.html", { width: 1280, height: 720, forced: true, dark });
  await addContrast();
  check(`A22 forced-mermaid-${dark ? "dark" : "light"}`, await evaluate(async () => {
    const { h, v } = Reveal.getIndices(document.getElementById("diagram"));
    Reveal.slide(h, v);
    await new Promise((resolve) => setTimeout(resolve, 1500));
    const { rgba, ratio } = window.kitContrast;
    const nodes = [...document.querySelectorAll("#diagram svg .node")];
    if (!nodes.length) return "no diagram node";
    return nodes.flatMap((node) => {
      const fill = getComputedStyle(node.querySelector("rect, polygon, circle, path")).fill;
      const label = node.querySelector("span, text, p");
      const ink = getComputedStyle(label)[label instanceof SVGElement ? "fill" : "color"];
      const value = ratio(rgba(ink), rgba(fill));
      return value < 4.5 ? [`${ink} on ${fill}: ${value.toFixed(2)}`] : [];
    });
  }));
}

// The deck in a PDF export.
await open("deck.html", { width: 1280, height: 720, query: "?print-pdf" });
await pdf("export.pdf", { preferCSSPageSize: true });
const deckPages = words("export.pdf");
const deckText = deckPages.map((page) => page.words.map((word) => word.text).join(" ")).join(" ");
const count = (pattern) => (deckText.match(pattern) ?? []).length;
check("C16 pdf-paragraphs", count(/as a real paragraph does\./g) === 8 ? "" : `${count(/as a real paragraph does\./g)} of 8 paragraphs`);
check("V10 pdf-last-row", count(/Row 60\b/g) >= 1 ? "" : "the last row of the longest table is lost");
check("V10 pdf-rows", count(/Row 20\b/g) === 3 ? "" : `${count(/Row 20\b/g)} of 3 rows`);
check("V10 pdf-wide-table", deckText.includes("LastColumn") ? "" : "the last column of the wide table is cut");
check("V10 pdf-tall-table-pages", deckPages.filter((page) => page.words.some((word) => word.text === "Tall")).filter((page) => !page.words.map((word) => word.text).join(" ").includes("Row 20")).length ? "the table of 20 rows does not fit its page" : "");
check("V10 pdf-heading-with-table", deckPages.some((page) => /very tall .*Row 1\b/i.test(page.words.map((word) => word.text).join(" "))) ? "" : "a page break parts the heading from its table");
check("C16 pdf-footer", deckPages.flatMap((page, i) => {
  const footer = page.words.filter((word) => word.text === "Render" && word.top > page.height * 0.8).at(-1);
  if (!footer) return [];
  return page.words.filter((word) => word.bottom > footer.top + 1 && word.top < footer.bottom - 1 && /^(Row|Text|row|Paragraph|slide|real)$/.test(word.text))
    .map((word) => `page ${i + 1}: ${word.text}`);
}).slice(0, 5));

await finish();
