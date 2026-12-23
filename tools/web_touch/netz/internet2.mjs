// Sparsamer Echttest aus dem Browser (Herkunft http://127.0.0.1:8378, wie eine fremde Webseite):
// 1) ntfy.sh: Senden mit den Kopfzeilen des Spiels (X-Cache, X-Firebase -> Vorabanfrage/CORS) und ohne
//    (dieselben Schalter als Adressparameter ?cache=no&firebase=no), Abo über WebSocket.
// 2) STUN über RTCPeerConnection direkt in JavaScript (ohne Godot) und im Godot-Export.
// Je Lauf: 2 Nachrichten an ntfy.sh, 2 STUN-Anfragen. Ausgabe: logs/internet2_*.txt
import { spawn } from "node:child_process";
import { writeFileSync, appendFileSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { launch, sleep } from "../cdp.mjs";

const HERE = dirname(fileURLToPath(import.meta.url));
const out = join(HERE, "logs", "internet2_js.txt");
writeFileSync(out, "");
const say = (s) => { console.log(s); appendFileSync(out, s + "\n"); };
const sig = spawn(process.execPath, [join(HERE, "sig.mjs"), "8378"], { stdio: "ignore" });
await sleep(500);
const b = await launch({ port: 9351, log: join(HERE, "logs", "internet2_web.txt") });
await b.goto("http://127.0.0.1:8378/index.html?stun");
await sleep(1500);
const topic = "ivproto" + Math.random().toString(16).slice(2) + Math.random().toString(16).slice(2);
const res = await b.eval(`(async () => {
  const r = {};
  const got = [];
  const ws = new WebSocket("wss://ntfy.sh/${topic}/ws");
  r.ws_open = await new Promise((ok) => { ws.onopen = () => ok(true); ws.onerror = () => ok(false); setTimeout(() => ok("timeout"), 8000); });
  ws.onmessage = (m) => { try { const d = JSON.parse(m.data); if (d.event === "message") got.push(d.message); } catch {} };
  try { const a = await fetch("https://ntfy.sh/${topic}", { method: "POST", body: "mit-kopfzeilen", headers: { "Content-Type": "text/plain", "X-Cache": "no", "X-Firebase": "no" } }); r.post_headers = a.status; } catch (e) { r.post_headers = "FEHLER " + e.message; }
  try { const a = await fetch("https://ntfy.sh/${topic}?cache=no&firebase=no", { method: "POST", body: "mit-parametern", headers: { "Content-Type": "text/plain" } }); r.post_params = a.status; r.post_params_cors = a.headers.get("access-control-allow-origin"); } catch (e) { r.post_params = "FEHLER " + e.message; }
  await new Promise((ok) => setTimeout(ok, 2500));
  r.ws_received = got;
  ws.close();
  const pc = new RTCPeerConnection({ iceServers: [{ urls: "stun:stun.cloudflare.com:3478" }] });
  const kinds = {};
  pc.onicecandidate = (e) => { if (e.candidate) { const t = e.candidate.type || "?"; kinds[t] = (kinds[t] || 0) + 1; } };
  pc.createDataChannel("x");
  await pc.setLocalDescription(await pc.createOffer());
  await new Promise((ok) => { const t0 = Date.now(); const iv = setInterval(() => { if (kinds.srflx || Date.now() - t0 > 6000) { clearInterval(iv); ok(); } }, 100); });
  r.js_stun_candidates = kinds;
  pc.close();
  return JSON.stringify(r);
})()`, 40000);
say("JS im Browser: " + res);
for (let i = 0; i < 100 && !b.lines.some((l) => l.includes("PROTO") && l.endsWith(" DONE")); i++) await sleep(100);
for (const l of b.lines.filter((l) => l.includes("PROTO") && l.includes("stun"))) say("Godot-Web: " + l.replace(/^.*PROTO/, "PROTO"));
await b.close();
sig.kill();
process.exit(0);
