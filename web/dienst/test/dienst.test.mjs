// Testreihe des Dienstes: Normalfall und Angriffe, alles gegen die lokale Kopie auf 127.0.0.1.
// Aufruf: node --test "web/dienst/test/*.test.mjs"
import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { starte } from "../lokal.mjs";
import { verbinde } from "./klient.mjs";
import { pruefeText, pruefeEingang, GRENZEN, ZU } from "../src/regeln.js";
import { Raum } from "../src/raum.js";

const ORIGIN = "https://seite.example";
let d;
let nr = 0;
// Jeder Test bekommt einen eigenen Raum; die IP-Bremse ist hier hoch, sie wird unten eigens geprüft.
const LAUF = Math.floor(Math.random() * 0xffffffff).toString(16).padStart(8, "0");
const raum = () => "iv" + LAUF + (++nr).toString(16).padStart(32, "0");
const pfad = (r, rolle, k) => `/ws?raum=${r}&rolle=${rolle}${k ? "&k=" + k : ""}`;

// DIENST_PORT gesetzt: gegen einen schon laufenden Dienst (wrangler dev mit wrangler.test.toml) statt lokal.mjs.
const EXTERN = process.env.DIENST_PORT ? Number(process.env.DIENST_PORT) : 0;
before(async () => { d = EXTERN ? { port: EXTERN, stop: async () => {} } : await starte({ port: 0, origins: [ORIGIN], grenzen: { verbindungenJeMin: 10000, hostsJe10Min: 10000 } }); });
after(async () => { await d.stop(); });

async function paar(r = raum()) {
  const h = await verbinde(d.port, pfad(r, "host"), { origin: ORIGIN });
  const willkommen = await h.naechste();
  const g = await verbinde(d.port, pfad(r, "gast"), { origin: ORIGIN });
  assert.deepEqual(await h.naechste(), { t: "peer", g: 1 });
  assert.deepEqual(await g.naechste(), { t: "peer" });
  return { h, g, r, k: willkommen.k };
}

test("Normalfall: Host und Gast tauschen Signale und Relay-Bytes", async () => {
  const { h, g } = await paar();
  g.text({ t: "sig", d: { sdp: "v=0" } });
  assert.deepEqual(await h.naechste(), { t: "sig", g: 1, d: { sdp: "v=0" } });
  h.text({ t: "sig", g: 1, d: "ice" });
  assert.deepEqual(await g.naechste(), { t: "sig", d: "ice" });
  g.binaer([7, 8, 9]);
  assert.deepEqual([...(await h.naechste())], [1, 7, 8, 9]);
  h.binaer([1, 5, 6]);
  assert.deepEqual([...(await g.naechste())], [5, 6]);
  g.schliessen();
  assert.deepEqual(await h.naechste(), { t: "bye", g: 1 });
  h.schliessen();
});

test("Origin: fremde Seite wird abgewiesen, exe ohne Origin zugelassen", async () => {
  const fremd = await verbinde(d.port, pfad(raum(), "host"), { origin: "https://boese.example" });
  assert.equal(fremd.status, 403);
  const aehnlich = await verbinde(d.port, pfad(raum(), "host"), { origin: ORIGIN + ".boese.example" });
  assert.equal(aehnlich.status, 403);
  const exe = await verbinde(d.port, pfad(raum(), "host"));
  assert.equal(exe.status, 101);
  exe.schliessen();
});

test("Eingang: nur gültige Räume, Rollen und Parameter", async () => {
  for (const p of [
    "/ws?raum=K7P&rolle=host",                      // Klartext-Code statt Thema
    `/ws?raum=${"iv" + "g".repeat(40)}&rolle=host`, // keine Hex-Zeichen
    `/ws?raum=${raum()}&rolle=admin`,
    `/ws?raum=${raum()}&rolle=host&x=1`,            // fremder Parameter
    `/ws?raum=${raum()}&raum=${raum()}&rolle=host`, // doppelt
    `/ws?raum=${raum()}&rolle=gast&k=${"a".repeat(32)}`,
    `/ws?raum=${raum()}'%3Cscript%3E&rolle=host`,
    "/ws/../../etc/passwd",
    "/weiter?ziel=https://boese.example",           // keine Weiterleitung
  ]) {
    const k = await verbinde(d.port, p, { origin: ORIGIN });
    assert.ok(k.status === 400 || k.status === 404, `${p} -> ${k.status}`);
  }
});

