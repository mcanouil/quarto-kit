/**
 * Render checks of the Typst document, from the words of its PDF.
 *
 * Usage: node check.mjs <words.html from pdftotext -bbox>
 *
 * @license MIT
 * @copyright 2026 Mickaël Canouil
 * @author Mickaël Canouil
 */
import { readFileSync } from "node:fs";

const pages = readFileSync(process.argv[2], "utf8").split("<page ").slice(1).map((page) =>
  [...page.matchAll(/<word xMin="([\d.-]+)" yMin="([\d.-]+)" xMax="([\d.-]+)" yMax="([\d.-]+)">([^<]*)</g)]
    .map(([, left, top, right, bottom, text]) => ({ left: +left, top: +top, right: +right, bottom: +bottom, text })));
let failed = 0;
const check = (name, problem) => {
  const passed = problem.length === 0;
  if (!passed) failed += 1;
  console.log(`${passed ? "ok" : "not ok"} - ${name}`);
  if (!passed) console.log(`#   ${JSON.stringify(problem)}`);
};
const pageOf = (text) => pages.find((page) => page.some((word) => word.text.startsWith(text))) ?? [];
const find = (text) => pageOf(text).find((word) => word.text.startsWith(text));
const sameLine = (a, b) => Math.min(a.bottom, b.bottom) - Math.max(a.top, b.top) > 0.5 * Math.min(a.bottom - a.top, b.bottom - b.top);
const task = find("SECONDTASK");
const textRight = Math.max(...pageOf("SECONDTASK").filter((word) => word.top >= task.top && word.top < task.top + 40).map((word) => word.right));

const table = pageOf("LastColumn");
check("V02 table-words-apart", table.flatMap((a, i) => table.slice(i + 1).filter((b) => sameLine(a, b) && a.left < b.right - 0.5 && b.left < a.right - 0.5).map((b) => `${a.text} over ${b.text}`)));
const long = pages.flat().filter((word) => /xxxxx/.test(word.text) || word.text.startsWith("Averyvery"));
check("V14 long-word", long.filter((word) => word.right > textRight + 8).map((word) => `the word ends at ${word.right}, the text at ${textRight}`));
const number = pages.flat().find((word) => word.text === "(1)");
const page = pages.find((words) => words.includes(number)) ?? [];
check("V14 equation-number", number ? page.filter((word) => word !== number && sameLine(word, number) && word.right > number.left - 4 && word.left < number.right).map((word) => `"${word.text}" ends ${(number.left - word.right).toFixed(1)} pt before the number`) : ["no number"]);
const second = pageOf("SECONDTASK").filter((word) => word.top > task.top + 5).sort((a, b) => a.top - b.top || a.left - b.left)[0];
check("V22 task-indent", Math.abs(second.left - task.left) > 1 ? [`"${second.text}" starts at ${second.left}, the task at ${task.left}`] : []);
const nested = find("NESTEDPLAIN");
const bullet = pageOf("NESTEDPLAIN").find((word) => sameLine(word, nested) && word.right <= nested.left && word.text.length <= 1);
check("C13 nested-bullet", [bullet ? "" : "no bullet", nested.left > task.left + 2 ? "" : `the item starts at ${nested.left}, the task at ${task.left}`].filter(Boolean));
process.exit(failed ? 1 : 0);
