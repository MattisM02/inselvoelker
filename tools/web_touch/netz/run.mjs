// Fahrplan für den Netz-Prototyp: startet den lokalen Dienst (sig.mjs), Chrome ohne Fenster (cdp.mjs) und/oder
// Godot Desktop headless, und schreibt alle Ausgaben nach logs/<fall>_*.txt.
// Aufruf: node run.mjs <fall> [<fall> ...]   Fälle: probe, bb_rtc, bb_relay, eb_rtc, be_rtc, eb_relay, be_relay,
//         ee_rtc, badcode, internet. "all" = alle lokalen Fälle (ohne internet).
import { spawn } from "node:child_process";
import { writeFileSync, appendFileSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { launch, sleep } from "../cdp.mjs";

const HERE = dirname(fileURLToPath(import.meta.url));
const LOGS = join(HERE, "logs");
const GODOT = process.env.GODOT || "C:/Users/Mattis/Godot/Godot_v4.8-stable_win64_console.exe";
const SIG_PORT = 8378;
let chromePort = 9341;

function startSig(name) {
  const file = join(LOGS, `${name}_sig.txt`);
  writeFileSync(file, "");
  const p = spawn(process.execPath, [join(HERE, "sig.mjs"), String(SIG_PORT)], { stdio: ["ignore", "pipe", "pipe"] });
  p.stdout.on("data", (d) => appendFileSync(file, d));
  p.stderr.on("data", (d) => appendFileSync(file, d));
  return p;
}

// Eine Seite im Browser; liefert {done: Promise, close}.
async function browser(name, query) {
  const file = join(LOGS, `${name}.txt`);
  const b = await launch({ port: chromePort++, log: file, extra: ["--disable-features=WebRtcHideLocalIpsWithMdns"] });
  await b.goto(`http://127.0.0.1:${SIG_PORT}/index.html?${query}`);
  const done = (async () => {
    for (let i = 0; i < 600; i++) {
      if (b.lines.some((l) => l.includes("PROTO") && (l.endsWith(" DONE") || l.includes("FAIL rtc")))) return true;
      await sleep(100);
    }
    return false;
  })();
  return { done, close: () => b.close() };
}

function desktop(name, args) {
  const file = join(LOGS, `${name}.txt`);
  writeFileSync(file, "");
  const p = spawn(GODOT, ["--headless", "--audio-driver", "Dummy", "--path", join(HERE, "proto"), "--", ...args], { stdio: ["ignore", "pipe", "pipe"] });
  p.stdout.on("data", (d) => appendFileSync(file, d));
  p.stderr.on("data", (d) => appendFileSync(file, d));
  const done = new Promise((r) => { const t = setTimeout(() => { try { spawn("taskkill", ["/PID", String(p.pid), "/T", "/F"]); } catch {} r(false); }, 60000); p.on("exit", () => { clearTimeout(t); r(true); }); });
  return { done, close: () => {} };
}

const side = (where, name, kv) => where === "b" ? browser(name, kv.join("&")) : Promise.resolve(desktop(name, kv));

async function pair(name, hostAt, guestAt, tr, extraGuest = [], extraHost = []) {
  const sig = startSig(name);
  await sleep(500);
  const room = `room-${name}`;
  const host = await side(hostAt, `${name}_host_${hostAt === "b" ? "browser" : "exe"}`, [`role=host`, `tr=${tr}`, `room=${room}`, ...extraHost]);
  await sleep(hostAt === "b" ? 4000 : 1500); // Host zuerst (Browser lädt ~3 s)
  const guest = await side(guestAt, `${name}_guest_${guestAt === "b" ? "browser" : "exe"}`, [`role=guest`, `tr=${tr}`, `room=${room}`, ...extraGuest]);
  const r = await Promise.all([host.done, guest.done]);
  await sleep(800);
  await host.close(); await guest.close();
  sig.kill();
  console.log(`${name}: host=${r[0]} guest=${r[1]}`);
}

const CASES = {
  probe: async () => {
    const sig = startSig("probe");
    await sleep(500);
    const b = await browser("probe_web", "probe");
    console.log("probe web:", await b.done);
    await b.close(); sig.kill();
  },
  bb_rtc: () => pair("bb_rtc", "b", "b", "rtc"),
  bb_relay: () => pair("bb_relay", "b", "b", "relay"),
  eb_rtc: () => pair("eb_rtc", "e", "b", "rtc"),
  be_rtc: () => pair("be_rtc", "b", "e", "rtc"),
  eb_relay: () => pair("eb_relay", "e", "b", "relay"),
  be_relay: () => pair("be_relay", "b", "e", "relay"),
  ee_rtc: () => pair("ee_rtc", "e", "e", "rtc"),
  bb_stun: () => pair("bb_stun", "b", "b", "rtc", ["stunsrv=stun:stun.cloudflare.com:3478"], ["stunsrv=stun:stun.cloudflare.com:3478"]),
  eb_stun: () => pair("eb_stun", "e", "b", "rtc", ["stunsrv=stun:stun.cloudflare.com:3478"], ["stunsrv=stun:stun.cloudflare.com:3478"]),
  badcode: () => pair("badcode", "e", "b", "rtc", ["code=X9X9X9"]),
  internet: async () => {
    const sig = startSig("internet");
    await sleep(500);
    const b = await browser("internet_web", "ntfy&stun");
    console.log("internet web:", await b.done);
    await b.close(); sig.kill();
    const d = desktop("internet_exe", ["stun"]);
    console.log("internet exe:", await d.done);
  },
};

let list = process.argv.slice(2);
if (list.includes("all")) list = ["probe", "bb_rtc", "bb_relay", "eb_rtc", "be_rtc", "eb_relay", "be_relay", "ee_rtc", "badcode"];
for (const c of list) {
  if (!CASES[c]) { console.log("unbekannt:", c); continue; }
  await CASES[c]();
}
process.exit(0);
