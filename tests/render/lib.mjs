/**
 * Shared functions of the render checks: the browser, the report of a check,
 * the words of a PDF, and the contrast of a colour.
 *
 * @license MIT
 * @copyright 2026 Mickaël Canouil
 * @author Mickaël Canouil
 */
import { execFileSync } from "node:child_process";
import { launch } from "./browser.mjs";

// The checks of a PDF give no browser.
export const browser = process.argv[2] ? await launch(process.argv[2]) : null;
const evaluate = (...args) => browser.evaluate(...args);
let failed = 0;

/** Close the browser, and exit with the outcome of the checks. */
export const finish = async () => {
  await browser?.close();
  process.exit(failed ? 1 : 0);
};

/** Report a check: `problem` is empty, false or an empty list when it passes. */
export const check = (name, problem) => {
  const passed = !problem || problem.length === 0;
  if (!passed) failed += 1;
  console.log(`${passed ? "ok" : "not ok"} - ${name}`);
  if (!passed) console.log(`#   ${JSON.stringify(problem)}`);
};
export const words = (file) =>
  [...execFileSync("pdftotext", ["-bbox", file, "-"], { encoding: "utf8", maxBuffer: 1e8 })
    .matchAll(/<page width="([\d.]+)" height="([\d.]+)">|<word xMin="([\d.-]+)" yMin="([\d.-]+)" xMax="([\d.-]+)" yMax="([\d.-]+)">([^<]*)</g)]
    .reduce((all, m) => {
      if (m[1]) all.push({ width: Number(m[1]), height: Number(m[2]), words: [] });
      else all.at(-1).words.push({ left: Number(m[3]), top: Number(m[4]), right: Number(m[5]), bottom: Number(m[6]), text: m[7] });
      return all;
    }, []);

// Runs in the page: the contrast of a colour on a background, both as CSS text.
const contrastSource = `
  window.kitContrast = (() => {
    const canvas = document.createElement("canvas").getContext("2d", { willReadFrequently: true });
    const rgba = (colour) => {
      canvas.clearRect(0, 0, 1, 1);
      canvas.fillStyle = colour;
      canvas.fillRect(0, 0, 1, 1);
      return [...canvas.getImageData(0, 0, 1, 1).data];
    };
    const luminance = (channels) => {
      const [r, g, b] = channels.slice(0, 3).map((c) => (c /= 255) <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4);
      return 0.2126 * r + 0.7152 * g + 0.0722 * b;
    };
    const surface = (element) => {
      for (let node = element; node; node = node.parentElement) {
        const style = getComputedStyle(node);
        const covers = style.backgroundSize === "auto" || style.backgroundSize === "cover";
        const gradient = covers && style.backgroundImage.match(/gradient\\(.*?((?:rgb|color|oklab)[^)]*\\))/);
        if (gradient) return rgba(gradient[1]);
        if (rgba(style.backgroundColor)[3] > 250) return rgba(style.backgroundColor);
      }
      return [255, 255, 255, 255];
    };
    const ratio = (a, b) => {
      const [high, low] = [luminance(a), luminance(b)].sort((x, y) => y - x);
      return (high + 0.05) / (low + 0.05);
    };
    return { rgba, surface, ratio };
  })();
`;
export const addContrast = () => evaluate(new Function(contrastSource));

// Runs in the page: elements whose focus ring has less than 3:1 on what is behind it.
export const weakRings = async (selector) => {
  await browser.press("Tab", "Tab", 9);
  return evaluate((selector) => {
    const { rgba, surface, ratio } = window.kitContrast;
    const elements = [...document.querySelectorAll(selector)].filter((element) => element.getClientRects().length > 0);
    if (elements.length === 0) return [`nothing matches ${selector}`];
    return elements.flatMap((element) => {
      element.style.setProperty("transition", "none", "important");
      element.focus({ focusVisible: true });
      const style = getComputedStyle(element);
      const value = ratio(rgba(style.outlineColor), surface(element.parentElement));
      return value < 3 || style.outlineStyle === "none" ? [`${element.className || element.tagName} ${value.toFixed(2)}`] : [];
    });
  }, selector);
};
