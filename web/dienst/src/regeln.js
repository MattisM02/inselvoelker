// Grenzen und Eingangsprüfung des Signalisierungs-/Relay-Dienstes (docs/security.md).
// Reines JavaScript ohne Abhängigkeiten: läuft im Cloudflare Worker und unter Node (lokal.mjs, Tests).

export const GRENZEN = Object.freeze({
  GAESTE: 4,                 // höchstens 4 Gäste je Raum (Spiel: 2–4 Spieler + Reserve)
  TEXT_BYTES: 16 * 1024,     // eine Textnachricht (SDP/ICE, Treffpunkt) höchstens 16 KB
  BINAER_BYTES: 16 * 1024 + 1, // ein Relay-Stück: 16 KB + 1 Byte Kennung
  RAUM_LEBEN_MS: 4 * 60 * 60 * 1000,  // ein Raum lebt höchstens 4 h
  RAUM_LEER_MS: 15 * 60 * 1000,       // Host ohne Gast und ohne Verkehr: nach 15 min zu
  STILLE_MS: 10 * 60 * 1000,          // gar kein Verkehr im Raum: nach 10 min zu
  HOST_FRIST_MS: 30 * 1000,           // Host weg (Tab im Hintergrund): 30 s Frist zum Wiederkommen
  // Ratenbremse je Verbindung (Eimer: Füllung je Sekunde, Größe)
  NACHRICHTEN_JE_S: 60, NACHRICHTEN_STOSS: 200,
  BYTES_JE_S: 256 * 1024, BYTES_STOSS: 1024 * 1024,
  // Ratenbremse je IP (nur als Hash, nie gespeichert): neue Verbindungen je Minute
  VERBINDUNGEN_JE_MIN: 20,
  HOSTS_JE_10MIN: 6,
  VERSTOESSE: 20,            // so viele verworfene Nachrichten, dann wird die Verbindung getrennt
});

// Schließ-Codes (4000–4999 sind für Anwendungen frei)
export const ZU = Object.freeze({
  NORMAL: 1000,
  ZU_GROSS: 1009,
  REGEL: 4400,       // Nachricht verletzt das Format
  KEIN_RAUM: 4404,   // Gast: kein Host in diesem Raum
  BESETZT: 4409,     // Host: Raum schon belegt (anderen Code würfeln) / Raum voll
  ABGELAUFEN: 4410,  // Raum abgelaufen
  BREMSE: 4429,      // zu viel Verkehr
  HOST_WEG: 4499,    // Host kam nicht zurück
});

// Raumname = Treffpunkt-Thema aus net_meet.gd: "iv" + 40 Hex-Zeichen (aus den ersten 3 Zeichen des Codes
// abgeleitet). Der Dienst lernt so weder den Code noch dessen Anfang im Klartext.
const RAUM = /^iv[0-9a-f]{40}$/;
// Schlüssel zum Wiederkommen des Hosts: 32 Hex-Zeichen, vom Dienst vergeben.
const SCHLUESSEL = /^[0-9a-f]{32}$/;

// Prüft die Anfrage auf /ws. Liefert {ok:true, raum, rolle, schluessel} oder {ok:false, status}.
// erlaubteOrigins: Liste exakter Origins (z. B. ["https://mattism02.github.io"]). Ohne Origin-Kopf
// (exe, kein Browser) wird zugelassen: ein Browser schickt Origin bei WebSockets immer mit.
export function pruefeEingang(urlText, kopf, erlaubteOrigins) {
  let url;
  try { url = new URL(urlText); } catch { return { ok: false, status: 400 }; }
  if (url.pathname !== "/ws") return { ok: false, status: 404 };
  if ((kopf.get("upgrade") || "").toLowerCase() !== "websocket") return { ok: false, status: 426 };
  const origin = kopf.get("origin");
  if (origin !== null && !erlaubteOrigins.includes(origin)) return { ok: false, status: 403 };
  // Nur genau diese Parameter, jeder höchstens einmal.
  const namen = [...url.searchParams.keys()];
  if (namen.some((n) => !["raum", "rolle", "k"].includes(n)) || new Set(namen).size !== namen.length) {
    return { ok: false, status: 400 };
  }
  const raum = url.searchParams.get("raum") || "";
  const rolle = url.searchParams.get("rolle") || "";
  const k = url.searchParams.get("k");
  if (!RAUM.test(raum)) return { ok: false, status: 400 };
  if (rolle !== "host" && rolle !== "gast") return { ok: false, status: 400 };
  if (k !== null && (rolle !== "host" || !SCHLUESSEL.test(k))) return { ok: false, status: 400 };
  return { ok: true, raum, rolle, schluessel: k };
}

// Textnachricht streng prüfen. Erlaubt sind nur:
//   Gast → Dienst: {"t":"sig","d":D}   {"t":"bye"}
//   Host → Dienst: {"t":"sig","g":1..4,"d":D}   {"t":"bye","g":1..4} (Gast trennen)   {"t":"bye"}
// D ist ein Objekt oder eine Zeichenkette (SDP/ICE oder verschlüsselte Treffpunkt-Nachricht). Weitere Felder,
// andere Typen, Zahlen außerhalb des Bereichs: verworfen. Liefert das Objekt oder null.
export function pruefeText(text, rolle) {
  if (typeof text !== "string" || byteLaenge(text) > GRENZEN.TEXT_BYTES) return null;
  let m;
  try { m = JSON.parse(text); } catch { return null; }
  if (m === null || typeof m !== "object" || Array.isArray(m)) return null;
  const felder = Object.keys(m);
  const g = m.g;
  if (rolle === "host" && "g" in m && !(Number.isInteger(g) && g >= 1 && g <= GRENZEN.GAESTE)) return null;
  if (rolle === "gast" && "g" in m) return null;
  if (m.t === "sig") {
    const soll = rolle === "host" ? ["t", "g", "d"] : ["t", "d"];
    if (felder.length !== soll.length || !soll.every((f) => f in m)) return null;
    if (!(typeof m.d === "string" || (m.d !== null && typeof m.d === "object"))) return null;
    if (tiefe(m.d) > 6) return null;
    return m;
  }
  if (m.t === "bye") {
    if (felder.some((f) => f !== "t" && f !== "g")) return null;
    return m;
  }
  return null;
}

export function byteLaenge(text) {
  return new TextEncoder().encode(text).length;
}

function tiefe(x, n = 0) {
  if (n > 6 || x === null || typeof x !== "object") return n;
  let max = n;
  for (const v of Object.values(x)) max = Math.max(max, tiefe(v, n + 1));
  return max;
}

// Zufälliger Schlüssel (32 Hex) für das Wiederkommen des Hosts.
export function neuerSchluessel() {
  const b = new Uint8Array(16);
  crypto.getRandomValues(b);
  return [...b].map((x) => x.toString(16).padStart(2, "0")).join("");
}

// Vergleich in konstanter Zeit (gleich lange Hex-Texte).
export function gleich(a, b) {
  if (typeof a !== "string" || typeof b !== "string" || a.length !== b.length) return false;
  let d = 0;
  for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return d === 0;
}
