/**
 * Render checks of an HTML page, on screen and in print.
 * The code before the name of a check is its finding.
 *
 * Usage: node check.mjs <browser>, from this folder, after the render.
 *
 * @license MIT
 * @copyright 2026 Mickaël Canouil
 * @author Mickaël Canouil
 */
import { readFileSync, writeFileSync } from "node:fs";
import { addContrast, browser, check, finish, weakRings, words } from "../lib.mjs";

const { evaluate, open, pdf } = browser;

// The page on screen.
for (const width of [320, 768, 1440]) {
  await open("page.html", { width });
  check(`V03 page-width-${width}`, await evaluate(() => {
    const wide = document.documentElement.scrollWidth;
    return wide > innerWidth ? `the page is ${wide} px wide` : "";
  }));
}
await open("page.html", { width: 320 });
await addContrast();
check("V03 equation-box", await evaluate(() => {
  const box = document.querySelector("#eq-long span.math.display");
  if (!box) return "the equation has no box";
  box.focus();
  if (box.scrollWidth <= box.clientWidth) return "the box does not scroll";
  if (document.activeElement !== box) return "the box does not take the focus";
  return box.getAttribute("role") === "group" && box.getAttribute("aria-label") ? "" : "the box has no role or no name";
}));
check("V12 citation-underline", await evaluate(() =>
  [...document.querySelectorAll('a[role="doc-biblioref"]')].filter((a) => !getComputedStyle(a).textDecorationLine.includes("underline")).map((a) => a.textContent)));
check("C17 long-reference-wraps", await evaluate(() => {
  const right = document.querySelector("a.quarto-xref[href='#sec-long']").getBoundingClientRect().right;
  return right > innerWidth ? `the reference ends at ${right} px` : "";
}));
check("V22 contents-button", await evaluate(() => {
  const pill = document.querySelector(".mobile-toc-pill");
  if (!pill) return "no contents button";
  const { width, height } = pill.getBoundingClientRect();
  if (width > 45 || height > 45) return `the button is ${width} by ${height} px`;
  return pill.textContent.trim() || pill.getAttribute("aria-label") ? "" : "the button has no name";
}));
check("V22 task-indent", await evaluate(() => {
  const label = [...document.querySelectorAll("ul.task-list li")].at(-1);
  const walker = document.createTreeWalker(label, NodeFilter.SHOW_TEXT, (node) => node.nodeValue.trim() ? 1 : 3);
  const range = document.createRange();
  const text = walker.nextNode();
  range.setStart(text, text.nodeValue.search(/\S/));
  range.setEnd(text, text.nodeValue.length);
  const lines = [...range.getClientRects()];
  if (lines.length < 2) return "the task does not wrap";
  const gap = Math.abs(lines[0].left - lines[1].left);
  return gap > 1.5 ? `the second line starts ${gap} px away` : "";
}));
check("C21 annotation-spacing", await evaluate(() => {
  const tops = [...document.querySelectorAll("a.code-annotation-anchor")].map((a) => a.getBoundingClientRect().top);
  return tops.slice(1).map((top, i) => top - tops[i]).filter((gap) => gap < 23.9);
}));
check("C14 focus-ring-page", await weakRings("main a[href]:not(.quarto-xref), main button, .mobile-toc-pill"));
for (const dark of [false, true]) {
  await open("page.html", { forced: true, dark });
  check(`C19 highlighted-line-forced-${dark ? "dark" : "light"}`, await evaluate(() =>
    [...document.querySelectorAll("span.kit-line-highlight")].filter((line) => getComputedStyle(line).outlineStyle !== "solid").map((line) => line.id)));
}
writeFileSync("page-no-labels.html", readFileSync("page.html", "utf8").replace(/id="kit-labels"/g, 'id="other-labels"'));
await open("page-no-labels.html");
check("C24 copy-link-name", await evaluate(() => {
  const button = document.querySelector("#TOC .kit-copy-link");
  return button && button.textContent.trim() ? "" : "the copy link button has no name";
}));

