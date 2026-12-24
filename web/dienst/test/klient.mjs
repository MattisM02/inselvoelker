// Roher WebSocket-Client für die Tests: setzt beliebige Köpfe (Origin) und kann absichtlich kaputte Rahmen
// schicken. Nur gegen 127.0.0.1.
import { connect } from "node:net";
import { randomBytes } from "node:crypto";

export function verbinde(port, pfad, { origin = null, kopf = {} } = {}) {
  return new Promise((ok) => {
    const sock = connect(port, "127.0.0.1");
    const k = {
      sock, status: 0, nachrichten: [], zu: null, puffer: Buffer.alloc(0), wartende: [], zuWarter: [],
      text(obj) { k.rahmen(1, Buffer.from(typeof obj === "string" ? obj : JSON.stringify(obj))); },
      binaer(b) { k.rahmen(2, Buffer.from(b)); },
      rahmen(op, p, { maske = true, fin = true } = {}) {
        const n = p.length;
        let h;
        if (n < 126) h = Buffer.from([(fin ? 0x80 : 0) | op, (maske ? 0x80 : 0) | n]);
        else if (n < 65536) h = Buffer.from([(fin ? 0x80 : 0) | op, (maske ? 0x80 : 0) | 126, n >> 8, n & 255]);
        else { h = Buffer.alloc(10); h[0] = (fin ? 0x80 : 0) | op; h[1] = (maske ? 0x80 : 0) | 127; h.writeBigUInt64BE(BigInt(n), 2); }
        if (!maske) { sock.write(Buffer.concat([h, p])); return; }
        const m = randomBytes(4);
        const q = Buffer.from(p);
        for (let i = 0; i < q.length; i++) q[i] ^= m[i & 3];
        sock.write(Buffer.concat([h, m, q]));
      },
      roh(b) { sock.write(b); },
      schliessen() { try { k.rahmen(8, Buffer.from([3, 232])); } catch {} sock.end(); },
      // Wartet auf die nächste Nachricht (oder null, wenn die Verbindung zu ist / Zeit um).
      naechste(ms = 2000) {
        if (k.nachrichten.length) return Promise.resolve(k.nachrichten.shift());
        if (k.zu) return Promise.resolve(null);
        return new Promise((fertig) => {
          const t = setTimeout(() => { k.wartende = k.wartende.filter((w) => w !== f); fertig(undefined); }, ms);
          const f = (m) => { clearTimeout(t); fertig(m); };
          k.wartende.push(f);
        });
      },
      geschlossen(ms = 2000) {
        if (k.zu) return Promise.resolve(k.zu);
        return new Promise((fertig) => {
          const t = setTimeout(() => fertig(null), ms);
          const f = (z) => { clearTimeout(t); fertig(z); };
          k.zuWarter.push(f);
          sock.once("close", () => f(k.zu || { code: 1006 }));
        });
      },
    };
    const key = randomBytes(16).toString("base64");
    const zeilen = [`GET ${pfad} HTTP/1.1`, `Host: 127.0.0.1:${port}`, "Upgrade: websocket", "Connection: Upgrade",
      `Sec-WebSocket-Key: ${key}`, "Sec-WebSocket-Version: 13"];
    if (origin) zeilen.push(`Origin: ${origin}`);
    for (const [a, b] of Object.entries(kopf)) zeilen.push(`${a}: ${b}`);
    sock.write(zeilen.join("\r\n") + "\r\n\r\n");
    let kopfFertig = false;
    const liefere = (m) => { const w = k.wartende.shift(); if (w) w(m); else k.nachrichten.push(m); };
    sock.on("data", (d) => {
      k.puffer = Buffer.concat([k.puffer, d]);
      if (!kopfFertig) {
        const i = k.puffer.indexOf("\r\n\r\n");
        if (i < 0) return;
        k.status = Number(k.puffer.subarray(0, i).toString().split(" ")[1]);
        k.puffer = k.puffer.subarray(i + 4);
        kopfFertig = true;
        ok(k);
      }
      for (;;) {
        if (k.puffer.length < 2) return;
        const op = k.puffer[0] & 15;
        let n = k.puffer[1] & 127, off = 2;
        if (n === 126) { if (k.puffer.length < 4) return; n = k.puffer.readUInt16BE(2); off = 4; }
        else if (n === 127) { if (k.puffer.length < 10) return; n = Number(k.puffer.readBigUInt64BE(2)); off = 10; }
        if (k.puffer.length < off + n) return;
        const p = k.puffer.subarray(off, off + n);
        k.puffer = k.puffer.subarray(off + n);
        if (op === 1) liefere(JSON.parse(p.toString()));
        else if (op === 2) liefere(new Uint8Array(p));
        else if (op === 8) {
          k.zu = { code: n >= 2 ? p.readUInt16BE(0) : 1005, grund: p.subarray(2).toString() };
          try { k.rahmen(8, Buffer.from(p.subarray(0, 2))); sock.end(); } catch {}
          for (const w of k.wartende.splice(0)) w(null);
          for (const z of k.zuWarter.splice(0)) z(k.zu);
        }
      }
    });
    sock.on("close", () => { if (!k.zu) k.zu = { code: 1006 }; for (const w of k.wartende.splice(0)) w(null); if (!kopfFertig) ok(k); });
    sock.on("error", () => {});
  });
}
