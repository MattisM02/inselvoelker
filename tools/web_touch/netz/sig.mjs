// Lokaler Signalisierungs- und Relay-Dienst für den Netz-Prototyp (nur 127.0.0.1, ohne Zusatzpakete).
// - liefert den Web-Export aus (proto/build/web) unter http://127.0.0.1:8378/
// - WebSocket unter /ws: {"t":"join","room":R,"role":"host"|"guest"} -> sobald beide da sind {"t":"peer"} an beide;
//   Textnachrichten {"t":"sig",...} gehen unverändert an die Gegenseite (SDP, ICE),
//   Binärnachrichten gehen unverändert an die Gegenseite (Relay-Variante; der Dienst sieht nur Geheimtext).
// Aufruf: node sig.mjs [port]   Protokoll: stdout (Zeilen "SIG ...").
import { createServer } from "node:http";
import { createHash } from "node:crypto";
import { readFileSync, existsSync, statSync } from "node:fs";
import { join, extname, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const PORT = Number(process.argv[2] || 8378);
const ROOT = join(dirname(fileURLToPath(import.meta.url)), "proto", "build", "web");
const TYPES = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".pck": "application/octet-stream", ".png": "image/png" };
const t0 = Date.now();
const log = (s) => console.log(`SIG ${String(Date.now() - t0).padStart(6)} ${s}`);
const rooms = new Map();

const http = createServer((req, res) => {
  const path = decodeURIComponent(new URL(req.url, "http://x").pathname);
  const file = join(ROOT, path === "/" ? "index.html" : path.slice(1));
  if (!file.startsWith(ROOT) || !existsSync(file) || !statSync(file).isFile()) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { "Content-Type": TYPES[extname(file)] || "application/octet-stream", "Cache-Control": "no-store" });
  res.end(readFileSync(file));
});

function frame(op, payload) {
  const n = payload.length;
  const head = n < 126 ? Buffer.from([0x80 | op, n]) : n < 65536 ? Buffer.from([0x80 | op, 126, n >> 8, n & 255]) : (() => { const b = Buffer.alloc(10); b[0] = 0x80 | op; b[1] = 127; b.writeBigUInt64BE(BigInt(n), 2); return b; })();
  return Buffer.concat([head, payload]);
}

http.on("upgrade", (req, sock) => {
  if (!req.url.startsWith("/ws")) { sock.destroy(); return; }
  const key = req.headers["sec-websocket-key"];
  const accept = createHash("sha1").update(key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").digest("base64");
  sock.write(`HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: ${accept}\r\n\r\n`);
  sock.setNoDelay(true);
  const peer = { sock, room: null, role: null, bytes: 0, msgs: 0, send: (op, p) => { try { sock.write(frame(op, p)); } catch {} } };
  let buf = Buffer.alloc(0);
  let frag = [];
  let fragOp = 0;
  sock.on("data", (d) => {
    buf = Buffer.concat([buf, d]);
    for (;;) {
      if (buf.length < 2) return;
      const fin = buf[0] & 0x80, op = buf[0] & 15, masked = buf[1] & 0x80;
      let n = buf[1] & 127, off = 2;
      if (n === 126) { if (buf.length < 4) return; n = buf.readUInt16BE(2); off = 4; }
      else if (n === 127) { if (buf.length < 10) return; n = Number(buf.readBigUInt64BE(2)); off = 10; }
      const mOff = off; if (masked) off += 4;
      if (buf.length < off + n) return;
      const p = Buffer.from(buf.subarray(off, off + n));
      if (masked) for (let i = 0; i < n; i++) p[i] ^= buf[mOff + (i & 3)];
      buf = buf.subarray(off + n);
      if (op === 8) { peer.send(8, Buffer.alloc(0)); sock.end(); return; }
      if (op === 9) { peer.send(10, p); continue; }
      if (op === 10) continue;
      if (op !== 0) fragOp = op;
      frag.push(p);
      if (!fin) continue;
      const msg = Buffer.concat(frag); frag = [];
      onMessage(peer, fragOp, msg);
    }
  });
  sock.on("close", () => {
    if (!peer.room) return;
    const r = rooms.get(peer.room);
    if (!r) return;
    log(`close ${peer.room}/${peer.role} (weitergereicht: ${peer.msgs} Binärnachrichten, ${peer.bytes} B)`);
    const other = r[peer.role === "host" ? "guest" : "host"];
    if (other) other.send(1, Buffer.from(JSON.stringify({ t: "gone" })));
    delete r[peer.role];
    if (!r.host && !r.guest) rooms.delete(peer.room);
  });
  sock.on("error", () => {});
});

function onMessage(peer, op, msg) {
  if (op === 1) {
    let d; try { d = JSON.parse(msg.toString("utf8")); } catch { return; }
    if (d.t === "join") {
      peer.room = String(d.room); peer.role = d.role === "host" ? "host" : "guest";
      const r = rooms.get(peer.room) || {}; r[peer.role] = peer; rooms.set(peer.room, r);
      log(`join ${peer.room}/${peer.role} von ${peer.sock.remoteAddress}`);
      if (r.host && r.guest) { for (const p of [r.host, r.guest]) p.send(1, Buffer.from(JSON.stringify({ t: "peer" }))); log(`pair ${peer.room}`); }
      return;
    }
    if (d.t === "sig") {
      const r = rooms.get(peer.room); const other = r && r[peer.role === "host" ? "guest" : "host"];
      if (other) other.send(1, msg);
      log(`sig ${peer.room} ${peer.role} -> ${d.d?.k} ${d.d?.k === "ice" ? String(d.d.c).split(" ").slice(4, 8).join(" ") : d.d?.type ?? ""}`);
    }
    return;
  }
  if (op === 2) {
    const r = rooms.get(peer.room); const other = r && r[peer.role === "host" ? "guest" : "host"];
    peer.msgs++; peer.bytes += msg.length;
    if (other) other.send(2, msg);
  }
}

http.listen(PORT, "127.0.0.1", () => log(`listen http://127.0.0.1:${PORT}/ (ws /ws), root ${ROOT}`));
