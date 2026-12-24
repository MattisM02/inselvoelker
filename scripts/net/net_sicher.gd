extends RefCounted
## Zustellsicherung für eine Verbindung, unabhängig vom Transport: macht aus einer Leitung, die Pakete verlieren,
## verdoppeln und vertauschen darf (UDP, ENet ohne Zustellgarantie, später WebRTC oder ein Relay), eine Leitung, auf
## der jede Nachricht genau einmal und in der Reihenfolge des Absenders ankommt.
## Wie: Jede Nachricht wird in Teile zerlegt (TEIL_BYTES), jedes Teil bekommt eine laufende Nummer. Die Gegenseite
## quittiert (alles bis Nummer n, dazu eine Bitmaske für die nächsten 32). Was nach WARTEN_MS ohne Quittung bleibt,
## geht erneut hinaus, höchstens mit WARTEN_MAX_MS Abstand: Nach einem Ausfall läuft die Leitung binnen einer Sekunde
## wieder (ENet verdoppelt die Wartezeit dagegen mit jeder Wiederholung, eine Richtung blieb so minutenlang stumm).
## Doppelte Teile werden an der Nummer erkannt und verworfen.
## Benutzung: sende(daten) -> Pakete für den Transport; empfange(paket) -> fertige Nachrichten; takt(jetzt) -> Pakete,
## die jetzt (noch einmal) hinaus müssen (Wiederholungen, Quittungen). Diese Klasse kennt keinen Transport.

## Nutzlast je Teil: mit Kopf, Verschlüsselung des Transports und UDP unter 1200 Bytes (passt überall in ein Paket).
const TEIL_BYTES := 1000
## Teile, die gleichzeitig unterwegs (unquittiert) sein dürfen; der Rest wartet.
const FENSTER := 128
## Erste Wiederholung nach so langer Stille bzw. nach der doppelten gemessenen Laufzeit; nie später als WARTEN_MAX_MS.
const WARTEN_MS := 250
const WARTEN_MAX_MS := 1000
## Eine Quittung darf so lange auf eine eigene Nachricht warten, mit der sie mitreisen kann.
const QUITTUNG_MS := 40
## Ohne eigene Nachricht geht so oft ein Lebenszeichen hinaus (eine Quittung): Daran, wie lange nichts mehr kam
## (still), erkennen beide Seiten eine tote Leitung, ohne sich auf den Transport zu verlassen.
const LEBENSZEICHEN_MS := 1000
## Teile, die vor ihrer Zeit ankommen, werden so weit voraus aufgehoben.
const VORAUS := 1024

enum Art { TEIL = 0xA1, QUITTUNG = 0xA2 }
const KOPF_TEIL := 14
const KOPF_QUITTUNG := 9

## Fehler der Gegenseite (unsinniges Paket, zu große Nachricht): Die Verbindung ist zu trennen.
var fehler := ""
## Größte Nachricht, die angenommen wird (Bytes).
var groesste := 1 << 20
## Zuletzt gemessene Laufzeit hin und zurück (ms), 0 = noch keine.
var laufzeit := 0
## Zähler (Tests, Diagnose).
var wiederholt := 0
var doppelt := 0

# Senden: wartende Teile [daten, letztes?], unterwegs: nummer -> {daten, letztes, um, erst, n}
var _wartend: Array = []
var _unterwegs := {}
var _naechste := 0
# Empfangen: nächste erwartete Nummer, voraus angekommene Teile, die Nachricht im Aufbau.
var _erwartet := 0
var _voraus := {}
var _bau := PackedByteArray()
var _quittung_seit := 0
var _gehoert := 0
var _gesendet := 0
var _beginn := 0


func _init(max_bytes := 1 << 20) -> void:
	groesste = max_bytes


## Noch nicht quittierte Teile (unterwegs oder wartend)?
func offen() -> int:
	return _wartend.size() + _unterwegs.size()


## So lange kam von der Gegenseite nichts mehr (ms), gerechnet ab dem ersten takt.
func still(jetzt: int) -> int:
	return jetzt - maxi(_gehoert, _beginn) if _beginn > 0 else 0


## Nachricht aufgeben. Liefert die Pakete, die sofort auf den Transport gehören.
func sende(daten: PackedByteArray, jetzt: int) -> Array:
	var von := 0
	while true:
		var bis := mini(von + TEIL_BYTES, daten.size())
		_wartend.append([daten.slice(von, bis), bis >= daten.size()])
		von = bis
		if von >= daten.size():
			break
	return _nachschub(jetzt)


