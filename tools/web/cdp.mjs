// Kleiner Chrome-Treiber über das DevTools-Protokoll (ohne Zusatzpakete, Node >= 22).
// Startet ein eigenes Chrome ohne Fenster (eigenes Profil), lädt den Web-Build von localhost und erlaubt
// Bildschirmfotos, Maus, Touch und Tasten. Nur für lokale Tests des Web-Exports.
import { spawn } from "node:child_process";
import { mkdtempSync, writeFileSync, appendFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const WIN = process.platform === "win32";
const CHROME = process.env.CHROME || (WIN ? "C:/Program Files/Google/Chrome/Application/chrome.exe" : "google-chrome");
// Windows: echte Grafikkarte über Direct3D. Sonst (CI unter Linux, ohne Grafikkarte): Software-Renderer.
const GPU = WIN ? ["--enable-gpu", "--use-angle=d3d11", "--ignore-gpu-blocklist", "--enable-unsafe-swiftshader"]
  : ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--no-sandbox", "--disable-dev-shm-usage"];
export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

export async function launch({ port = 9333, width = 1280, height = 720, mobile = false, dpr = 1, log = null, headless = true, extra = [] } = {}) {
  const dir = mkdtempSync(join(tmpdir(), "iv_chrome_"));
  const args = [
    `--remote-debugging-port=${port}`, `--user-data-dir=${dir}`, "--no-first-run", "--no-default-browser-check",
    "--disable-extensions", `--lang=${process.env.IV_LANG || "de"}`, "--autoplay-policy=no-user-gesture-required", "--mute-audio",
    ...GPU,
    `--window-size=${width},${height}`, ...extra, "about:blank",
  ];
  if (headless) args.unshift("--headless=new");
  const proc = spawn(CHROME, args, { stdio: "ignore" });
  let target = null;
  for (let i = 0; i < 400 && !target; i++) {  // bis zu 80 s: unter Last startet Chrome langsam
    await sleep(200);
    try {
      const list = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
      target = list.find((t) => t.type === "page");
    } catch {}
  }
  if (!target) { proc.kill(); throw new Error("Chrome startet nicht"); }
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
  let id = 0;
  const wait = new Map();
  const lines = [];
  const t0 = Date.now();
  ws.onmessage = (m) => {
    const d = JSON.parse(m.data);
    if (d.id && wait.has(d.id)) { const [r, j] = wait.get(d.id); wait.delete(d.id); d.error ? j(new Error(d.error.message)) : r(d.result); return; }
    let line = null;
    if (d.method === "Runtime.consoleAPICalled") line = `[${d.params.type}] ` + d.params.args.map((a) => a.value ?? a.description ?? "").join(" ");
    if (d.method === "Runtime.exceptionThrown") line = "[exception] " + (d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text);
    if (d.method === "Log.entryAdded") line = `[log:${d.params.entry.level}] ${d.params.entry.text} ${d.params.entry.url ?? ""}`;
    if (line) { line = `${((Date.now() - t0) / 100 | 0) / 10}s ${line}`; lines.push(line); if (log) appendFileSync(log, line + "\n"); }
  };
  const send = (method, params = {}, timeout = 20000) => new Promise((r, j) => {
    const n = ++id;
    wait.set(n, [r, j]);
    ws.send(JSON.stringify({ id: n, method, params }));
    setTimeout(() => { if (wait.has(n)) { wait.delete(n); j(new Error("Zeit abgelaufen: " + method)); } }, timeout);
  });
  if (log) writeFileSync(log, "");
  await send("Runtime.enable"); await send("Log.enable"); await send("Page.enable");
  await send("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: dpr, mobile });
  if (mobile) await send("Emulation.setTouchEmulationEnabled", { enabled: true, maxTouchPoints: 5 });
  const api = {
    send, lines, proc,
    // Skript, das in jeder neuen Seite vor allem anderen läuft (Messhaken).
    init: (source) => send("Page.addScriptToEvaluateOnNewDocument", { source }),
    goto: (url) => send("Page.navigate", { url }),
    size: async (w, h, m = mobile, d = dpr) => { await send("Emulation.setDeviceMetricsOverride", { width: w, height: h, deviceScaleFactor: d, mobile: m }); },
    eval: async (expr, timeout = 20000) => {
      const r = await send("Runtime.evaluate", { expression: expr, returnByValue: true, awaitPromise: true }, timeout);
      return r.result?.value;
    },
    shot: async (file) => {
      const r = await send("Page.captureScreenshot", { format: "png" }, 30000);
      writeFileSync(file, Buffer.from(r.data, "base64"));
    },
    click: async (x, y, button = "left") => {
      await send("Input.dispatchMouseEvent", { type: "mouseMoved", x, y });
      await send("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button, clickCount: 1 });
      await sleep(60);
      await send("Input.dispatchMouseEvent", { type: "mouseReleased", x, y, button, clickCount: 1 });
    },
    move: (x, y) => send("Input.dispatchMouseEvent", { type: "mouseMoved", x, y }),
    wheel: (x, y, dy) => send("Input.dispatchMouseEvent", { type: "mouseWheel", x, y, deltaX: 0, deltaY: dy }),
    tap: async (x, y) => {
      await send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x, y, id: 1 }] });
      await sleep(60);
      await send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
    },
    // Finger ziehen: pts = [[x,y],...] je Finger eine Liste gleich langer Wege.
    drag: async (paths, stepMs = 30) => {
      const n = paths[0].length;
      for (let i = 0; i < n; i++) {
        const touchPoints = paths.map((p, f) => ({ x: p[i][0], y: p[i][1], id: f + 1 }));
        await send("Input.dispatchTouchEvent", { type: i === 0 ? "touchStart" : "touchMove", touchPoints });
        await sleep(stepMs);
      }
      await send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
    },
    key: async (key, code = key, vk = 0) => {
      await send("Input.dispatchKeyEvent", { type: "keyDown", key, code, windowsVirtualKeyCode: vk, nativeVirtualKeyCode: vk });
      await sleep(50);
      await send("Input.dispatchKeyEvent", { type: "keyUp", key, code, windowsVirtualKeyCode: vk, nativeVirtualKeyCode: vk });
    },
    close: async () => { try { await send("Browser.close", {}, 3000); } catch {} try { proc.kill(); } catch {} },
  };
  return api;
}
