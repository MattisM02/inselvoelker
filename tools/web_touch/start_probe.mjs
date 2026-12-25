// Lädt den Web-Build, misst die Zeit bis zum ersten Menübild und schreibt Konsole + Bild.
// Aufruf: node tools/web_touch/start_probe.mjs <ausgabeordner> [breite hoehe] [sekunden]  (Server-Port: IV_PORT, Vorgabe 8377)
import { launch, sleep } from "./cdp.mjs";
import { mkdirSync } from "node:fs";
const out = process.argv[2] || "entwuerfe/web_touch/web";
const w = +(process.argv[3] || 1280), h = +(process.argv[4] || 720), secs = +(process.argv[5] || 40);
mkdirSync(out, { recursive: true });
const c = await launch({ width: w, height: h, log: `${out}/konsole_start.txt` });
try {
  const t0 = Date.now();
  await c.goto(`http://127.0.0.1:${process.env.IV_PORT || 8377}/index.html`);
  for (let s = 0; s < secs; s += 5) {
    await sleep(5000);
    let info = "?";
    try {
      info = await c.eval(`(() => { const cv = document.querySelector('canvas'); const st = document.getElementById('status'); return JSON.stringify({cw: cv && cv.width, ch: cv && cv.height, status: st && getComputedStyle(st).display, t: performance.now()|0}); })()`, 4000);
    } catch (e) { info = "HAENGT: " + e.message; }
    console.log(`${((Date.now() - t0) / 1000) | 0}s ${info}`);
  }
  try { await c.shot(`${out}/start_${w}x${h}.png`); console.log("Bild ok"); } catch (e) { console.log("Bild: " + e.message); }
  try {
    console.log(await c.eval(`(() => { const g = document.createElement('canvas').getContext('webgl2'); const e = g.getExtension('WEBGL_debug_renderer_info'); return e ? g.getParameter(e.UNMASKED_RENDERER_WEBGL) : 'kein Name'; })()`, 4000));
  } catch (e) { console.log("GL: " + e.message); }
} finally {
  await c.close();
}
console.log("Konsole: " + c.lines.length + " Zeilen");