// The page in print. A page 700 px wide is about the text width of A4.
for (const dark of [false, true]) {
  const scheme = dark ? "dark" : "light";
  await open("page.html", { width: 700, media: "print", dark });
  await addContrast();
  check(`C15 print-ink-${scheme}`, await evaluate(() => {
    const { rgba, surface, ratio } = window.kitContrast;
    const walker = document.createTreeWalker(document.querySelector("#quarto-content"), NodeFilter.SHOW_TEXT);
    const weak = new Set();
    while (walker.nextNode()) {
      const element = walker.currentNode.parentElement;
      if (!walker.currentNode.nodeValue.trim() || !element.checkVisibility({ visibilityProperty: true })) continue;
      if (element.closest(".code-annotation-anchor, .code-annotation-container-grid dt, script, style, mjx-container")) continue;
      const ink = rgba(getComputedStyle(element).color);
      // Print can drop the backgrounds, so the ink is held against the paper too.
      const value = Math.min(ratio(ink, [255, 255, 255]), ratio(ink, surface(element)));
      if (value < 4.5) weak.add(`${element.className || element.tagName} "${walker.currentNode.nodeValue.trim().slice(0, 20)}" ${value.toFixed(2)}`);
    }
    return [...weak];
  }));
  check(`C20 print-motif-${scheme}`, await evaluate(() => {
    const motif = document.querySelector(".kit-title-motif");
    return motif && motif.checkVisibility() ? "the motif shows" : "";
  }));
  check(`V15 print-controls-${scheme}`, await evaluate(() =>
    [...document.querySelectorAll("button, .callout-btn-toggle, .quarto-color-scheme-toggle, .panel-tabset .nav-tabs, .toc-actions")]
      .filter((element) => element.checkVisibility()).map((element) => element.className)));
  check(`V15 print-table-${scheme}`, await evaluate(() => {
    const main = document.querySelector("main").getBoundingClientRect();
    return [...document.querySelectorAll("main table :is(th, td)")].filter((cell) => cell.getBoundingClientRect().right > main.right + 1).map((cell) => cell.textContent);
  }));
  check(`V15 print-annotations-${scheme}`, await evaluate(() => {
    const anchors = [...document.querySelectorAll("a.code-annotation-anchor")];
    const lines = anchors.map((a) => document.querySelector(`#${a.dataset.targetCell}-${a.dataset.targetAnnotation}`));
    return anchors.flatMap((anchor, i) => {
      const [mark, first] = [anchor.getBoundingClientRect(), lines[i].getClientRects()[0]];
      const line = [...lines[i].childNodes].reduce((top, node) => {
        const range = document.createRange();
        range.selectNode(node);
        const rect = range.getClientRects()[0];
        return rect && rect.width > 0 ? Math.min(top, rect.top) : top;
      }, Infinity);
      const off = Math.abs((mark.top + mark.bottom) / 2 - (line + parseFloat(getComputedStyle(lines[i]).fontSize) * 0.6));
      const column = Math.abs(mark.left - anchors[0].getBoundingClientRect().left);
      return off > 7 || column > 1 || !first ? [`marker ${i + 1}: ${off.toFixed(1)} px from its line, ${column.toFixed(1)} px from the column`] : [];
    });
  }));
  await open("page.html", { dark });
  await pdf(`page-${scheme}.pdf`);
  const pages = words(`page-${scheme}.pdf`);
  const text = pages.flatMap((page) => page.words.map((word) => word.text)).join(" ");
  check(`V15 print-content-${scheme}`,
    ["COLLAPSEDTEXT", "FIRSTPANEL", "SECONDPANEL", "LASTWORD", "First tab name", "Second tab name", "1234.567"].filter((part) => !text.toLowerCase().includes(part.toLowerCase())));
  check(`C28 print-highlighted-line-${scheme}`, ["highlighted_line", "marked_plain_line"].filter((part) => !text.includes(part)));
  check(`V15 print-width-${scheme}`, pages.flatMap((page) => page.words.filter((word) => word.right > page.width - 5).map((word) => word.text)));
}

await finish();
