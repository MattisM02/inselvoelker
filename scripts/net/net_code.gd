extends RefCounted
## Einladungscode für das Online-Spiel. Üblich ist der kurze Code (12 Zeichen, nur ein Geheimnis, siehe unten).
## Der lange Code bleibt gültig (selbes Netz, von Hand freigegebener Port): Adresse des Hosts (IPv4 + Port), ein zufälliges Geheimnis (64 Bit)
## und eine Prüfziffer, als 24 Zeichen in sechs Vierergruppen ("7KQ2-M9XA-…"). Das Geheimnis sichert die
## Verbindung (net_crypto.gd); ohne den Code kommt niemand in die Lobby.
## Zeichen: Ziffern und Großbuchstaben ohne I, L, O, U (nicht verwechselbar, am Controller wählbar).

const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const SECRET_BYTES := 8
## IPv4 (4) + Port (2) + Geheimnis (8) + Prüfziffer (1) = 15 Bytes = 24 Zeichen.
const RAW_BYTES := 15
const LENGTH := 24
const GROUP := 4
const DEFAULT_PORT := 24680
## Kurzer Code (docs/online.md, „Der kurze Code“): 12 Zeichen = 57 Bit Geheimnis + 3 Bit Prüfung. Er enthält
## keine Adresse; Host und Gast finden sich über den Treffpunkt (net_meet.gd).
const SHORT_LENGTH := 12
const SHORT_BITS := 57


## Neues Geheimnis aus dem Zufall des Betriebssystems.
static func new_secret() -> PackedByteArray:
	return Crypto.new().generate_random_bytes(SECRET_BYTES)


## Code aus Adresse und Geheimnis; "" bei ungültiger Adresse.
static func encode(ip: String, port: int, secret: PackedByteArray) -> String:
	var parts := ip.split(".")
	if parts.size() != 4 or port < 1 or port > 65535 or secret.size() != SECRET_BYTES:
		return ""
	var raw := PackedByteArray()
	for s in parts:
		if not s.is_valid_int() or int(s) < 0 or int(s) > 255:
			return ""
		raw.append(int(s))
	raw.append(port >> 8)
	raw.append(port & 0xff)
	raw.append_array(secret)
	raw.append(_check(raw))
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
	if raw.size() != RAW_BYTES or _check(raw.slice(0, RAW_BYTES - 1)) != raw[RAW_BYTES - 1]:
		return {"ok": false, "err": "Der Code stimmt nicht – bitte Tippfehler prüfen."}
	var port := (raw[4] << 8) | raw[5]
	if port < 1:
		return {"ok": false, "err": "Der Code stimmt nicht – bitte Tippfehler prüfen."}
	return {"ok": true, "err": "", "short": false, "ip": "%d.%d.%d.%d" % [raw[0], raw[1], raw[2], raw[3]], "port": port,
		"secret": raw.slice(6, 6 + SECRET_BYTES)}


## Neues Geheimnis für einen kurzen Code (57 Bit in 8 Bytes, die obersten 7 Bit sind 0).
static func new_short_secret() -> PackedByteArray:
	var s := Crypto.new().generate_random_bytes(8)
	s[0] &= 0x01
	return s


## Kurzer Code aus seinem Geheimnis ("K7QM-2XPA-9RTD"); "" bei ungültigem Geheimnis.
static func encode_short(secret: PackedByteArray) -> String:
	if secret.size() != 8 or secret[0] > 1:
		return ""
	var v := _be64(secret) << 3 | _check_short(secret)
	var out := ""
	for i in SHORT_LENGTH:
		out += ALPHABET[(v >> (5 * (SHORT_LENGTH - 1 - i))) & 31]
	return pretty(out)


static func _decode_short(clean: String) -> Dictionary:
	var v := 0
	for ch in clean:
		v = (v << 5) | ALPHABET.find(ch)
	var secret := PackedByteArray()
	secret.resize(8)
	var body := v >> 3
	for i in 8:
		secret[7 - i] = (body >> (8 * i)) & 0xff
	if _check_short(secret) != (v & 7):
		return {"ok": false, "err": "Der Code stimmt nicht – bitte Tippfehler prüfen."}
	return {"ok": true, "err": "", "short": true, "secret": secret}


static func _be64(b: PackedByteArray) -> int:
	var v := 0
	for x in b:
		v = (v << 8) | x
	return v


static func _check_short(secret: PackedByteArray) -> int:
	var raw := "kurz".to_utf8_buffer()
	raw.append_array(secret)
	return _check(raw) & 7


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


static func _check(raw: PackedByteArray) -> int:
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(raw)
	return hc.finish()[0]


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
