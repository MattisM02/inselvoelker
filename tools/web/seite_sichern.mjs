// Nach dem Web-Export (tools/export_web.sh): Seitendateien dazulegen, Prüfsummen (SRI) eintragen und die Seite
// streng prüfen (docs/security.md, Teil 2). Exit 1, wenn etwas nicht stimmt; dann nicht veröffentlichen.
// Aufruf: node tools/web/seite_sichern.mjs [ordner=builds/web]
// Geprüft: keine eingebetteten Skripte (außer dem Datenblock type="application/json"), keine <style>-Blöcke,
// keine style=- oder on…=-Attribute, keine fremden Adressen in src/href, Inhaltsrichtlinie ohne
// 'unsafe-inline'/'unsafe-eval', keine Schlüssel/Tokens in den ausgelieferten Textdateien.
import { readFileSync, writeFileSync, copyFileSync, readdirSync, existsSync } from "node:fs";
import { createHash } from "node:crypto";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const HIER = dirname(fileURLToPath(import.meta.url));
const ORDNER = process.argv[2] || "builds/web";
const DAZU = ["iv_web.js", "iv_start.js", "iv_seite.css", "datenschutz.html"];
const fehler = [];

for (const f of DAZU) copyFileSync(join(HIER, f), join(ORDNER, f));

const sri = (datei) => "sha384-" + createHash("sha384").update(readFileSync(join(ORDNER, datei))).digest("base64");

function pruefeSeite(html, name) {
  const f = [];
  for (const m of html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script>/gi)) {
    const attr = m[1];
    if (/\bsrc\s*=/.test(attr)) {
      if (m[2].trim()) f.push(`${name}: <script src> mit Inhalt`);
    } else if (!/type\s*=\s*"application\/json"/.test(attr)) {
      f.push(`${name}: eingebettetes Skript`);
    } else if (/<\/?script/i.test(m[2])) {
      f.push(`${name}: Datenblock enthält <script`);
    }
  }
  if (/<style\b/i.test(html)) f.push(`${name}: <style>-Block`);
  if (/\sstyle\s*=/i.test(html)) f.push(`${name}: style=-Attribut`);
  if (/\son[a-z]+\s*=/i.test(html)) f.push(`${name}: on…=-Attribut (eingebettetes Skript)`);
  if (/javascript:/i.test(html)) f.push(`${name}: javascript:-Adresse`);
  for (const m of html.matchAll(/<(script|link|img|iframe|source|audio|video)\b[^>]*\b(?:src|href)\s*=\s*"([^"]*)"/gi)) {
    if (/^(?:[a-z]+:)?\/\//i.test(m[2])) f.push(`${name}: fremde Adresse ${m[2]}`);
  }
  const csp = html.match(/http-equiv="Content-Security-Policy"\s+content="([^"]*)"/i);
  if (!csp) f.push(`${name}: keine Inhaltsrichtlinie`);
  else {
    if (/'unsafe-inline'|'unsafe-eval'|\*/.test(csp[1])) f.push(`${name}: Inhaltsrichtlinie zu weit: ${csp[1]}`);
    for (const d of ["object-src 'none'", "base-uri 'none'", "form-action 'none'"]) {
      if (!csp[1].includes(d)) f.push(`${name}: Inhaltsrichtlinie ohne ${d}`);
    }
  }
  if (!/<meta name="referrer" content="no-referrer">/.test(html)) f.push(`${name}: keine Referrer-Regel`);
  return f;
}

// Prüfsummen an alle eigenen Skripte und Stile der Startseite (der Browser lädt sie nur unverändert).
const seite = join(ORDNER, "index.html");
// Alte Prüfsummen (zweiter Lauf) zuerst entfernen, sonst bliebe nach einer Änderung eine falsche stehen.
let html = readFileSync(seite, "utf8").replace(/ integrity="sha384-[^"]*"/g, "");
html = html.replace(/<(script|link)\b([^>]*?)\s(src|href)="([^"]+)"([^>]*)>/g, (alles, tag, vor, art, url, nach) => {
  if (tag === "link" && !/rel="stylesheet"/.test(vor + nach)) return alles;
  const datei = url.split("?")[0];
  if (!existsSync(join(ORDNER, datei))) {
    fehler.push(`index.html: ${datei} fehlt im Export`);
    return alles;
  }
  return `<${tag}${vor} ${art}="${url}" integrity="${sri(datei)}"${nach}>`;
});
writeFileSync(seite, html);

for (const f of ["index.html", "datenschutz.html"]) {
  fehler.push(...pruefeSeite(readFileSync(join(ORDNER, f), "utf8"), f));
}
if (!html.includes('href="datenschutz.html"')) fehler.push("index.html: kein Verweis auf datenschutz.html");

// Keine Geheimnisse in dem, was ausgeliefert wird.
const GEHEIM = [
  /-----BEGIN [A-Z ]*PRIVATE KEY-----/, /\bghp_[A-Za-z0-9]{30,}/, /\bgithub_pat_[A-Za-z0-9_]{30,}/,
  /\bAKIA[0-9A-Z]{16}\b/, /\bsk-[A-Za-z0-9_-]{30,}/, /\bxox[bap]-[A-Za-z0-9-]{20,}/,
  /CLOUDFLARE_API_TOKEN\s*[=:]\s*\S{20,}/, /\b\d{8,10}:AA[A-Za-z0-9_-]{30,}\b/,
];
for (const f of readdirSync(ORDNER)) {
  if (!/\.(html|js|css|json|txt)$/.test(f)) continue;
  const text = readFileSync(join(ORDNER, f), "utf8");
  for (const g of GEHEIM) if (g.test(text)) fehler.push(`${f}: sieht nach einem Schlüssel aus (${g})`);
}

if (fehler.length) {
  console.log("Seite NICHT in Ordnung:");
  for (const f of fehler) console.log("  - " + f);
  process.exit(1);
}
console.log(`Seite in Ordnung: ${DAZU.length} Dateien dazugelegt, Prüfsummen gesetzt, keine eingebetteten Skripte/Stile.`);