test("Kein Host: Gast mit falschem Raum wird getrennt", async () => {
  const g = await verbinde(d.port, pfad(raum(), "gast"), { origin: ORIGIN });
  assert.equal((await g.geschlossen()).code, ZU.KEIN_RAUM);
});

test("Raum besetzt: zweiter Host ohne Schlüssel kommt nicht hinein", async () => {
  const { h, g, r } = await paar();
  const zweiter = await verbinde(d.port, pfad(r, "host"), { origin: ORIGIN });
  assert.equal((await zweiter.geschlossen()).code, ZU.BESETZT);
  const geraten = await verbinde(d.port, pfad(r, "host", "0".repeat(32)), { origin: ORIGIN });
  assert.equal((await geraten.geschlossen()).code, ZU.BESETZT);
  h.schliessen(); g.schliessen();
});

test("Host kommt mit Schlüssel innerhalb der Frist zurück, Gäste bleiben", async () => {
  const { h, g, r, k } = await paar();
  h.schliessen();
  assert.deepEqual(await g.naechste(), { t: "warte" });
  const falsch = await verbinde(d.port, pfad(r, "host", "f".repeat(32)), { origin: ORIGIN });
  assert.equal((await falsch.geschlossen()).code, ZU.BESETZT);
  const h2 = await verbinde(d.port, pfad(r, "host", k), { origin: ORIGIN });
  assert.deepEqual(await h2.naechste(), { t: "raum", k });
  assert.deepEqual(await h2.naechste(), { t: "peer", g: 1 });
  assert.deepEqual(await g.naechste(), { t: "da" });
  h2.schliessen(); g.schliessen();
});

test("Raum voll: höchstens 4 Gäste", async () => {
  const r = raum();
  const h = await verbinde(d.port, pfad(r, "host"), { origin: ORIGIN });
  await h.naechste();
  const gaeste = [];
  for (let i = 1; i <= GRENZEN.GAESTE; i++) {
    gaeste.push(await verbinde(d.port, pfad(r, "gast"), { origin: ORIGIN }));
    assert.deepEqual(await h.naechste(), { t: "peer", g: i });
  }
  const fuenfter = await verbinde(d.port, pfad(r, "gast"), { origin: ORIGIN });
  assert.equal((await fuenfter.geschlossen()).code, ZU.BESETZT);
  h.schliessen();
  for (const g of gaeste) g.schliessen();
});

test("Gäste sehen einander nicht und können nicht an andere Gäste senden", async () => {
  const { h, g, r } = await paar();
  const g2 = await verbinde(d.port, pfad(r, "gast"), { origin: ORIGIN });
  await h.naechste(); await g2.naechste();
  g.text({ t: "sig", g: 2, d: "an gast 2" }); // Gast darf kein g setzen
  g.binaer([2, 1, 1]);                         // Binär vom Gast geht nur an den Host
  assert.deepEqual([...(await h.naechste())], [1, 2, 1, 1]);
  assert.equal(await g2.naechste(300), undefined);
  h.schliessen(); g.schliessen(); g2.schliessen();
});

test("Böse Texte werden verworfen, Wiederholung trennt", async () => {
  const { h, g } = await paar();
  const boese = ["nicht json", "[]", "null", "{\"t\":\"sig\"}", "{\"t\":\"sig\",\"d\":1}", "{\"t\":\"admin\"}",
    "{\"t\":\"sig\",\"d\":{},\"x\":1}", "{\"t\":\"sig\",\"d\":{},\"__proto__\":{\"a\":1}}",
    JSON.stringify({ t: "sig", d: { a: { b: { c: { d: { e: { f: { g: 1 } } } } } } } })];
  for (const b of boese) g.text(b);
  assert.equal(await h.naechste(300), undefined, "nichts Böses kam beim Host an");
  for (let i = 0; i < GRENZEN.VERSTOESSE; i++) g.text("{}");
  assert.equal((await g.geschlossen()).code, ZU.REGEL);
  h.schliessen();
});

