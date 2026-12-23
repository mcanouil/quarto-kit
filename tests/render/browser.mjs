/**
 * Browser of the render checks: a headless Chromium browser driven through the
 * DevTools protocol with the built-in fetch and WebSocket of Node.js, no package.
 *
 * @license MIT
 * @copyright 2026 Mickaël Canouil
 * @author Mickaël Canouil
 */
import { spawn } from "node:child_process";
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

/** Answer the value that `ask` gives once it is not null, or stop after 30 seconds. */
const until = async (what, ask) => {
  const deadline = Date.now() + 30000;
  while (Date.now() < deadline) {
    const value = await ask();
    if (value !== null && value !== undefined && value !== false) return value;
    await sleep(100);
  }
  throw new Error(`no ${what} after 30 s`);
};

/** Start the browser, and answer `open`, `evaluate`, `press`, `pdf`, `picture` and `close`. */
export const launch = async (binary) => {
  const profile = mkdtempSync(join(tmpdir(), "kit-render-"));
  const child = spawn(
    binary,
    ["--headless=new", "--disable-gpu", "--no-first-run", "--use-mock-keychain", "--hide-scrollbars",
      "--remote-debugging-port=0", `--user-data-dir=${profile}`, "about:blank"],
    { stdio: "ignore" },
  );
  const portFile = join(profile, "DevToolsActivePort");
  const target = await until("DevTools target", async () => {
    if (!existsSync(portFile)) return null;
    const port = readFileSync(portFile, "utf8").split("\n")[0].trim();
    try {
      return await (await fetch(`http://127.0.0.1:${port}/json/new?about:blank`, { method: "PUT" })).json();
    } catch {
      return null;
    }
  });
  const socket = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((resolve, reject) => {
    socket.onopen = resolve;
    socket.onerror = reject;
  });
  let id = 0;
  const pending = new Map();
  socket.onmessage = (event) => {
    const message = JSON.parse(event.data);
    if (!pending.has(message.id)) return;
    const { resolve, reject } = pending.get(message.id);
    pending.delete(message.id);
    if (message.error) reject(new Error(message.error.message));
    else resolve(message.result);
  };
  const send = (method, params = {}) => new Promise((resolve, reject) => {
    pending.set(++id, { resolve, reject });
    socket.send(JSON.stringify({ id, method, params }));
  });

  /** Run a function in the page, and answer its value. */
  const evaluate = async (fn, ...args) => {
    const expression = `(${fn})(...${JSON.stringify(args)})`;
    const { result, exceptionDetails } = await send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true });
    if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text);
    return result.value;
  };

  /**
   * Open a page: `width` and `height` of the window, `media` (screen or print),
   * `forced` for forced colours, `dark` for the dark scheme, and a `query`.
   */
  const open = async (file, { width = 1440, height = 900, media = "", forced = false, dark = false, query = "" } = {}) => {
    await send("Page.enable");
    await send("Emulation.setFocusEmulationEnabled", { enabled: true });
    await send("Page.navigate", { url: "about:blank" });
    await send("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: 1, mobile: false });
    await send("Emulation.setEmulatedMedia", {
      media,
      features: [
        { name: "forced-colors", value: forced ? "active" : "none" },
        { name: "prefers-color-scheme", value: dark ? "dark" : "light" },
        { name: "prefers-reduced-motion", value: "reduce" },
      ],
    });
    const url = pathToFileURL(file).href + query;
    await send("Page.navigate", { url });
    await until("loaded page", async () => {
      try {
        return await evaluate((base) => location.href.startsWith(base) && document.readyState === "complete", pathToFileURL(file).href);
      } catch {
        return null;
      }
    });
    await evaluate(async () => {
      await document.fonts.ready;
      if (window.MathJax?.startup?.promise) await window.MathJax.startup.promise;
      if (window.MathJax?.Hub) await new Promise((resolve) => window.MathJax.Hub.Queue(resolve));
      if (window.Reveal && !window.Reveal.isReady()) await new Promise((resolve) => window.Reveal.on("ready", resolve));
      await new Promise((resolve) => setTimeout(resolve, 300));
    });
    if (dark) {
      await evaluate(async () => {
        if (document.body.classList.contains("quarto-light") && window.quartoToggleColorScheme) window.quartoToggleColorScheme();
        await new Promise((resolve) => setTimeout(resolve, 300));
      });
    }
  };

  const press = async (key, code, keyCode) => {
    for (const type of ["keyDown", "keyUp"]) {
      await send("Input.dispatchKeyEvent", { type, key, code, windowsVirtualKeyCode: keyCode });
    }
  };
  const pdf = async (file, options = {}) => {
    const { data } = await send("Page.printToPDF", { printBackground: true, paperWidth: 8.27, paperHeight: 11.69, ...options });
    writeFileSync(file, Buffer.from(data, "base64"));
  };
  const picture = async (file, full = false) => {
    const { data } = await send("Page.captureScreenshot", { captureBeyondViewport: full });
    writeFileSync(file, Buffer.from(data, "base64"));
  };
  const close = async () => {
    const closed = new Promise((resolve) => child.once("exit", resolve));
    child.kill();
    await closed;
    rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 });
  };
  return { open, evaluate, press, pdf, picture, close };
};
