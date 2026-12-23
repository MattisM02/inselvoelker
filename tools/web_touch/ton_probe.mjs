// Prüft, ob der Web-Build wirklich Ton ausgibt: hängt einen Pegelmesser vor den Ausgang (WebAudio) und liest
// nach dem Start den Pegel. Aufruf: node tools/web_touch/ton_probe.mjs [sekunden]
import { launch, sleep } from "./cdp.mjs";
const secs = +(process.argv[2] || 70);
const c = await launch({ port: 9335 });
await c.send("Page.addScriptToEvaluateOnNewDocument", { source: `(() => {
  const T = (window.__ton = { ctx: [], an: [] });
  const AC = window.AudioContext;
  window.AudioContext = function (...a) { const x = new AC(...a); const an = x.createAnalyser(); an.fftSize = 2048; T.ctx.push(x); T.an.push(an); return x; };
  window.AudioContext.prototype = AC.prototype;
  const con = AudioNode.prototype.connect;
  AudioNode.prototype.connect = function (dst, ...r) { const i = T.ctx.indexOf(this.context); if (i >= 0 && dst === this.context.destination) con.call(this, T.an[i]); return con.call(this, dst, ...r); };
  window.__pegel = () => T.ctx.map((x, i) => { const b = new Float32Array(2048); T.an[i].getFloatTimeDomainData(b); let m = 0; for (const v of b) m = Math.max(m, Math.abs(v)); return { state: x.state, rate: x.sampleRate, latenz: x.baseLatency, spitze: Math.round(m * 1000) / 1000 }; });
})()` });
try {
  await c.goto("http://127.0.0.1:8377/");
  await sleep(secs * 1000);
  await c.click(640, 600);
  for (let i = 0; i < 5; i++) { await sleep(2000); console.log(JSON.stringify(await c.eval("JSON.stringify(window.__pegel())", 8000))); }
} catch (e) { console.log("Fehler: " + e.message); } finally { await c.close(); }
for (const l of c.lines) if (/audio|Audio|error|ERROR/.test(l)) console.log(l.slice(0, 220));