test("Host: Ziel-Kennung außerhalb 1..4 oder ohne Gast wird verworfen", async () => {
  const { h, g } = await paar();
  for (const x of [0, 5, -1, 1.5, "1", null]) h.text({ t: "sig", g: x, d: "x" });
  h.text({ t: "sig", g: 3, d: "x" });
  h.binaer([9, 1, 2]);
  h.binaer([1]);
  assert.equal(await g.naechste(300), undefined);
  h.schliessen(); g.schliessen();
});

test("Zu große Nachrichten trennen", async () => {
  const { h, g } = await paar();
  g.text({ t: "sig", d: "x".repeat(GRENZEN.TEXT_BYTES + 10) });
  assert.equal((await g.geschlossen()).code, ZU.ZU_GROSS);
  const p2 = await paar();
  p2.g.binaer(new Uint8Array(GRENZEN.BINAER_BYTES + 100));
  assert.equal((await p2.g.geschlossen()).code, 1009);
  // Riesige Längenangabe im Rahmenkopf (ohne Daten): sofort zu, kein Speicher reserviert
  const p3 = await paar();
  const kopf = Buffer.alloc(14); kopf[0] = 0x82; kopf[1] = 0xff; kopf.writeBigUInt64BE(2n ** 40n, 2);
  p3.g.roh(kopf);
  assert.equal((await p3.g.geschlossen()).code, 1009);
  for (const x of [h, p2.h, p3.h]) x.schliessen();
});

// Rahmen prüft in Produktion Cloudflare selbst; dieser Test gilt der selbst gebauten Kopie in lokal.mjs.
test("Protokollfehler: unmaskierte Rahmen und Stückelung ohne Anfang trennen", { skip: EXTERN ? "nur lokal.mjs" : false }, async () => {
  const { h, g } = await paar();
  g.rahmen(1, Buffer.from("{}"), { maske: false });
  assert.equal((await g.geschlossen()).code, 1002);
  const p2 = await paar();
  p2.g.rahmen(0, Buffer.from("x"));
  assert.equal((await p2.g.geschlossen()).code, 1002);
  h.schliessen(); p2.h.schliessen();
});

test("Flut: Ratenbremse je Verbindung trennt", async () => {
  const { h, g } = await paar();
  for (let i = 0; i < GRENZEN.NACHRICHTEN_STOSS + 50; i++) g.text({ t: "sig", d: "x" });
  assert.equal((await g.geschlossen(3000)).code, ZU.BREMSE);
  h.schliessen();
});

test("Ratenbremse je IP: zu viele neue Verbindungen und Räume werden abgewiesen", { skip: EXTERN ? "nur lokal.mjs" : false }, async () => {
  const d2 = await starte({ port: 0, origins: [ORIGIN], grenzen: { verbindungenJeMin: 5, hostsJe10Min: 2 } });
  const st = [];
  for (let i = 0; i < 3; i++) st.push((await verbinde(d2.port, pfad(raum(), "host"), { origin: ORIGIN })).status);
  assert.deepEqual(st, [101, 101, 429]);
  const st2 = [];
  for (let i = 0; i < 3; i++) st2.push((await verbinde(d2.port, pfad(raum(), "gast"), { origin: ORIGIN })).status);
  assert.deepEqual(st2, [101, 101, 429]);
  await d2.stop();
});

