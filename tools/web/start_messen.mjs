// Misst den Start des Web-Builds in einem frischen Chrome (eigenes Profil = erster Besuch, leerer Shader-Speicher)
// und nimmt auf Wunsch alle Shader-Programme auf, die das Spiel übersetzt (für tools/web/shader_vorrat, docs/web.md).
// Aufruf: node tools/web/start_messen.mjs [--url=http://127.0.0.1:8377/] [--sekunden=70] [--bild=datei.png]
//         [--zweimal] (danach im selben Profil neu laden = zweiter Besuch) [--aufnehmen=datei.json]
//         [--tasten=Escape,Enter,2000,klick:640x360] (nach der Wartezeit: Tasten, Pausen in ms, Klicks)
//         [--danach=20] (Sekunden nach den Tasten weiter messen)
//         [--fruehbild=datei.png] [--fruehbild_ms=1500] (Bild vom Ladebild kurz nach dem Aufruf)
//         [--bis=TEXT] (statt die volle Wartezeit: weiter, sobald eine Zeile der Konsole auf den Ausdruck TEXT passt)
//         [--breite=1280] [--hoehe=720] [--erwarte=TEXT] (Exit 1, wenn die Konsole TEXT nie gemeldet hat; für die CI)
//         [--verbiete=TEXT] (Exit 1, wenn eine Zeile der Konsole TEXT enthält, z. B. CSP-Verstoss)
//         [--dazu] (Aufnahme in eine vorhandene Datei einfügen statt sie zu ersetzen); Dateien auf .bin sind gzip
// Ausgabe: JSON mit Stillständen (Bilder über 100 ms), Zeit in den WebGL-Aufrufen, Zahl der Programme, Marken
// (das Spiel meldet sie mit print("IV_MARKE name")) und Fehlern der Konsole.
import { writeFileSync, readFileSync, existsSync } from "node:fs";
import { gzipSync, gunzipSync } from "node:zlib";
import { launch, sleep } from "./cdp.mjs";

const arg = (name, def) => {
  const a = process.argv.find((x) => x === `--${name}` || x.startsWith(`--${name}=`));
  if (!a) return def;
  return a.includes("=") ? a.slice(a.indexOf("=") + 1) : true;
};
const URL_ = arg("url", "http://127.0.0.1:8377/");
const SEK = Number(arg("sekunden", 70));
const DANACH = Number(arg("danach", 0));
const BIS = String(arg("bis", ""));
const TASTEN = String(arg("tasten", "")).split(",").filter((x) => x);
const VK = { Enter: 13, Escape: 27, ArrowUp: 38, ArrowDown: 40, ArrowLeft: 37, ArrowRight: 39, Tab: 9, " ": 32 };

