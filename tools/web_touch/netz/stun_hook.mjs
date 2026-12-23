// Fehlersuche: Welche Konfiguration gibt Godot-Web an RTCPeerConnection, und welche Kandidaten meldet der Browser?
// Eine STUN-Anfrage an stun.cloudflare.com. Ausgabe: logs/stun_hook.txt
import { spawn } from "node:child_process";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { launch, sleep } from "../cdp.mjs";
const HERE = dirname(fileURLToPath(import.meta.url));
const sig = spawn(process.execPath, [join(HERE, "sig.mjs"), "8378"], { stdio: "ignore" });
await sleep(500);
const b = await launch({ port: 9352, log: join(HERE, "logs", "stun_hook.txt") });
await b.send("Page.addScriptToEvaluateOnNewDocument", { source: `(() => { const R = window.RTCPeerConnection; window.RTCPeerConnection = function (cfg) { console.log("HOOK config " + JSON.stringify(cfg)); const pc = new R(cfg); pc.addEventListener("icecandidate", (e) => console.log("HOOK cand " + (e.candidate ? e.candidate.type : "end"))); pc.addEventListener("icegatheringstatechange", () => console.log("HOOK gathering " + pc.iceGatheringState)); const sl = pc.setLocalDescription.bind(pc); pc.setLocalDescription = (d) => { console.log("HOOK setLocal " + (d && d.type) + " sdp_has_application=" + String(d && d.sdp).includes("m=application")); return sl(d).then(() => console.log("HOOK setLocal ok"), (e) => console.log("HOOK setLocal FAIL " + e)); }; return pc; }; window.RTCPeerConnection.prototype = R.prototype; })();` });
await b.goto("http://127.0.0.1:8378/index.html?stun");
for (let i = 0; i < 150 && !b.lines.some((l) => l.endsWith(" DONE")); i++) await sleep(100);
console.log(b.lines.filter((l) => l.includes("HOOK") || l.includes("stun")).join("\n"));
await b.close(); sig.kill(); process.exit(0);
