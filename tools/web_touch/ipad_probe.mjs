// Misst im Web-Build, wie die Seite auf iPad-Pro-Größe skaliert (Canvas, Pixeldichte, UI-Größe).
// Aufruf: node tools/web_touch/ipad_probe.mjs <ausgabeordner> [breite hoehe dpr] [oben,rechts,unten,links]
// Server-Port: IV_PORT (Vorgabe 8377).
// Der letzte Wert stellt Ränder der Safe-Area nach (wie Notch/Home-Indicator), Vorgabe 24,0,20,0 (iPad Pro hochkant).
import { launch, sleep } from "./cdp.mjs";
import { mkdirSync } from "node:fs";
const out = process.argv[2] || "entwuerfe/klau_touch";
const w = +(process.argv[3] || 1024), h = +(process.argv[4] || 1366), dpr = +(process.argv[5] || 2);
const [top, right, bottom, left] = (process.argv[6] || "24,0,20,0").split(",").map(Number);
mkdirSync(out, { recursive: true });
const c = await launch({ port: 9344, width: w, height: h, mobile: true, dpr, log: `${out}/konsole_${w}x${h}.txt` });
try {
  try { await c.send("Emulation.setSafeAreaInsetsOverride", { insets: { top, right, bottom, left } }); }
  catch (e) { console.log("Safe-Area nicht nachstellbar: " + e.message); }
  await c.goto(`http://127.0.0.1:${process.env.IV_PORT || 8377}/`);
  await sleep(25000);
  console.log(await c.eval(`(() => { const s = getComputedStyle(document.getElementById('iv-rand') || document.body); return JSON.stringify({insets: [s.paddingTop, s.paddingRight, s.paddingBottom, s.paddingLeft], iw: innerWidth, ih: innerHeight, dpr: devicePixelRatio, cw: canvas.width, ch: canvas.height, cssw: canvas.clientWidth, cssh: canvas.clientHeight, rect: canvas.getBoundingClientRect().toJSON(), vv: visualViewport && [visualViewport.width, visualViewport.height, visualViewport.scale]}); })()`));
  await c.shot(`${out}/menue_${w}x${h}.png`);
} finally { await c.close(); }
