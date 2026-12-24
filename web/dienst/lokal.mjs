// Lokale Kopie des Dienstes für Tests ohne Konto: dieselbe Prüfung und derselbe Raum wie im Worker, nur der
// WebSocket ist hier selbst gebaut (Node ohne Zusatzpakete). Lauscht nur auf 127.0.0.1.
// Aufruf: node web/dienst/lokal.mjs [port] [origin,origin...]
//   Standard: Port 8787, erlaubte Origin http://127.0.0.1:8080 (die lokal ausgelieferte Seite).
// Als Modul: starte({port, origins}) -> {port, stop()}.

import { createServer } from "node:http";
import { createHash } from "node:crypto";
import { fileURLToPath } from "node:url";
import { GRENZEN, pruefeEingang } from "./src/regeln.js";
import { Fenster, ipHash } from "./src/bremse.js";
import { Raum } from "./src/raum.js";

const MAX_RAHMEN = Math.max(GRENZEN.TEXT_BYTES, GRENZEN.BINAER_BYTES) + 16;

export function starte({ port = 8787, origins = ["http://127.0.0.1:8080"], grenzen = {} } = {}) {
  const raeume = new Map();
  const verbindungen = new Fenster(grenzen.verbindungenJeMin ?? GRENZEN.VERBINDUNGEN_JE_MIN, 60 * 1000);
  const hosts = new Fenster(grenzen.hostsJe10Min ?? GRENZEN.HOSTS_JE_10MIN, 10 * 60 * 1000);
  const uhr = setInterval(() => {
    const jetzt = Date.now();
    for (const [name, r] of raeume) if (r.takt(jetzt) === null) raeume.delete(name);
  }, 1000);

  const http = createServer((req, res) => {
    const kopf = { "Content-Type": "text/plain; charset=utf-8", "X-Content-Type-Options": "nosniff", "Cache-Control": "no-store" };
    if (req.url === "/gesund" && req.method === "GET") { res.writeHead(200, kopf); res.end("ok"); return; }
    const e = pruefeEingang("http://127.0.0.1" + req.url, new Headers(nurText(req.headers)), origins);
    res.writeHead(e.ok ? 426 : e.status, kopf);
    res.end(String(e.ok ? 426 : e.status));
  });

  const offen = new Set();
  http.on("upgrade", async (req, sock) => {
    offen.add(sock);
    sock.on("close", () => offen.delete(sock));
    sock.on("error", () => {});
    const e = pruefeEingang("http://127.0.0.1" + req.url, new Headers(nurText(req.headers)), origins);
    const ablehnen = (status) => {
      sock.end(`HTTP/1.1 ${status} Nein\r\nConnection: close\r\nContent-Length: 0\r\n\r\n`);
    };
    if (!e.ok) return ablehnen(e.status);
    const key = req.headers["sec-websocket-key"];
    if (typeof key !== "string" || !/^[A-Za-z0-9+/]{22}==$/.test(key)) return ablehnen(400);
    const ip = await ipHash(sock.remoteAddress);
    const jetzt = Date.now();
    if (!verbindungen.erlaubt(ip, jetzt)) return ablehnen(429);
    if (e.rolle === "host" && e.schluessel === null && !hosts.erlaubt(ip, jetzt)) return ablehnen(429);
    const accept = createHash("sha1").update(key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").digest("base64");
    sock.write(`HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: ${accept}\r\n\r\n`);
    sock.setNoDelay(true);
    const ws = new NodeSocket(sock);
    let raum = raeume.get(e.raum);
    if (!raum || raum.geschlossen) { raum = new Raum(jetzt); raeume.set(e.raum, raum); }
    const r = raum.betreten(ws, e.rolle, e.schluessel, jetzt);
    if (!r.ok) { ws.close(r.code, r.grund); return; }
    ws.onNachricht = (d) => raum.nachricht(ws, d, Date.now());
    ws.onZu = () => raum.verlassen(ws, Date.now());
  });

  return new Promise((ok) => {
    http.listen(port, "127.0.0.1", () => ok({
      port: http.address().port,
      raeume,
      stop: () => new Promise((fertig) => {
        clearInterval(uhr);
        for (const r of raeume.values()) r.schliessen(1001, "ende");
        for (const s of offen) s.destroy();
        http.closeAllConnections?.();
        http.close(() => fertig());
      }),
    }));
  });
}

function nurText(h) {
  const aus = {};
  for (const [k, v] of Object.entries(h)) if (typeof v === "string") aus[k] = v;
  return aus;
}

// Minimaler, strenger WebSocket (RFC 6455) für den Server: Rahmen vom Client müssen maskiert sein, Größe ist
// begrenzt, Stückelung wird zusammengesetzt (ebenfalls begrenzt), Ping wird beantwortet.
class NodeSocket {
  constructor(sock) {
    this.sock = sock;
    this.puffer = Buffer.alloc(0);
    this.stuecke = [];
    this.stueckArt = 0;
    this.zu = false;
    this.onNachricht = () => {};
    this.onZu = () => {};
    sock.on("data", (d) => this._daten(d));
    sock.on("close", () => this._ende());
  }

  send(daten) {
    if (this.zu) return;
    const text = typeof daten === "string";
    this._rahmen(text ? 1 : 2, text ? Buffer.from(daten, "utf8") : Buffer.from(daten));
  }

  close(code = 1000, grund = "") {
    if (this.zu) return;
    const g = Buffer.from(String(grund).slice(0, 100), "utf8");
    const p = Buffer.alloc(2 + g.length);
    p.writeUInt16BE(code, 0);
    g.copy(p, 2);
    this._rahmen(8, p);
    this.zu = true;
    this.sock.end();
    this.onZu();
  }

  _ende() {
    if (!this.zu) { this.zu = true; this.onZu(); }
  }

  _rahmen(op, p) {
    const n = p.length;
    let kopf;
    if (n < 126) kopf = Buffer.from([0x80 | op, n]);
    else if (n < 65536) kopf = Buffer.from([0x80 | op, 126, n >> 8, n & 255]);
    else { kopf = Buffer.alloc(10); kopf[0] = 0x80 | op; kopf[1] = 127; kopf.writeBigUInt64BE(BigInt(n), 2); }
    try { this.sock.write(Buffer.concat([kopf, p])); } catch {}
  }

  _daten(d) {
    if (this.zu) return;
    this.puffer = Buffer.concat([this.puffer, d]);
    if (this.puffer.length > 2 * MAX_RAHMEN + 64) return this.close(1009, "zu gross");
    for (;;) {
      if (this.puffer.length < 2) return;
      const fin = this.puffer[0] & 0x80, rsv = this.puffer[0] & 0x70, op = this.puffer[0] & 15;
      const maskiert = this.puffer[1] & 0x80;
      if (rsv || !maskiert) return this.close(1002, "protokoll");
      let n = this.puffer[1] & 127, off = 2;
      if (n === 126) { if (this.puffer.length < 4) return; n = this.puffer.readUInt16BE(2); off = 4; }
      else if (n === 127) {
        if (this.puffer.length < 10) return;
        const gross = this.puffer.readBigUInt64BE(2);
        if (gross > BigInt(MAX_RAHMEN)) return this.close(1009, "zu gross");
        n = Number(gross); off = 10;
      }
      if (n > MAX_RAHMEN) return this.close(1009, "zu gross");
      if (this.puffer.length < off + 4 + n) return;
      const maske = this.puffer.subarray(off, off + 4);
      const p = Buffer.from(this.puffer.subarray(off + 4, off + 4 + n));
      for (let i = 0; i < n; i++) p[i] ^= maske[i & 3];
      this.puffer = this.puffer.subarray(off + 4 + n);
      if (op >= 8) {
        if (!fin || n > 125) return this.close(1002, "protokoll");
        if (op === 8) return this.close(1000, "");
        if (op === 9) this._rahmen(10, p);
        continue;
      }
      if (op === 0) {
        if (!this.stueckArt) return this.close(1002, "protokoll");
      } else if (op === 1 || op === 2) {
        if (this.stueckArt) return this.close(1002, "protokoll");
        this.stueckArt = op;
      } else return this.close(1002, "protokoll");
      this.stuecke.push(p);
      const summe = this.stuecke.reduce((s, x) => s + x.length, 0);
      if (summe > MAX_RAHMEN) return this.close(1009, "zu gross");
      if (!fin) continue;
      const ganz = Buffer.concat(this.stuecke);
      const art = this.stueckArt;
      this.stuecke = [];
      this.stueckArt = 0;
      if (art === 1) {
        let text;
        try { text = new TextDecoder("utf-8", { fatal: true }).decode(ganz); } catch { return this.close(1007, "utf8"); }
        this.onNachricht(text);
      } else this.onNachricht(new Uint8Array(ganz));
      if (this.zu) return;
    }
  }
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const port = Number(process.argv[2] || 8787);
  const origins = (process.argv[3] || "http://127.0.0.1:8080").split(",");
  const d = await starte({ port, origins });
  console.log(`Dienst lokal auf ws://127.0.0.1:${d.port}/ws (Origins: ${origins.join(", ")})`);
}
