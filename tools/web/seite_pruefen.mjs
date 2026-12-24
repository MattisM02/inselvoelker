// Angriffsprüfung der eigenen Web-Seite (docs/security.md, Teil 2 und 4): startet einen eigenen Server NUR auf
// 127.0.0.1 für den lokalen Export (builds/web) und prüft im frischen Chrome, ob die Seite läuft und ob die
// Schutzmaßnahmen wirklich greifen. Nie gegen einen fremden oder entfernten Rechner richten.
// Aufruf (nach sh tools/export_web.sh): node tools/web/seite_pruefen.mjs [--ordner=builds/web] [--sekunden=90]
// Exit 1, wenn eine Prüfung fehlschlägt.
import { createServer } from "node:http";
import { readFileSync, existsSync } from "node:fs";
import { join, extname, normalize } from "node:path";
import { launch, sleep } from "./cdp.mjs";

const arg = (name, def) => {
  const a = process.argv.find((x) => x.startsWith(`--${name}=`));
  return a ? a.slice(a.indexOf("=") + 1) : def;
};
const ORDNER = arg("ordner", "builds/web");
const SEK = Number(arg("sekunden", 90));
const ARTEN = { ".html": "text/html; charset=utf-8", ".js": "text/javascript", ".css": "text/css", ".wasm": "application/wasm",
  ".png": "image/png", ".json": "application/json", ".pck": "application/octet-stream", ".bin": "application/octet-stream" };

// Kleiner Server: liefert den Export, auf Wunsch mit verfälschtem iv_web.js (SRI-Probe) und einem fremden Skript.
let verfaelscht = false;
const server = createServer((req, res) => {
  const pfad = decodeURIComponent(new URL(req.url, "http://x").pathname);
  // Eigenes Skript (erlaubt), das in der Seite eval versucht: Runtime.evaluate selbst ist von der Richtlinie ausgenommen.
  if (pfad === "/iv_probe.js") {
    res.writeHead(200, { "content-type": "text/javascript" });
    return res.end(`window.__probe = {};
      try { eval("1"); window.__probe.eval = "erlaubt"; } catch (e) { window.__probe.eval = e.name; }
      try { new Function("return 1")(); window.__probe.func = "erlaubt"; } catch (e) { window.__probe.func = e.name; }
      try { setTimeout("window.__probe.timer = 1", 0); } catch (e) { }`);
  }
  const rel = normalize(pfad === "/" ? "index.html" : pfad.slice(1));
  if (rel.startsWith("..") || !existsSync(join(ORDNER, rel))) {
    res.writeHead(404);
    return res.end();
  }
  let body = readFileSync(join(ORDNER, rel));
  if (verfaelscht && rel === "iv_web.js") body = Buffer.concat([body, Buffer.from("\nwindow.__boese = 1;\n")]);
  res.writeHead(200, { "content-type": ARTEN[extname(rel)] || "application/octet-stream" });
  res.end(body);
});
await new Promise((r) => server.listen(0, "127.0.0.1", r));
const PORT = server.address().port;
const FREMD = await new Promise((r) => {
  const s = createServer((q, a) => { a.writeHead(200, { "content-type": "text/javascript", "access-control-allow-origin": "*" }); a.end("window.__fremd = 1;"); });
  s.listen(0, "127.0.0.1", () => r(s));
});
const FREMD_PORT = FREMD.address().port;

// Vor allem anderen: Verstöße und den Ruf ivBereit mitzählen.
const HAKEN = `(() => {
  window.__csp = [];
  document.addEventListener("securitypolicyviolation", (e) => window.__csp.push(e.violatedDirective + " " + (e.blockedURI || "inline")));
  window.__bereit = 0;
  let f = null;
  Object.defineProperty(window, "ivBereit", { configurable: true, set(v) { f = v; },
    get() { return function () { window.__bereit++; return f && f(); }; } });
})();`;

const ergebnis = [];
const pruefe = (name, ok, info = "") => {
  ergebnis.push({ name, ok: !!ok, info });
  console.log(`${ok ? "OK    " : "FEHLER"} ${name}${info ? " – " + info : ""}`);
};
const warte = async (b, ausdruck, sek) => {
  for (let i = 0; i < sek * 4; i++) {
    if (await b.eval(ausdruck).catch(() => false)) return true;
    await sleep(250);
  }
  return false;
};