test("Nicht-WebSocket-Anfragen: keine Inhalte, keine Weiterleitung, sichere Köpfe", async () => {
  for (const p of ["/", "/ws", "/gesund", "/weiter?ziel=//boese.example"]) {
    const a = await fetch(`http://127.0.0.1:${d.port}${p}`, { redirect: "manual" });
    assert.ok(a.status < 300 || a.status >= 400, `${p}: keine Weiterleitung`);
    assert.equal(a.headers.get("location"), null);
    assert.equal(a.headers.get("access-control-allow-origin"), null, "kein CORS");
    assert.equal(a.headers.get("x-content-type-options"), "nosniff");
  }
});

// Einheiten ohne Netz
test("pruefeText: erlaubte Formen", () => {
  assert.ok(pruefeText('{"t":"sig","d":{"a":1}}', "gast"));
  assert.ok(pruefeText('{"t":"sig","g":4,"d":"x"}', "host"));
  assert.equal(pruefeText('{"t":"sig","d":"x"}', "host"), null);
  assert.ok(pruefeText('{"t":"bye"}', "gast"));
  assert.ok(pruefeText('{"t":"bye","g":2}', "host"));
  assert.equal(pruefeText('{"t":"bye","g":2}', "gast"), null);
});

test("pruefeEingang: Origin exakt, Upgrade Pflicht", () => {
  const h = (o, up = "websocket") => new Headers(o ? { origin: o, upgrade: up } : { upgrade: up });
  const u = `https://x/ws?raum=iv${"a".repeat(40)}&rolle=gast`;
  assert.equal(pruefeEingang(u, h(ORIGIN), [ORIGIN]).ok, true);
  assert.equal(pruefeEingang(u, h("null"), [ORIGIN]).status, 403);
  assert.equal(pruefeEingang(u, h(ORIGIN, "h2c"), [ORIGIN]).status, 426);
});

test("Raum: Zeitabläufe (Leben, Stille, Host-Frist)", () => {
  const sock = () => ({ gesendet: [], zu: null, send(x) { this.gesendet.push(x); }, close(c) { this.zu = c; } });
  let t = 1000;
  const r = new Raum(t);
  const h = sock(), g = sock();
  assert.ok(r.betreten(h, "host", null, t).ok);
  assert.ok(r.betreten(g, "gast", null, t).ok);
  r.verlassen(h, t);
  assert.notEqual(r.takt(t + GRENZEN.HOST_FRIST_MS - 1), null);
  assert.equal(r.takt(t + GRENZEN.HOST_FRIST_MS), null);
  assert.equal(g.zu, ZU.HOST_WEG);

  const r2 = new Raum(t);
  const h2 = sock();
  r2.betreten(h2, "host", null, t);
  assert.equal(r2.takt(t + GRENZEN.STILLE_MS), null);
  assert.equal(h2.zu, ZU.ABGELAUFEN);

  const r3 = new Raum(t);
  const h3 = sock(), g3 = sock();
  r3.betreten(h3, "host", null, t);
  r3.betreten(g3, "gast", null, t);
  for (let x = t; x < t + GRENZEN.RAUM_LEBEN_MS; x += GRENZEN.STILLE_MS / 2) { r3.letzterVerkehr = x; r3.takt(x); }
  assert.equal(r3.takt(t + GRENZEN.RAUM_LEBEN_MS), null);
  assert.equal(g3.zu, ZU.ABGELAUFEN);
  assert.equal(r3.betreten(sock(), "host", null, t + GRENZEN.RAUM_LEBEN_MS).ok, false);
});

test("Raum speichert keine Inhalte und keine Adressen", () => {
  const r = new Raum(0);
  const h = { send() {}, close() {} }, g = { send() {}, close() {} };
  r.betreten(h, "host", null, 0);
  r.betreten(g, "gast", null, 0);
  r.nachricht(g, '{"t":"sig","d":"GEHEIM-SDP 192.0.2.7"}', 1);
  const z = JSON.stringify(r.zustand());
  assert.ok(!z.includes("GEHEIM") && !z.includes("192.0.2.7"));
  assert.deepEqual(Object.keys(r.zustand()).sort(), ["erstellt", "hostWegSeit", "letzterVerkehr", "schluessel"]);
});
