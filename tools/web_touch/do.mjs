// Fernbedienung für ein laufendes Test-Chrome (bleibt zwischen Aufrufen offen, behält sein Profil und damit den
// Shader-Zwischenspeicher). Aufruf: node tools/web_touch/do.mjs <port> <befehl> [<befehl> ...]
// Befehle: start[:w,h,dpr,mobil]  goto:<url>  size:w,h,dpr,mobil(0/1)  tap:x,y  click:x,y  rclick:x,y  move:x,y
//          wheel:x,y,dy  drag:x1,y1,x2,y2  pinch:cx,cy,r1,r2  twist:cx,cy,r,grad  key:Name[,code,vk]  text:abc
//          wait:sek  shot:datei.png  eval:<js>  log[:n]  stop
import { spawn } from "node:child_process";
import { writeFileSync, mkdirSync, readFileSync, existsSync } from "node:fs";
import { dirname } from "node:path";
const CHROME = process.env.CHROME || "C:/Program Files/Google/Chrome/Application/chrome.exe";
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const port = +process.argv[2];
const cmds = process.argv.slice(3);
const profile = (process.env.TEMP || "/tmp") + "/iv_chrome_profil_" + port;

async function page() {
  try { return (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((t) => t.type === "page"); } catch { return null; }
}
if (cmds[0] && cmds[0].startsWith("start")) {
  const [w = 1280, h = 720] = (cmds[0].split(":")[1] || "").split(",").filter(Boolean).map(Number);
  if (!(await page())) {
    spawn(CHROME, ["--headless=new", `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, "--no-first-run", "--disable-extensions", "--lang=de", "--mute-audio", "--autoplay-policy=no-user-gesture-required", "--enable-gpu", "--use-angle=d3d11", "--ignore-gpu-blocklist", `--window-size=${w},${h}`, "about:blank"], { stdio: "ignore", detached: true }).unref();
    for (let i = 0; i < 60 && !(await page()); i++) await sleep(250);
  }
}
const target = await page();
if (!target) { console.log("kein Chrome auf Port " + port + " (erst: start)"); process.exit(1); }
const ws = new WebSocket(target.webSocketDebuggerUrl);
await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
let id = 0; const wait = new Map(); const lines = [];
ws.onmessage = (m) => {
  const d = JSON.parse(m.data);
  if (d.id && wait.has(d.id)) { const [r, j] = wait.get(d.id); wait.delete(d.id); d.error ? j(new Error(d.error.message)) : r(d.result); return; }
  if (d.method === "Runtime.consoleAPICalled") lines.push(`[${d.params.type}] ` + d.params.args.map((a) => a.value ?? a.description ?? "").join(" "));
  if (d.method === "Runtime.exceptionThrown") lines.push("[exception] " + (d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text));
};
const send = (method, params = {}, timeout = 30000) => new Promise((r, j) => {
  const n = ++id; wait.set(n, [r, j]); ws.send(JSON.stringify({ id: n, method, params }));
  setTimeout(() => { if (wait.has(n)) { wait.delete(n); j(new Error("Zeit abgelaufen: " + method)); } }, timeout);
});
await send("Runtime.enable"); await send("Page.enable");
// Die Geräte-Emulation hängt an der DevTools-Sitzung: nach jedem neuen Aufruf wieder setzen (zuletzt gewählte Größe).
const sizeFile = profile + "_groesse.json";
async function setSize(n) {
  writeFileSync(sizeFile, JSON.stringify(n));
  await send("Emulation.setDeviceMetricsOverride", { width: n[0], height: n[1], deviceScaleFactor: n[2] || 1, mobile: !!n[3] });
  await send("Emulation.setTouchEmulationEnabled", { enabled: !!n[3], maxTouchPoints: 5 });
}
if (existsSync(sizeFile)) await setSize(JSON.parse(readFileSync(sizeFile, "utf8")));
const touch = (type, pts) => send("Input.dispatchTouchEvent", { type, touchPoints: pts.map((p, i) => ({ x: p[0], y: p[1], id: i + 1 })) });
async function fingers(paths, ms = 25) {
  const n = paths[0].length;
  for (let i = 0; i < n; i++) { await touch(i === 0 ? "touchStart" : "touchMove", paths.map((p) => p[i])); await sleep(ms); }
  await touch("touchEnd", []);
}
const lerp = (a, b, n) => Array.from({ length: n + 1 }, (_, i) => a + ((b - a) * i) / n);
for (const c of cmds) {
  const k = c.indexOf(":"); const name = k < 0 ? c : c.slice(0, k); const arg = k < 0 ? "" : c.slice(k + 1);
  const n = arg.split(",").map(Number);
  try {
    if (name === "start") { if (n.length >= 2 && n[0]) await setSize(n); }
    else if (name === "goto") { await send("Page.navigate", { url: arg }); }
    else if (name === "size") { await setSize(n); }
    else if (name === "tap") { await touch("touchStart", [[n[0], n[1]]]); await sleep(70); await touch("touchEnd", []); }
    else if (name === "click" || name === "rclick") { const button = name === "click" ? "left" : "right"; await send("Input.dispatchMouseEvent", { type: "mouseMoved", x: n[0], y: n[1] }); await sleep(40); await send("Input.dispatchMouseEvent", { type: "mousePressed", x: n[0], y: n[1], button, clickCount: 1 }); await sleep(70); await send("Input.dispatchMouseEvent", { type: "mouseReleased", x: n[0], y: n[1], button, clickCount: 1 }); }
    else if (name === "move") { await send("Input.dispatchMouseEvent", { type: "mouseMoved", x: n[0], y: n[1] }); }
    else if (name === "wheel") { await send("Input.dispatchMouseEvent", { type: "mouseWheel", x: n[0], y: n[1], deltaX: 0, deltaY: n[2] }); }
    else if (name === "drag") { const xs = lerp(n[0], n[2], 12), ys = lerp(n[1], n[3], 12); await fingers([xs.map((x, i) => [x, ys[i]])]); }
    else if (name === "pinch") { const rs = lerp(n[2], n[3], 12); await fingers([rs.map((r) => [n[0] - r, n[1]]), rs.map((r) => [n[0] + r, n[1]])]); }
    else if (name === "twist") { const as = lerp(0, (n[3] * Math.PI) / 180, 12); await fingers([as.map((a) => [n[0] - n[2] * Math.cos(a), n[1] - n[2] * Math.sin(a)]), as.map((a) => [n[0] + n[2] * Math.cos(a), n[1] + n[2] * Math.sin(a)])]); }
    else if (name === "key") { const p = arg.split(","); const ev = { key: p[0], code: p[1] || p[0], windowsVirtualKeyCode: +(p[2] || 0), nativeVirtualKeyCode: +(p[2] || 0) }; await send("Input.dispatchKeyEvent", { type: "keyDown", ...ev }); await sleep(60); await send("Input.dispatchKeyEvent", { type: "keyUp", ...ev }); }
    else if (name === "text") { await send("Input.insertText", { text: arg }); }
    else if (name === "wait") { await sleep(n[0] * 1000); }
    else if (name === "shot") { mkdirSync(dirname(arg), { recursive: true }); const r = await send("Page.captureScreenshot", { format: "png" }, 60000); writeFileSync(arg, Buffer.from(r.data, "base64")); }
    else if (name === "eval") { const r = await send("Runtime.evaluate", { expression: arg, returnByValue: true, awaitPromise: true }); console.log(JSON.stringify(r.result?.value)); }
    else if (name === "log") { for (const l of lines.slice(-(n[0] || 30))) console.log(l.slice(0, 300)); }
    else if (name === "stop") { try { await send("Browser.close", {}, 3000); } catch {} }
    else console.log("unbekannt: " + c);
  } catch (e) { console.log(`${c}: ${e.message}`); }
}
ws.close();
process.exit(0);