// Die Seite unter einem fremden Namen (spiel.test) zeigen: dann gilt sie nicht als lokal (?arg= wirkungslos).
const b = await launch({ port: 9396, extra: [`--host-resolver-rules=MAP spiel.test 127.0.0.1`] });
try {
  await b.init(HAKEN);

  // 1. Normalbetrieb: Spiel startet, Seite und Spiel sprechen nur über ivWeb.
  await b.goto(`http://127.0.0.1:${PORT}/`);
  pruefe("Spiel meldet das erste Bild (ivBereit)", await warte(b, "window.__bereit > 0", SEK));
  pruefe("Ladebild ist weg", await warte(b, "!document.getElementById('lade')", 5));
  pruefe("ivWeb vorhanden und eingefroren", await b.eval("!!window.ivWeb && Object.isFrozen(window.ivWeb)"));
  pruefe("Privates Fenster erkannt (0 oder 1)", [0, 1].includes(await b.eval("ivWeb.privatStand()")));
  pruefe("Ordner der Seite", (await b.eval("ivWeb.ordner()")) === `http://127.0.0.1:${PORT}/`);
  pruefe("Musikpaket nachgeladen", await warte(b, "performance.getEntriesByType('resource').some((r) => /musik_[0-9a-f]+\\.pck/.test(r.name))", 30));
  const csp = await b.eval("window.__csp");
  pruefe("Kein Verstoß gegen die Inhaltsrichtlinie beim Spielen", csp.length === 0, csp.join(" | "));

  // 2. Angriffe in der laufenden Seite: alles muss die Inhaltsrichtlinie abfangen.
  const angriff = (await b.eval(`(async () => {
    const r = {};
    const s = document.createElement("script"); s.textContent = "window.__inline = 1;"; document.body.appendChild(s);
    await new Promise((ok) => { const x = document.createElement("script"); x.src = "iv_probe.js"; x.onload = ok; x.onerror = ok; document.body.appendChild(x); });
    Object.assign(r, window.__probe || { eval: "Probe fehlt", func: "Probe fehlt" });
    await new Promise((ok) => { const x = document.createElement("script"); x.src = "http://127.0.0.1:${FREMD_PORT}/fremd.js"; x.onload = ok; x.onerror = ok; document.body.appendChild(x); });
    try { await fetch("http://127.0.0.1:${FREMD_PORT}/fremd.js"); r.fetch = "erlaubt"; } catch (e) { r.fetch = "blockiert"; }
    const st = document.createElement("style"); st.textContent = "body { --boese: 1; }"; document.head.appendChild(st);
    r.style = getComputedStyle(document.body).getPropertyValue("--boese").trim() || "blockiert";
    const d = document.createElement("div"); d.setAttribute("onclick", "window.__klick = 1"); document.body.appendChild(d); d.click();
    const f = document.createElement("iframe"); f.src = "data:text/html,<script>parent.__frame=1<\/script>"; document.body.appendChild(f);
    await new Promise((ok) => setTimeout(ok, 500));
    r.timer = window.__probe && window.__probe.timer === 1;
    r.inline = window.__inline === 1; r.fremd = window.__fremd === 1; r.klick = window.__klick === 1; r.frame = window.__frame === 1;
    r.ivWebUeberschreiben = (() => {
      if (!window.ivWeb) return false;
      try { window.ivWeb.bereit = () => 0; } catch (e) { }
      return window.ivWeb.bereit.toString().includes("ivBereit");
    })();
    return r;
  })()`)) || {};
  pruefe("Eingeschleustes Inline-Skript blockiert", angriff.inline === false);
  pruefe("eval blockiert", angriff.eval === "EvalError", angriff.eval);
  pruefe("new Function blockiert", angriff.func === "EvalError", angriff.func);
  pruefe("setTimeout mit Text blockiert", angriff.timer === false);
  pruefe("Skript von fremdem Server blockiert", angriff.fremd === false);
  pruefe("Verbindung zu fremdem Server blockiert", angriff.fetch === "blockiert");
  pruefe("Eingeschleuster <style> blockiert", angriff.style === "blockiert", angriff.style);
  pruefe("on…=-Attribut blockiert", angriff.klick === false);
  pruefe("Eingebetteter Rahmen kann nichts ausführen", angriff.frame === false);
  pruefe("ivWeb lässt sich nicht verbiegen", angriff.ivWebUeberschreiben === true);
  pruefe("Referrer-Regel no-referrer", (await b.eval("(document.querySelector('meta[name=referrer]') || {}).content")) === "no-referrer");
  pruefe("Datenschutz verlinkt", await b.eval("fetch('datenschutz.html').then((r) => r.ok)"));

  // 3. Startargumente über die Adresse nur lokal: unter spiel.test wirkungslos.
  await b.goto(`http://spiel.test:${PORT}/?arg=--&arg=--qa-autoplay`);
  await warte(b, "typeof engine !== 'undefined' && engine.config && engine.config.args", 30);
  const args = await b.eval("JSON.stringify(engine.config.args)");
  pruefe("?arg= auf fremdem Namen wirkungslos", !String(args).includes("qa-autoplay"), args);
  await b.goto(`http://127.0.0.1:${PORT}/?arg=--&arg=--qa-autoplay`);
  await warte(b, "typeof engine !== 'undefined' && engine.config && engine.config.args", 30);
  pruefe("?arg= lokal wirksam (Gegenprobe)", String(await b.eval("JSON.stringify(engine.config.args)")).includes("qa-autoplay"));

  // 4. Verfälschtes Skript (SRI): Browser lädt es nicht.
  verfaelscht = true;
  await b.goto(`http://127.0.0.1:${PORT}/`);
  await sleep(4000);
  pruefe("Verfälschtes iv_web.js wird nicht ausgeführt (SRI)",
    await b.eval("!!document.querySelector('script[src=\"iv_web.js\"][integrity]') && window.__boese !== 1 && window.ivWeb === undefined"));
  verfaelscht = false;
} finally {
  await b.close();
  server.close();
  FREMD.close();
}
const schlecht = ergebnis.filter((e) => !e.ok);
console.log(`${ergebnis.length - schlecht.length} von ${ergebnis.length} Prüfungen bestanden`);
process.exit(schlecht.length ? 1 : 0);
