// Misst, wo die Startzeit des Web-Builds bleibt: Herunterladen, WebAssembly, Shader (WebGL), lange Blockaden.
// Aufruf: node tools/web_touch/start_zeiten.mjs [sekunden]
import { launch, sleep } from "./cdp.mjs";
const secs = +(process.argv[2] || 60);
const c = await launch({});
const hook = `(() => {
  const Z = (window.__z = { gl: {}, long: [], marks: [], shaders: 0, programs: 0 });
  const wrap = (proto, name) => { const f = proto[name]; if (!f) return; proto[name] = function (...a) { const t = performance.now(); const r = f.apply(this, a); Z.gl[name] = (Z.gl[name] || 0) + performance.now() - t; return r; }; };
  for (const n of ["compileShader", "linkProgram", "getProgramParameter", "getShaderParameter", "getUniformLocation", "texImage2D", "compressedTexImage2D", "texStorage2D", "bufferData", "readPixels", "drawElements", "drawArrays", "drawElementsInstanced", "drawArraysInstanced", "finish", "clientWaitSync", "getError"]) wrap(WebGL2RenderingContext.prototype, n);
  const cs = WebGL2RenderingContext.prototype.compileShader; WebGL2RenderingContext.prototype.compileShader = function (...a) { Z.shaders++; return cs.apply(this, a); };
  const lp = WebGL2RenderingContext.prototype.linkProgram; WebGL2RenderingContext.prototype.linkProgram = function (...a) { Z.programs++; return lp.apply(this, a); };
  new PerformanceObserver((l) => { for (const e of l.getEntries()) Z.long.push([e.startTime | 0, e.duration | 0]); }).observe({ entryTypes: ["longtask"] });
  const is = WebAssembly.instantiateStreaming; WebAssembly.instantiateStreaming = async function (...a) { const t = performance.now(); const r = await is.apply(this, a); Z.marks.push(["wasm fertig", performance.now() | 0, (performance.now() - t) | 0]); return r; };
  const inst = WebAssembly.instantiate; WebAssembly.instantiate = async function (...a) { const t = performance.now(); const r = await inst.apply(this, a); Z.marks.push(["wasm(instantiate) fertig", performance.now() | 0, (performance.now() - t) | 0]); return r; };
  let frames = 0; const raf = () => { frames++; if (frames === 1 || frames === 10 || frames === 100) Z.marks.push(["bild " + frames, performance.now() | 0]); Z.frames = frames; requestAnimationFrame(raf); }; requestAnimationFrame(raf);
})()`;
await c.send("Page.addScriptToEvaluateOnNewDocument", { source: hook });
try {
  await c.goto("http://127.0.0.1:8377/index.html");
  await sleep(secs * 1000);
  const z = JSON.parse(await c.eval("JSON.stringify(Object.assign({}, window.__z, {res: performance.getEntriesByType('resource').map(r => [r.name.split('/').pop(), r.responseEnd|0, r.transferSize])}))", 60000));
  for (const k of Object.keys(z.gl)) z.gl[k] = Math.round(z.gl[k]);
  console.log("GL ms:", JSON.stringify(z.gl));
  console.log("Shader:", z.shaders, "Programme:", z.programs, "Bilder bisher:", z.frames);
  console.log("Marken:", JSON.stringify(z.marks));
  console.log("Dateien:", JSON.stringify(z.res));
  const big = z.long.filter((l) => l[1] >= 200);
  console.log("Blockaden >= 200 ms [start, dauer]:", JSON.stringify(big), "Summe", big.reduce((a, b) => a + b[1], 0));
} catch (e) { console.log("Fehler: " + e.message); } finally { await c.close(); }
for (const l of c.lines) if (!/requestFullscreen/.test(l) && l.trim().length > 12) console.log(l.slice(0, 200));
