extends RefCounted
## Einladungscode für das Online-Spiel. Üblich ist der kurze Code (12 Zeichen, nur ein Geheimnis, siehe unten).
## Der lange Code bleibt gültig (selbes Netz, von Hand freigegebener Port): Adresse des Hosts (IPv4 + Port), ein zufälliges Geheimnis (64 Bit)
## und eine Prüfung, als 24 Zeichen in sechs Vierergruppen ("7KQ2-M9XA-…"). Das Geheimnis sichert die
## Verbindung (net_crypto.gd); ohne den Code kommt niemand in die Lobby.
## Zeichen: Ziffern und Großbuchstaben ohne I, L, O, U (nicht verwechselbar, am Controller wählbar).

const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const SECRET_BYTES := 8
## IPv4 (4) + Port (1, als Abstand zu DEFAULT_PORT) + Geheimnis (8) + Prüfung (2) = 15 Bytes = 24 Zeichen.
const RAW_BYTES := 15
const LENGTH := 24
const GROUP := 4
const DEFAULT_PORT := 24680
## Kurzer Code (docs/online.md, „Der kurze Code“): 16 Zeichen = 64 Bit Geheimnis + 16 Bit Prüfung. Er enthält
## keine Adresse; Host und Gast finden sich über den Treffpunkt (net_meet.gd).
const SHORT_LENGTH := 16
const SHORT_RAW := 10


## Neues Geheimnis aus dem Zufall des Betriebssystems.
static func new_secret() -> PackedByteArray:
	return Crypto.new().generate_random_bytes(SECRET_BYTES)


## Code aus Adresse und Geheimnis; "" bei ungültiger Adresse.
static func encode(ip: String, port: int, secret: PackedByteArray) -> String:
	var parts := ip.split(".")
	if parts.size() != 4 or port < DEFAULT_PORT or port > DEFAULT_PORT + 255 or secret.size() != SECRET_BYTES:
		return ""
	var raw := PackedByteArray()
	for s in parts:
		if not s.is_valid_int() or int(s) < 0 or int(s) > 255:
			return ""
		raw.append(int(s))
	raw.append(port - DEFAULT_PORT)
	raw.append_array(secret)
	raw.append_array(_check(raw))
	return pretty(_to_text(raw))


## Code lesen: {ok, ip, port, secret, err}. Bindestriche, Leerzeichen und Kleinbuchstaben sind erlaubt,
## O zählt als 0, I und L als 1.
static func decode(text: String) -> Dictionary:
	var clean := normalize(text)
	if clean.length() == SHORT_LENGTH:
		return _decode_short(clean)
	if clean.length() != LENGTH:
		return {"ok": false, "err": "Der Code hat %d Zeichen." % SHORT_LENGTH}
	var raw := _from_text(clean)
	if raw.size() != RAW_BYTES or _check(raw.slice(0, RAW_BYTES - 2)) != raw.slice(RAW_BYTES - 2):
		return {"ok": false, "err": "Der Code stimmt nicht – bitte Tippfehler prüfen."}
	return {"ok": true, "err": "", "short": false, "ip": "%d.%d.%d.%d" % [raw[0], raw[1], raw[2], raw[3]],
		"port": DEFAULT_PORT + raw[4], "secret": raw.slice(5, 5 + SECRET_BYTES)}


## Kurzer Code aus seinem Geheimnis ("K7QM-2XPA-9RTD-4HWB"); "" bei ungültigem Geheimnis.
static func encode_short(secret: PackedByteArray) -> String:
	if secret.size() != SECRET_BYTES:
		return ""
	var raw := secret.duplicate()
	raw.append_array(_check_short(secret))
	return pretty(_to_text(raw))


static func _decode_short(clean: String) -> Dictionary:
	var raw := _from_text(clean)
	if raw.size() != SHORT_RAW or raw.slice(SECRET_BYTES) != _check_short(raw.slice(0, SECRET_BYTES)):
		return {"ok": false, "err": "Der Code stimmt nicht – bitte Tippfehler prüfen."}
	return {"ok": true, "err": "", "short": true, "secret": raw.slice(0, SECRET_BYTES)}


static func _check_short(secret: PackedByteArray) -> PackedByteArray:
	var raw := "kurz".to_utf8_buffer()
	raw.append_array(secret)
	return _check(raw)


## Nur gültige Zeichen, groß, ohne Trenner (höchstens LENGTH Zeichen).
static func normalize(text: String) -> String:
	var out := ""
	for ch in text.to_upper():
		var c: String = ch
		if c == "O":
			c = "0"
		elif c == "I" or c == "L":
			c = "1"
		if ALPHABET.contains(c) and out.length() < LENGTH:
			out += c
	return out


## Vierergruppen mit Bindestrich (auch für unfertige Eingaben).
static func pretty(text: String) -> String:
	var clean := normalize(text)
	var groups: PackedStringArray = []
	for i in range(0, clean.length(), GROUP):
		groups.append(clean.substr(i, GROUP))
	return "-".join(groups)


## Zwei Prüfbytes: Von 65.536 Tippfehlern rutscht im Schnitt einer durch.
static func _check(raw: PackedByteArray) -> PackedByteArray:
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(raw)
	return hc.finish().slice(0, 2)


## 5 Bit je Zeichen, höchstwertiges Bit zuerst (15 Bytes = genau 24 Zeichen).
static func _to_text(raw: PackedByteArray) -> String:
	var out := ""
	var acc := 0
	var bits := 0
	for b in raw:
		acc = (acc << 8) | b
		bits += 8
		while bits >= 5:
			bits -= 5
			out += ALPHABET[(acc >> bits) & 31]
		acc &= (1 << bits) - 1
	return out


static func _from_text(text: String) -> PackedByteArray:
	var out := PackedByteArray()
	var acc := 0
	var bits := 0
	for ch in text:
		var v := ALPHABET.find(ch)
		if v < 0:
			return PackedByteArray()
		acc = (acc << 5) | v
		bits += 5
		if bits >= 8:
			bits -= 8
			out.append((acc >> bits) & 0xff)
			acc &= (1 << bits) - 1
	return out
