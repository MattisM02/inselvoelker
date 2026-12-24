// Ein Raum des Dienstes: ein Host, bis zu 4 Gäste. Unabhängig vom Transport (Cloudflare Durable Object oder
// Node in lokal.mjs). Ein Mitglied ist ein Objekt mit send(daten) und close(code, grund).
// Der Raum speichert keine Inhalte: Nachrichten gehen sofort weiter oder werden verworfen.
//
// Protokoll (mit web_touch2 abgestimmt, docs/security.md):
//   an den Host: {"t":"raum","k":K} nach dem Eintritt (K zum Wiederkommen), {"t":"peer","g":n},
//                {"t":"sig","g":n,"d":D}, {"t":"bye","g":n}
//   an den Gast: {"t":"peer"} (Host da), {"t":"sig","d":D}, {"t":"warte"} (Host kurz weg), {"t":"da"} (wieder da)
//   Binär: Gast schickt Rohdaten, der Host bekommt [g, ...]; der Host schickt [g, ...], der Gast bekommt Rohdaten.

import { GRENZEN, ZU, pruefeText, neuerSchluessel, gleich } from "./regeln.js";
import { Eimer } from "./bremse.js";

export class Raum {
  constructor(jetzt, zustand = null) {
    this.mitglieder = new Map(); // sock -> {rolle, g, nachrichten, bytes, verstoesse}
    this.erstellt = zustand?.erstellt ?? jetzt;
    this.schluessel = zustand?.schluessel ?? null;
    this.hostWegSeit = zustand?.hostWegSeit ?? null;
    this.letzterVerkehr = zustand?.letzterVerkehr ?? jetzt;
    this.geschlossen = false;
  }

  // Was ein Durable Object über das Schlafen hinweg aufheben muss (keine Inhalte, keine Adressen).
  zustand() {
    return { erstellt: this.erstellt, schluessel: this.schluessel, hostWegSeit: this.hostWegSeit, letzterVerkehr: this.letzterVerkehr };
  }

  host() {
    for (const [s, m] of this.mitglieder) if (m.rolle === "host") return s;
    return null;
  }

  gast(g) {
    for (const [s, m] of this.mitglieder) if (m.rolle === "gast" && m.g === g) return s;
    return null;
  }

  gaeste() {
    return [...this.mitglieder.values()].filter((m) => m.rolle === "gast");
  }

  // Nach dem Aufwachen eines Durable Objects: Mitglied mit seinem Anhang wieder eintragen.
  wiederherstellen(sock, anhang, jetzt) {
    this.mitglieder.set(sock, this._neu(anhang.rolle, anhang.g, jetzt));
  }

  _neu(rolle, g, jetzt) {
    return {
      rolle, g,
      nachrichten: new Eimer(GRENZEN.NACHRICHTEN_JE_S, GRENZEN.NACHRICHTEN_STOSS, jetzt),
      bytes: new Eimer(GRENZEN.BYTES_JE_S, GRENZEN.BYTES_STOSS, jetzt),
      verstoesse: 0,
    };
  }

  // Eintritt. Liefert {ok:true, anhang} oder {ok:false, code, grund}. Bei ok wurde das Mitglied aufgenommen und
  // hat seine erste Nachricht schon bekommen.
  betreten(sock, rolle, k, jetzt) {
    if (this.geschlossen || jetzt - this.erstellt >= GRENZEN.RAUM_LEBEN_MS) {
      return { ok: false, code: ZU.ABGELAUFEN, grund: "abgelaufen" };
    }
    if (rolle === "host") {
      if (this.host()) return { ok: false, code: ZU.BESETZT, grund: "besetzt" };
      const wieder = this.schluessel !== null;
      if (wieder && !(this.hostWegSeit !== null && gleich(k, this.schluessel))) {
        return { ok: false, code: ZU.BESETZT, grund: "besetzt" };
      }
      if (!wieder && k !== null) return { ok: false, code: ZU.BESETZT, grund: "besetzt" };
      if (!wieder) this.schluessel = neuerSchluessel();
      this.hostWegSeit = null;
      this.letzterVerkehr = jetzt;
      const m = this._neu("host", 0, jetzt);
      this.mitglieder.set(sock, m);
      this._schick(sock, { t: "raum", k: this.schluessel });
      for (const gm of this.gaeste()) this._schick(sock, { t: "peer", g: gm.g });
      if (wieder) for (const [s, gm] of this.mitglieder) if (gm.rolle === "gast") this._schick(s, { t: "da" });
      return { ok: true, anhang: { rolle: "host", g: 0 } };
    }
    // Gast
    const h = this.host();
    if (!h) return { ok: false, code: ZU.KEIN_RAUM, grund: "kein host" };
    const belegt = new Set(this.gaeste().map((m) => m.g));
    let g = 0;
    for (let i = 1; i <= GRENZEN.GAESTE; i++) if (!belegt.has(i)) { g = i; break; }
    if (g === 0) return { ok: false, code: ZU.BESETZT, grund: "voll" };
    this.mitglieder.set(sock, this._neu("gast", g, jetzt));
    this.letzterVerkehr = jetzt;
    this._schick(h, { t: "peer", g });
    this._schick(sock, { t: "peer" });
    return { ok: true, anhang: { rolle: "gast", g } };
  }