// Läuft in der Seite vor dem Spiel: Stillstände, Zeiten der WebGL-Aufrufe, Aufnahme der Programme.
const HAKEN = `(() => {
  window.__raf = []; window.__gl = {}; window.__sh = []; window.__marken = []; window.__erw = []; window.__attr = null; window.__menue = null;
  // Die Seite setzt window.ivBereit; das Spiel ruft es beim ersten Bild des Menüs: bis hierhin zählt „fürs Menü“.
  let bereit = null;
  Object.defineProperty(window, "ivBereit", { configurable: true,
    set(f) { bereit = f; },
    get() { return function () { if (window.__menue === null) window.__menue = window.__sh.length; return bereit && bereit(); }; } });
  let last = performance.now();
  const f = (t) => { if (t - last > 100) window.__raf.push([Math.round(last), Math.round(t - last)]); last = t; requestAnimationFrame(f); };
  requestAnimationFrame(f);
  const P = WebGL2RenderingContext.prototype;
  const ge = P.getExtension;
  P.getExtension = function (n) { if (!window.__erw.includes(n)) window.__erw.push(n); return ge.call(this, n); };
  const gc = HTMLCanvasElement.prototype.getContext;
  HTMLCanvasElement.prototype.getContext = function (t, a) { if (t === "webgl2" && !window.__attr) window.__attr = a || {}; return gc.call(this, t, a); };
  const src = new WeakMap(), typ = new WeakMap(), prog = new WeakMap();
  const rec = (pr) => { let r = prog.get(pr); if (!r) { r = { v: "", f: "", a: [], t: null, m: 0 }; prog.set(pr, r); } return r; };
  const vor = {
    createShader: null,
    shaderSource: function (s, text) { src.set(s, text); },
    attachShader: function (pr, s) { rec(pr)[typ.get(s)] = src.get(s); },
    bindAttribLocation: function (pr, i, n) { rec(pr).a.push([i, n]); },
    transformFeedbackVaryings: function (pr, v, m) { const r = rec(pr); r.t = Array.from(v); r.m = m === this.INTERLEAVED_ATTRIBS ? 1 : 0; },
    linkProgram: function (pr) { window.__sh.push(JSON.parse(JSON.stringify(rec(pr)))); },
  };
  for (const name of ["createShader", "shaderSource", "attachShader", "bindAttribLocation", "transformFeedbackVaryings",
      "compileShader", "linkProgram", "getProgramParameter", "getShaderParameter", "getUniformLocation",
      "getUniformBlockIndex", "getProgramInfoLog", "texImage2D", "compressedTexImage2D", "texSubImage2D", "bufferData",
      "readPixels", "getProgramBinary", "drawElements", "drawArrays", "drawElementsInstanced", "drawArraysInstanced"]) {
    const orig = P[name];
    if (!orig) continue;
    P[name] = function () {
      if (vor[name]) vor[name].apply(this, arguments);
      const t = performance.now();
      const r = orig.apply(this, arguments);
      const g = window.__gl[name] || (window.__gl[name] = [0, 0]);
      g[0] += 1; g[1] += performance.now() - t;
      if (name === "createShader") typ.set(r, arguments[0] === this.VERTEX_SHADER ? "v" : "f");
      return r;
    };
  }
  const log = console.log;
  console.log = function () {
    try { const s = String(arguments[0]); if (s.startsWith("IV_MARKE")) window.__marken.push([Math.round(performance.now()), s.slice(9)]); } catch (e) {}
    return log.apply(this, arguments);
  };
})();`;

async function lauf(b, name) {
  await b.goto(URL_);
  const frueh = arg("fruehbild", "");
  if (frueh && name === "erster") { await sleep(Number(arg("fruehbild_ms", 1500))); try { await b.shot(String(frueh)); } catch {} }
  for (let t = 0; t < SEK * 1000; t += 500) {
    await sleep(500);
    if (BIS && b.lines.some((l) => new RegExp(BIS).test(l))) break;
  }
  for (const t of TASTEN) {
    if (/^\d+$/.test(t)) await sleep(Number(t));
    else if (t.startsWith("klick:")) { const [x, y] = t.slice(6).split("x").map(Number); await b.click(x, y); }
    else { await b.key(t, t, VK[t] || 0); await sleep(350); }
  }
  if (DANACH > 0) await sleep(DANACH * 1000);
  const r = JSON.parse(await b.eval("JSON.stringify({raf: window.__raf, gl: window.__gl, glvw: window.__gl_vw, erw: window.__erw, attr: window.__attr, menue: window.__menue, sh: window.__sh, marken: window.__marken})", 60000));
  const bild = arg("bild", "");
  if (bild) await b.shot(String(bild).replace(".png", name === "erster" ? ".png" : "_zweiter.png"));
  const gl = {};
  for (const k of Object.keys(r.gl)) if (r.gl[k][1] >= 5) gl[k] = [r.gl[k][0], Math.round(r.gl[k][1])];
  return {
    lauf: name,
    stillstand_ms: r.raf.reduce((a, x) => a + x[1], 0),
    laengster_ms: r.raf.reduce((a, x) => Math.max(a, x[1]), 0),
    stillstaende: r.raf.filter((x) => x[1] >= 250).slice(0, 60),
    programme: r.sh.length, gl, glvw: r.glvw && r.glvw.getProgramParameter, marken: r.marken,
    konsole: b.lines.filter((l) => /RELEASE_AUTOPLAY/.test(l)).slice(-3),
    fehler: b.lines.filter((l) => /\[(error|exception|log:error)\]/.test(l) && !/AudioContext|shader_vorrat/.test(l)).slice(0, 20),
    sh: r.sh, erw: r.erw, attr: r.attr, menue: r.menue,
  };
}

