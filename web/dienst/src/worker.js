// Cloudflare Worker: Signalisierung und Relay für Inselvölker im Browser.
// Eingang (Origin, Raum, Rolle, Ratenbremse je IP) hier, der Raum selbst in einem Durable Object (RaumObjekt).
// Keine Weiterleitungen, keine Logs mit Adressen, keine gespeicherten Inhalte. Ausrollen: docs/deploy.md.

import { DurableObject } from "cloudflare:workers";
import { GRENZEN, pruefeEingang } from "./regeln.js";
import { Fenster, ipHash } from "./bremse.js";
import { Raum } from "./raum.js";

// Rückfall, falls die Ratenbremsen-Bindungen fehlen: Zähler je Isolat (schwächer, aber besser als nichts).
const verbindungen = new Fenster(GRENZEN.VERBINDUNGEN_JE_MIN, 60 * 1000);
const hosts = new Fenster(GRENZEN.HOSTS_JE_10MIN, 10 * 60 * 1000);

const SICHER = {
  "Content-Type": "text/plain; charset=utf-8",
  "Cache-Control": "no-store",
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "no-referrer",
  "Strict-Transport-Security": "max-age=63072000; includeSubDomains",
  "Content-Security-Policy": "default-src 'none'; frame-ancestors 'none'",
};

function antwort(status) {
  return new Response(status === 200 ? "ok" : String(status), { status, headers: SICHER });
}

async function bremse(env, art, schluessel) {
  const bindung = art === "host" ? env.BREMSE_HOST : env.BREMSE_VERBINDUNG;
  if (bindung && typeof bindung.limit === "function") {
    const { success } = await bindung.limit({ key: schluessel });
    return success;
  }
  return (art === "host" ? hosts : verbindungen).erlaubt(schluessel, Date.now());
}

export default {
  async fetch(request, env) {
    const origins = String(env.ERLAUBTE_ORIGINS || "").split(",").map((s) => s.trim()).filter(Boolean);
    const url = new URL(request.url);
    if (url.pathname === "/gesund" && request.method === "GET") return antwort(200);
    if (request.method !== "GET") return antwort(405);
    const e = pruefeEingang(request.url, request.headers, origins);
    if (!e.ok) return antwort(e.status);
    const ip = await ipHash(request.headers.get("cf-connecting-ip"), env.BREMSE_SALZ || "");
    if (!(await bremse(env, "verbindung", ip))) return antwort(429);
    if (e.rolle === "host" && e.schluessel === null && !(await bremse(env, "host", ip))) return antwort(429);
    const id = env.RAEUME.idFromName(e.raum);
    // Nur die geprüften Werte gehen weiter, nie die Adresse.
    const innen = new Request(`https://raum/ws?rolle=${e.rolle}${e.schluessel ? "&k=" + e.schluessel : ""}`, {
      headers: { Upgrade: "websocket" },
    });
    return env.RAEUME.get(id).fetch(innen);
  },
};

export class RaumObjekt extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.state = ctx;
    this.raum = null;
    this.gemerkt = null; // zuletzt geschriebener Zustand (grob), "" = nichts gespeichert
    this.wecker = null;
  }

  async _raum() {
    if (this.raum && !this.raum.geschlossen) return this.raum;
    const jetzt = Date.now();
    const alt = this.raum ? null : await this.state.storage.get("zustand");
    this.raum = new Raum(jetzt, alt || null);
    for (const ws of this.state.getWebSockets()) {
      const a = ws.deserializeAttachment();
      if (a) this.raum.wiederherstellen(ws, a, jetzt);
    }
    return this.raum;
  }

  // Zustand und Wecker nur schreiben, wenn sich etwas geändert hat: der Zeitpunkt des letzten Verkehrs zählt
  // dafür nur auf die Minute genau. Sonst kostete jedes Relay-Stück einen Speicher-Schreibzugriff.
  async _merken() {
    const r = this.raum;
    const frist = r && !r.geschlossen ? r.takt(Date.now()) : null;
    if (!r || r.geschlossen || frist === null) {
      if (this.gemerkt !== "") await this.state.storage.deleteAll();
      this.gemerkt = "";
      this.wecker = null;
      return;
    }
    const z = r.zustand();
    const grob = JSON.stringify({ ...z, letzterVerkehr: Math.floor(z.letzterVerkehr / 60000) });
    if (grob !== this.gemerkt) {
      await this.state.storage.put("zustand", z);
      this.gemerkt = grob;
    }
    // Ein zu früher Wecker schadet nicht (takt prüft und stellt neu); neu stellen nur, wenn er früher muss.
    const wecker = Math.ceil(frist / 1000) * 1000;
    if (this.wecker === null || wecker < this.wecker) {
      await this.state.storage.setAlarm(wecker);
      this.wecker = wecker;
    }
  }

  async fetch(request) {
    const url = new URL(request.url);
    const rolle = url.searchParams.get("rolle");
    const k = url.searchParams.get("k");
    const raum = await this._raum();
    const paar = new WebSocketPair();
    const [client, server] = Object.values(paar);
    this.state.acceptWebSocket(server);
    const r = raum.betreten(server, rolle, k, Date.now());
    if (!r.ok) {
      server.close(r.code, r.grund);
      await this._merken();
      return new Response(null, { status: 101, webSocket: client });
    }
    server.serializeAttachment(r.anhang);
    await this._merken();
    return new Response(null, { status: 101, webSocket: client });
  }

  async webSocketMessage(ws, daten) {
    const raum = await this._raum();
    raum.nachricht(ws, daten, Date.now());
    await this._merken();
  }

  async webSocketClose(ws) {
    const raum = await this._raum();
    raum.verlassen(ws, Date.now());
    await this._merken();
  }

  async webSocketError(ws) {
    await this.webSocketClose(ws);
  }

  async alarm() {
    this.wecker = null;
    await this._raum();
    await this._merken();
  }
}