  // Eine Nachricht eines Mitglieds (string = Text, Uint8Array/ArrayBuffer = Binär).
  nachricht(sock, daten, jetzt) {
    const m = this.mitglieder.get(sock);
    if (!m) return;
    const bin = typeof daten !== "string";
    const bytes = bin ? new Uint8Array(daten) : null;
    const laenge = bin ? bytes.length : daten.length * 3; // Text: obere Schranke ohne Kodieren
    if (bin ? laenge > GRENZEN.BINAER_BYTES : daten.length > GRENZEN.TEXT_BYTES) {
      this._trenne(sock, ZU.ZU_GROSS, "zu gross", jetzt);
      return;
    }
    if (!m.nachrichten.nimm(1, jetzt) || !m.bytes.nimm(Math.min(laenge, GRENZEN.TEXT_BYTES), jetzt)) {
      this._trenne(sock, ZU.BREMSE, "zu viel", jetzt);
      return;
    }
    this.letzterVerkehr = jetzt;
    if (bin) return this._binaer(sock, m, bytes, jetzt);
    const msg = pruefeText(daten, m.rolle);
    if (!msg) return this._verstoss(sock, m, jetzt);
    if (m.rolle === "gast") {
      if (msg.t === "bye") return this._trenne(sock, ZU.NORMAL, "bye", jetzt);
      const h = this.host();
      if (h) this._schick(h, { t: "sig", g: m.g, d: msg.d });
      return;
    }
    // Host
    if (msg.t === "bye") {
      if (msg.g === undefined) return this.schliessen(ZU.NORMAL, "host bye");
      const s = this.gast(msg.g);
      if (s) this._trenne(s, ZU.NORMAL, "vom host getrennt", jetzt);
      return;
    }
    const s = this.gast(msg.g);
    if (!s) return this._verstoss(sock, m, jetzt);
    this._schick(s, { t: "sig", d: msg.d });
  }

  _binaer(sock, m, bytes, jetzt) {
    if (m.rolle === "gast") {
      const h = this.host();
      if (!h || bytes.length > GRENZEN.BINAER_BYTES - 1) return this._verstoss(sock, m, jetzt);
      const aus = new Uint8Array(bytes.length + 1);
      aus[0] = m.g;
      aus.set(bytes, 1);
      this._roh(h, aus);
      return;
    }
    if (bytes.length < 2) return this._verstoss(sock, m, jetzt);
    const s = this.gast(bytes[0]);
    if (!s) return this._verstoss(sock, m, jetzt);
    this._roh(s, bytes.slice(1));
  }

  _verstoss(sock, m, jetzt) {
    m.verstoesse += 1;
    if (m.verstoesse >= GRENZEN.VERSTOESSE) this._trenne(sock, ZU.REGEL, "regel", jetzt);
  }

  // Ein Mitglied hat die Verbindung verloren oder wurde getrennt.
  verlassen(sock, jetzt) {
    const m = this.mitglieder.get(sock);
    if (!m) return;
    this.mitglieder.delete(sock);
    if (m.rolle === "gast") {
      const h = this.host();
      if (h) this._schick(h, { t: "bye", g: m.g });
      return;
    }
    if (this.geschlossen) return;
    this.hostWegSeit = jetzt;
    for (const [s] of this.mitglieder) this._schick(s, { t: "warte" });
  }

  // Zeitabläufe. Liefert den nächsten Zeitpunkt, zu dem takt wieder gerufen werden soll (oder null: Raum zu).
  takt(jetzt) {
    if (this.geschlossen) return null;
    const leer = this.mitglieder.size === 0 && this.hostWegSeit === null;
    if (jetzt - this.erstellt >= GRENZEN.RAUM_LEBEN_MS) return this.schliessen(ZU.ABGELAUFEN, "abgelaufen");
    if (jetzt - this.letzterVerkehr >= GRENZEN.STILLE_MS) return this.schliessen(ZU.ABGELAUFEN, "still");
    if (this.hostWegSeit !== null && jetzt - this.hostWegSeit >= GRENZEN.HOST_FRIST_MS) return this.schliessen(ZU.HOST_WEG, "host weg");
    if (this.host() && this.gaeste().length === 0 && jetzt - this.letzterVerkehr >= GRENZEN.RAUM_LEER_MS) {
      return this.schliessen(ZU.ABGELAUFEN, "leer");
    }
    if (leer && this.schluessel !== null) return this.schliessen(ZU.NORMAL, "leer");
    const fristen = [this.erstellt + GRENZEN.RAUM_LEBEN_MS, this.letzterVerkehr + GRENZEN.STILLE_MS];
    if (this.hostWegSeit !== null) fristen.push(this.hostWegSeit + GRENZEN.HOST_FRIST_MS);
    return Math.min(...fristen);
  }

  schliessen(code, grund) {
    this.geschlossen = true;
    for (const [s] of [...this.mitglieder]) {
      this.mitglieder.delete(s);
      try { s.close(code, grund); } catch {}
    }
    this.schluessel = null;
    this.hostWegSeit = null;
    return null;
  }

  _trenne(sock, code, grund, jetzt) {
    try { sock.close(code, grund); } catch {}
    this.verlassen(sock, jetzt);
  }

  _schick(sock, obj) {
    try { sock.send(JSON.stringify(obj)); } catch {}
  }

  _roh(sock, bytes) {
    try { sock.send(bytes); } catch {}
  }
}
