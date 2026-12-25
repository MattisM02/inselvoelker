// Kleiner lokaler Server für den Web-Build (nur 127.0.0.1). Aufruf: node tools/web_touch/server.mjs [port] [ordner]
// http://127.0.0.1:8377/                    -> Spiel
// http://127.0.0.1:8377/?a=--qa-autoplay    -> Spiel mit Startoptionen (mehrere mit Komma; kommen hinter "--" an)
import { createServer } from "node:http";
import { readFile, stat } from "node:fs/promises";
import { join, extname, normalize } from "node:path";
const port = +(process.argv[2] || 8377);
const root = process.argv[3] || "builds/web";
const types = { ".html": "text/html; charset=utf-8", ".js": "text/javascript", ".wasm": "application/wasm", ".pck": "application/octet-stream", ".png": "image/png", ".css": "text/css; charset=utf-8", ".json": "application/json" };
createServer(async (req, res) => {
  try {
    const url = new URL(req.url, "http://x");
    let path = normalize(decodeURIComponent(url.pathname)).replace(/^([/\\])+/, "");
    if (path === "" || path === ".") path = "index.html";
    if (path.includes("..")) throw new Error("nein");
    const file = join(root, path);
    let body = await readFile(file);
    if (path === "index.html" && url.searchParams.get("a")) {
      const args = ["--", ...url.searchParams.get("a").split(",")];
      body = Buffer.from(body.toString("utf8").replace('"args":[]', '"args":' + JSON.stringify(args)));
    }
    res.writeHead(200, { "Content-Type": types[extname(path)] || "application/octet-stream", "Content-Length": body.length, "Cache-Control": "no-store" });
    res.end(body);
  } catch {
    res.writeHead(404); res.end("404");
  }
}).listen(port, "127.0.0.1", () => console.log(`http://127.0.0.1:${port}/  (${root})`));