const b = await launch({ port: Number(arg("port", 9351)), width: Number(arg("breite", 1280)), height: Number(arg("hoehe", 720)) });
await b.init(HAKEN);
const out = [];
try {
  const erster = await lauf(b, "erster");
  const ziel = arg("aufnehmen", "");
  if (ziel) {
    // Gleiche Programme nur einmal; gleiche Quelltexte als Verweis in eine Tabelle (spart Platz).
    const texte = [], idx = new Map(), seen = new Set(), progs = [];
    const ref = (s) => { if (!idx.has(s)) { idx.set(s, texte.length); texte.push(s); } return idx.get(s); };
    const gz = String(ziel).endsWith(".bin");
    let alt = [];
    // „menue“: so viele Programme (vom Anfang der Liste) braucht das Menü; die Seite wärmt sie vor dem Start vor,
    // den Rest danach im Hintergrund.
    let menue = erster.menue ?? erster.sh.length;
    if (arg("dazu", false) && existsSync(String(ziel))) {
      const roh = readFileSync(String(ziel));
      const d = JSON.parse(gz ? gunzipSync(roh).toString("utf8") : roh.toString("utf8"));
      alt = d.progs.map((p) => ({ v: d.texte[p.v], f: d.texte[p.f], a: p.a, t: p.t, m: p.m }));
      menue = d.menue ?? alt.length;
    }
    // Ohne vorhandene Datei zählt „menue“ rohe Aufrufe: in die Zahl verschiedener Programme umrechnen.
    const roh_menue = alt.length ? -1 : menue;
    const alle = alt.concat(erster.sh);
    for (let i = 0; i < alle.length; i++) {
      const s = alle[i];
      if (i === roh_menue) menue = progs.length;
      const key = JSON.stringify(s);
      if (seen.has(key)) continue;
      seen.add(key);
      progs.push({ v: ref(s.v), f: ref(s.f), a: s.a, t: s.t, m: s.m });
    }
    menue = Math.min(menue, progs.length);
    const text = JSON.stringify({ erw: erster.erw, attr: erster.attr, menue, texte, progs });
    const bytes = gz ? gzipSync(Buffer.from(text, "utf8"), { level: 9 }) : Buffer.from(text, "utf8");
    writeFileSync(String(ziel), bytes);
    erster.aufnahme = { programme: progs.length, menue, davor: alt.length, texte: texte.length, bytes_roh: text.length, bytes_datei: bytes.length };
  }
  delete erster.sh;
  erster.erw = erster.erw.length;
  out.push(erster);
  if (arg("zweimal", false)) {
    const zweiter = await lauf(b, "zweiter");
    delete zweiter.sh; delete zweiter.erw;
    out.push(zweiter);
  }
} finally {
  await b.close();
}
const ERWARTE = String(arg("erwarte", ""));
const erfuellt = !ERWARTE || b.lines.some((l) => l.includes(ERWARTE));
if (!erfuellt) {
  console.log(`FEHLER: „${ERWARTE}“ kam nicht. Letzte Zeilen der Konsole:`);
  for (const l of b.lines.slice(-25)) console.log("  " + l);
  process.exitCode = 1;
}
// --verbiete=TEXT: Exit 1, sobald eine Zeile der Konsole TEXT enthält (z. B. CSP-Verstoss aus tools/web/iv_web.js).
const VERBIETE = String(arg("verbiete", ""));
const verboten = VERBIETE ? b.lines.filter((l) => l.includes(VERBIETE)) : [];
if (verboten.length) {
  console.log(`FEHLER: „${VERBIETE}“ in der Konsole:`);
  for (const l of verboten.slice(0, 25)) console.log("  " + l);
  process.exitCode = 1;
}
if (arg("kurz", false)) {
  for (const r of out) console.log(`${r.lauf}: Stillstand ${r.stillstand_ms} ms (längster ${r.laengster_ms} ms), ${r.programme} Programme` +
    (r.konsole.length ? `, ${r.konsole[r.konsole.length - 1]}` : "") +
    (r.aufnahme ? `, Vorrat ${r.aufnahme.programme} Programme (${r.aufnahme.menue} fürs Menü), ${r.aufnahme.bytes_datei} Bytes` : "") + (r.fehler.length ? `, Fehler: ${r.fehler.join(" | ")}` : ""));
} else {
  console.log(JSON.stringify(out, null, 1));
}
