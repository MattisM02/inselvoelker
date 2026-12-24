// Rechenzeit je Bild im Browser (W4): misst, wie lange das Spiel je Bild im Hauptfaden rechnet, und den Abstand
// der Bilder, im Menü und in einer laufenden Partie, für mehrere Bildschirmgrößen.
// Aufruf: node tools/web/bild_messen.mjs [--url=http://127.0.0.1:8377/] [--port=9401] [--bild=ordner]
//         [--drossel=4] (Prozessor künstlich bremsen: 4 = etwa ein Mittelklasse-Handy)
// Die Grafikkarte dieses Rechners ist viel schneller als die eines Handys: Aussagekräftig ist die Rechenzeit
// (cpu), nicht der Bildabstand.
import { launch, sleep } from "./cdp.mjs";

const arg = (name, def) => {
  const a = process.argv.find((x) => x.startsWith(`--${name}=`));
  return a ? a.slice(name.length + 3) : def;
};
const URL_ = arg("url", "http://127.0.0.1:8377/");
const BILD = arg("bild", "");
const DROSSEL = Number(arg("drossel", 1));
const FAELLE = [
  { name: "pc_1280x720", w: 1280, h: 720, dpr: 1, mobile: false },
  { name: "handy_844x390_x3", w: 844, h: 390, dpr: 3, mobile: true },
  { name: "tablet_1180x820_x2", w: 1180, h: 820, dpr: 2, mobile: true },
];

const HAKEN = `(() => {
  window.__cpu = []; window.__abstand = [];
  const echt = window.requestAnimationFrame.bind(window);
  let zuletzt = 0;
  window.requestAnimationFrame = (f) => echt((t) => {
    const a = performance.now();
    if (zuletzt) window.__abstand.push(a - zuletzt);
    zuletzt = a;
    try { return f(t); } finally { window.__cpu.push(performance.now() - a); }
  });
})();`;

const werte = (a) => {
  if (!a.length) return null;
  const s = [...a].sort((x, y) => x - y);
  const q = (p) => Math.round(s[Math.min(s.length - 1, Math.floor(p * s.length))] * 10) / 10;
  return { n: s.length, median: q(0.5), p95: q(0.95), max: q(1) };
};

const out = [];
let port = Number(arg("port", 9401));
for (const f of FAELLE) {
  const b = await launch({ port: port++, width: f.w, height: f.h, dpr: f.dpr, mobile: f.mobile });
  await b.init(HAKEN);
  if (DROSSEL > 1) await b.send("Emulation.setCPUThrottlingRate", { rate: DROSSEL });
  await b.goto(URL_);
  // Warten, bis das Menü steht (Ladebild weg) und die Shader im Hintergrund fertig sind.
  for (let i = 0; i < 240; i++) {
    await sleep(500);
    // Ohne Shader-Vorrat steht die Seite beim ersten Start lange still: Dann antwortet sie nicht, weiter warten.
    const weg = await b.eval("!!document.getElementById('lade') ? getComputedStyle(document.getElementById('lade')).display === 'none' : true", 60000).catch(() => false);
    if (weg) break;
  }
  await sleep(20000);
  const messe = async (sek) => {
    await b.eval("window.__cpu = []; window.__abstand = []; 1");
    await sleep(sek * 1000);
    const r = await b.eval("({ cpu: window.__cpu, abstand: window.__abstand, cw: document.querySelector('canvas').width, ch: document.querySelector('canvas').height })");
    return { cpu_ms: werte(r.cpu.slice(5)), abstand_ms: werte(r.abstand.slice(5)), canvas: `${r.cw}x${r.ch}` };
  };
  const cx = f.w / 2, cy = f.h * 0.83;
  if (f.mobile) await b.tap(cx, cy); else await b.click(cx, cy);
  await sleep(500);
  await b.key("Escape", "Escape", 27);
  await sleep(1000);
  const menue = await messe(8);
  if (BILD) await b.shot(`${BILD}/${f.name}_menue.png`);
  // Neue Partie mit Vorgaben: Enter (Neue Partie), Enter (Start), Enter (Sitzplatz), Enter.
  for (const ms of [2500, 1500, 1500, 4000]) {
    await b.key("Enter", "Enter", 13);
    await sleep(ms);
  }
  const partie = await messe(12);
  if (BILD) await b.shot(`${BILD}/${f.name}_partie.png`);
  const fehler = b.lines.filter((l) => /error/i.test(l) && !/AudioContext|shader_vorrat/.test(l)).slice(0, 3);
  out.push({ fall: f.name, drossel: DROSSEL, menue, partie, fehler });
  await b.close();
}
for (const o of out) {
  console.log(`${o.fall} (Bremse ${o.drossel}x)`);
  for (const k of ["menue", "partie"]) {
    const m = o[k];
    console.log(`  ${k}: Bild ${m.canvas}, Rechenzeit Median ${m.cpu_ms?.median} ms, 95 % ${m.cpu_ms?.p95} ms, max ${m.cpu_ms?.max} ms; ` +
      `Abstand Median ${m.abstand_ms?.median} ms, 95 % ${m.abstand_ms?.p95} ms (${m.cpu_ms?.n} Bilder)`);
  }
  if (o.fehler.length) console.log("  Fehler: " + o.fehler.join(" | "));
}
