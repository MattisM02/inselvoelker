// Lässt die Release-Prüfung (--qa-autoplay: ganze Partie gegen 3 Computer, speichern, laden, Sieg) im Web-Build
// laufen, macht alle paar Sekunden ein Bild und misst Bildrate und Blockaden.
// Aufruf: node tools/web_touch/qa_lauf.mjs <ausgabeordner> [höchstens sekunden] [breite hoehe]
import { launch, sleep } from "./cdp.mjs";
import { mkdirSync } from "node:fs";
const out = process.argv[2] || "entwuerfe/web_touch/web/qa";
const max = +(process.argv[3] || 900), w = +(process.argv[4] || 1280), h = +(process.argv[5] || 720);
mkdirSync(out, { recursive: true });
const c = await launch({ port: +(process.env.IV_PORT || 9333), width: w, height: h, log: `${out}/konsole.txt` });
await c.send("Page.addScriptToEvaluateOnNewDocument", { source: `(() => {
  const Z = (window.__z = { long: [], frames: 0, gaps: [] });
  new PerformanceObserver((l) => { for (const e of l.getEntries()) Z.long.push([e.startTime | 0, e.duration | 0]); }).observe({ entryTypes: ["longtask"] });
  let last = performance.now();
  const raf = (t) => { Z.frames++; Z.gaps.push(t - last); last = t; requestAnimationFrame(raf); }; requestAnimationFrame(raf);
})()` });
// IV_CPU=4 bremst die CPU vierfach (grobe Näherung für ein schwaches Gerät; die Grafikkarte bleibt schnell).
if (process.env.IV_CPU) await c.send("Emulation.setCPUThrottlingRate", { rate: +process.env.IV_CPU });
let done = "ZEIT ABGELAUFEN";
try {
  await c.goto("http://127.0.0.1:8377/?a=--qa-autoplay" + (process.env.IV_ARGS ? "," + process.env.IV_ARGS : ""));
  let n = 0;
  for (let s = 0; s < max; s += 10) {
    await sleep(10000);
    let st = null;
    try {
      st = JSON.parse(await c.eval(`(() => { const Z = window.__z; const g = Z.gaps.splice(0); g.sort((a, b) => a - b); const sum = g.reduce((a, b) => a + b, 0); const lg = Z.long.splice(0); return JSON.stringify({ n: g.length, fps: g.length ? Math.round(10000 * g.length / sum) / 10 : 0, p50: g.length ? Math.round(g[g.length >> 1]) : 0, p99: g.length ? Math.round(g[(g.length * 0.99) | 0]) : 0, max: g.length ? Math.round(g[g.length - 1]) : 0, lang: lg.filter((l) => l[1] >= 100).map((l) => l[1]), heap: performance.memory ? (performance.memory.usedJSHeapSize / 1048576) | 0 : -1 }); })()`, 8000));
    } catch (e) { st = { fehler: e.message }; }
    console.log(`${s + 10}s ${JSON.stringify(st)}`);
    if (s % 30 === 0) { try { await c.shot(`${out}/bild_${String(n++).padStart(3, "0")}_${s + 10}s.png`); } catch {} }
    const end = c.lines.find((l) => /RELEASE_AUTOPLAY (OK|FEHLER)/.test(l));
    if (end) { done = end; try { await c.shot(`${out}/bild_ende.png`); } catch {} break; }
  }
} finally { await c.close(); }
console.log("ERGEBNIS: " + done);
const errs = c.lines.filter((l) => /\[error\]|exception|ERROR|WARNING/.test(l));
console.log(`Konsole: ${c.lines.length} Zeilen, davon Fehler/Warnungen: ${errs.length}`);
