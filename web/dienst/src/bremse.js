// Ratenbremsen. Eimer je Verbindung (Nachrichten und Bytes) und Fenster-Zähler je IP-Hash.

export class Eimer {
  constructor(jeS, stoss, jetzt) {
    this.jeS = jeS;
    this.stoss = stoss;
    this.inhalt = stoss;
    this.zeit = jetzt;
  }
  // true, wenn `menge` entnommen werden durfte.
  nimm(menge, jetzt) {
    this.inhalt = Math.min(this.stoss, this.inhalt + ((jetzt - this.zeit) / 1000) * this.jeS);
    this.zeit = jetzt;
    if (this.inhalt < menge) return false;
    this.inhalt -= menge;
    return true;
  }
}

// Zählt Ereignisse je Schlüssel in festen Zeitfenstern. Hält nur Hashes, räumt abgelaufene Fenster weg und hat
// eine harte Obergrenze an Einträgen (sonst könnte eine Flut aus vielen Adressen den Speicher füllen).
export class Fenster {
  constructor(grenze, fensterMs, maxEintraege = 50000) {
    this.grenze = grenze;
    this.fensterMs = fensterMs;
    this.max = maxEintraege;
    this.karte = new Map();
  }
  erlaubt(schluessel, jetzt) {
    let e = this.karte.get(schluessel);
    if (!e || jetzt - e.start >= this.fensterMs) {
      if (this.karte.size >= this.max) this.aufraeumen(jetzt);
      if (this.karte.size >= this.max) return false; // voll: lieber abweisen als Speicher sprengen
      e = { start: jetzt, n: 0 };
      this.karte.set(schluessel, e);
    }
    e.n += 1;
    return e.n <= this.grenze;
  }
  aufraeumen(jetzt) {
    for (const [k, e] of this.karte) if (jetzt - e.start >= this.fensterMs) this.karte.delete(k);
  }
}

// IP → kurzer Hash. Salz: optionales Secret BREMSE_SALZ (wrangler secret put, docs/deploy.md) plus das UTC-Datum,
// damit derselbe Schlüssel überall gleich ist (sonst wirkt die Bremse je Isolat anders) und täglich wechselt.
// Die Adresse taucht so nirgends im Klartext auf, auch nicht in der Bremse; gespeichert wird der Hash nicht.
export async function ipHash(ip, salz = "", jetzt = Date.now()) {
  const tag = new Date(jetzt).toISOString().slice(0, 10);
  const daten = new TextEncoder().encode(`inselvoelker-bremse|${salz}|${tag}|${String(ip || "?")}`);
  const h = new Uint8Array(await crypto.subtle.digest("SHA-256", daten));
  return [...h.slice(0, 12)].map((x) => x.toString(16).padStart(2, "0")).join("");
}
