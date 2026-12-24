// Misst im Web-Build, wie die Seite auf iPad-Pro-Größe skaliert (Canvas, Pixeldichte, UI-Größe).
// Aufruf: node tools/web_touch/ipad_probe.mjs <ausgabeordner> [breite hoehe dpr]
import { launch, sleep } from "./cdp.mjs";
import { mkdirSync } from "node:fs";
const out = process.argv[2] || "entwuerfe/klau_touch";
const w = +(process.argv[3] || 1024), h = +(process.argv[4] || 1366), dpr = +(process.argv[5] || 2);
mkdirSync(out, { recursive: true });
const c = await launch({ port: 9344, width: w, height: h, mobile: true, dpr, log: `${out}/konsole_${w}x${h}.txt` });
try {
  await c.goto("http://127.0.0.1:8377/");
  await sleep(25000);
  console.log(await c.eval(`JSON.stringify({iw: innerWidth, ih: innerHeight, dpr: devicePixelRatio, cw: canvas.width, ch: canvas.height, cssw: canvas.clientWidth, cssh: canvas.clientHeight, rect: canvas.getBoundingClientRect().toJSON(), vv: visualViewport && [visualViewport.width, visualViewport.height, visualViewport.scale]})`));
  await c.shot(`${out}/menue_${w}x${h}.png`);
} finally { await c.close(); }