## Paket vom Transport. Liefert die fertigen Nachrichten in der Reihenfolge des Absenders (meist keine oder eine).
func empfange(paket: PackedByteArray, jetzt: int) -> Array:
	var fertig: Array = []
	if fehler != "" or paket.is_empty():
		return fertig
	_gehoert = jetzt
	match int(paket[0]):
		Art.QUITTUNG:
			if paket.size() != KOPF_QUITTUNG:
				fehler = "Quittung mit falscher Länge"  # i18n: aus
				return fertig
			_quittiert(paket.decode_u32(1), paket.decode_u32(5), jetzt)
		Art.TEIL:
			if paket.size() < KOPF_TEIL or paket.size() > KOPF_TEIL + TEIL_BYTES:
				fehler = "Teil mit falscher Länge"  # i18n: aus
				return fertig
			_quittiert(paket.decode_u32(5), paket.decode_u32(9), jetzt)
			var nr := paket.decode_u32(1)
			if _quittung_seit == 0:
				_quittung_seit = jetzt
			if nr < _erwartet or _voraus.has(nr):
				doppelt += 1
				return fertig
			if nr - _erwartet >= VORAUS:
				return fertig  # zu weit voraus: verwerfen, der Absender wiederholt es
			_voraus[nr] = [paket.slice(KOPF_TEIL), int(paket[13]) == 1]
			while _voraus.has(_erwartet):
				var teil: Array = _voraus[_erwartet]
				_voraus.erase(_erwartet)
				_erwartet += 1
				_bau.append_array(teil[0])
				if _bau.size() > groesste:
					fehler = "Nachricht zu groß"  # i18n: aus
					return fertig
				if teil[1]:
					fertig.append(_bau)
					_bau = PackedByteArray()
		_:
			fehler = "Unbekanntes Paket"  # i18n: aus
	return fertig


## Regelmäßig aufrufen (jedes Bild): Pakete, die jetzt hinaus müssen (Wiederholungen, wartende Teile, Quittungen).
func takt(jetzt: int) -> Array:
	var raus: Array = []
	if fehler != "":
		return raus
	if _beginn == 0:
		_beginn = jetzt
		_gesendet = jetzt
	var warten := clampi(2 * laufzeit, WARTEN_MS, WARTEN_MAX_MS) if laufzeit > 0 else WARTEN_MS
	for nr in _unterwegs:
		var u: Dictionary = _unterwegs[nr]
		# Mit jeder Wiederholung etwas länger warten, aber nie länger als WARTEN_MAX_MS.
		if jetzt - int(u.um) >= mini(warten * int(u.n), WARTEN_MAX_MS):
			u.um = jetzt
			u.n = int(u.n) + 1
			wiederholt += 1
			raus.append(_teil(nr, u))
	raus.append_array(_nachschub(jetzt))
	if raus.is_empty() and ((_quittung_seit > 0 and jetzt - _quittung_seit >= QUITTUNG_MS) or jetzt - _gesendet >= LEBENSZEICHEN_MS):
		var q := PackedByteArray()
		q.resize(KOPF_QUITTUNG)
		q[0] = Art.QUITTUNG
		q.encode_u32(1, _erwartet)
		q.encode_u32(5, _maske())
		raus.append(q)
	if not raus.is_empty():
		_quittung_seit = 0  # jedes Paket trägt die Quittung mit
		_gesendet = jetzt
	return raus


func _nachschub(jetzt: int) -> Array:
	var raus: Array = []
	while not _wartend.is_empty() and _unterwegs.size() < FENSTER:
		var w: Array = _wartend.pop_front()
		var u := {"daten": w[0], "letztes": w[1], "um": jetzt, "erst": jetzt, "n": 1}
		_unterwegs[_naechste] = u
		raus.append(_teil(_naechste, u))
		_naechste += 1
	if not raus.is_empty():
		_quittung_seit = 0
		_gesendet = jetzt
	return raus


func _teil(nr: int, u: Dictionary) -> PackedByteArray:
	var p := PackedByteArray()
	p.resize(KOPF_TEIL)
	p[0] = Art.TEIL
	p.encode_u32(1, nr)
	p.encode_u32(5, _erwartet)
	p.encode_u32(9, _maske())
	p[13] = 1 if u.letztes else 0
	p.append_array(u.daten)
	return p


## Bit i: Teil _erwartet + 1 + i ist schon da (das Teil _erwartet selbst fehlt ja).
func _maske() -> int:
	var m := 0
	for i in 32:
		if _voraus.has(_erwartet + 1 + i):
			m |= 1 << i
	return m


func _quittiert(bis: int, maske: int, jetzt: int) -> void:
	if bis > _naechste:
		fehler = "Quittung für nie gesendete Teile"  # i18n: aus
		return
	for nr in _unterwegs.keys():
		var da: bool = nr < bis or (nr > bis and nr - bis - 1 < 32 and (maske >> (nr - bis - 1)) & 1 == 1)
		if da:
			var u: Dictionary = _unterwegs[nr]
			var ms := maxi(1, jetzt - int(u.erst))
			if int(u.n) == 1:  # nur ohne Wiederholung ist die Laufzeit eindeutig
				laufzeit = ms if laufzeit == 0 else (laufzeit * 7 + ms) / 8
			elif laufzeit == 0:
				laufzeit = ms  # lange Leitung: lieber zu hoch geschätzt als jedes Teil mehrfach geschickt
			_unterwegs.erase(nr)
