extends RefCounted
## Treffpunkt für den Einladungscode: Schlüssel und Nachrichten, mit denen sich Host und Gast finden.
## Zwei Stufen (docs/online.md, „Sicherheit im Einzelnen“):
## - Außen: Die ersten drei Zeichen des Codes nennen den Treffpunkt beim Vermittlungsdienst und hüllen die
##   Nachrichten ein. Das ist kein Geheimnis (es gibt nur 24.389 Treffpunkte), es trennt nur die Spiele.
## - Innen: Der Gast schickt seinen Wert für den Schlüsselaustausch (net_pake.gd, Passwort = alle 6 Zeichen),
##   der Host antwortet mit seinem Wert und seinen Adressen – verschlüsselt mit dem gemeinsamen Schlüssel.
##   Erst dann schickt der Gast seine Adressen. Wer den Code nicht kennt, liest keine Adresse und kann aus
##   dem Mitgeschnittenen den Code auch nicht in Ruhe ausrechnen.
## Form der Nachrichten: n = Kennung des Versuchs, y = Wert für den Austausch, s = innere Nachricht,
## c = Adressen ("ip:port"), d = Ersatzweg des Hosts.

const CONTEXT := "inselvoelker-treffpunkt-v2"
const IV_BYTES := 16
const MAC_BYTES := 32
const MAX_TEXT := 3000
const MAX_CANDIDATES := 12
const NetCode = preload("res://scripts/net/net_code.gd")


## Hauptschlüssel der äußeren Hülle aus dem Treffpunkt des Codes (bewusst nicht geheim, siehe oben).
static func room_master(code: String) -> PackedByteArray:
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(CONTEXT.to_utf8_buffer())
	hc.update(NetCode.room(code).to_utf8_buffer())
	return hc.finish()


## Alles, was aus einem Hauptschlüssel folgt (Hülle: room_master; innen: Schlüssel aus dem Austausch):
## {topic, g_enc, g_mac, h_enc, h_mac, probe}.
static func keys(master: PackedByteArray) -> Dictionary:
	var c := Crypto.new()
	var d := func(label: String) -> PackedByteArray:
		return c.hmac_digest(HashingContext.HASH_SHA256, master, label.to_utf8_buffer())
	return {
		"topic": "iv" + d.call("topic").hex_encode().left(40),
		"g_enc": d.call("gast-enc"), "g_mac": d.call("gast-mac"),
		"h_enc": d.call("host-enc"), "h_mac": d.call("host-mac"),
		"probe": d.call("probe"),
	}


## Nachricht verschlüsseln und signieren: IV (16) | Geheimtext | MAC (32).
static func seal(k: Dictionary, from_host: bool, msg: Dictionary) -> PackedByteArray:
	var c := Crypto.new()
	var plain := JSON.stringify(msg).to_utf8_buffer()
	var pad := 16 - plain.size() % 16
	for i in pad:
		plain.append(pad)
	var iv := c.generate_random_bytes(IV_BYTES)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, k.h_enc if from_host else k.g_enc, iv)
	var packet := iv.duplicate()
	packet.append_array(aes.update(plain))
	aes.finish()
	packet.append_array(c.hmac_digest(HashingContext.HASH_SHA256, k.h_mac if from_host else k.g_mac, packet))
	return packet


## Nachricht der anderen Seite prüfen und lesen; {} bei allem, was nicht passt.
static func open(k: Dictionary, from_host: bool, packet: PackedByteArray) -> Dictionary:
	var n := packet.size() - IV_BYTES - MAC_BYTES
	if n < 16 or n % 16 != 0 or packet.size() > MAX_TEXT:
		return {}
	var c := Crypto.new()
	var body := packet.slice(0, packet.size() - MAC_BYTES)
	var want := c.hmac_digest(HashingContext.HASH_SHA256, k.h_mac if from_host else k.g_mac, body)
	if not c.constant_time_compare(want, packet.slice(packet.size() - MAC_BYTES)):
		return {}
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, k.h_enc if from_host else k.g_enc, packet.slice(0, IV_BYTES))
	var plain := aes.update(packet.slice(IV_BYTES, IV_BYTES + n))
	aes.finish()
	var pad := int(plain[-1])
	if pad < 1 or pad > 16:
		return {}
	var json := JSON.new()
	if json.parse(plain.slice(0, plain.size() - pad).get_string_from_utf8()) != OK or not json.data is Dictionary:
		return {}
	var msg: Dictionary = json.data
	return msg if form_ok(msg) else {}


## Form prüfen: n Pflicht (32 Hex-Zeichen); y, s, c, d nur in ihrer Form; nichts sonst.
static func form_ok(msg: Dictionary) -> bool:
	if not msg.get("n") is String or str(msg.n).length() != 32 or not _hex(str(msg.n)):
		return false
	for k in msg:
		if not str(k) in ["n", "y", "s", "c", "d"]:
			return false
	if msg.has("y") and (not msg.y is String or str(msg.y).length() != 64 or not _hex(str(msg.y))):
		return false
	if msg.has("s") and (not msg.s is String or from_text(str(msg.s)).is_empty()):
		return false
	if msg.has("d") and (not msg.d is String or (str(msg.d) != "" and parse_addr(str(msg.d)).is_empty())):
		return false
	if msg.has("c"):
		if not msg.c is Array or msg.c.size() > MAX_CANDIDATES:
			return false
		for a in msg.c:
			if not a is String or parse_addr(a).is_empty():
				return false
	return true


static func _hex(t: String) -> bool:
	for ch in t:
		if not "0123456789abcdefABCDEF".contains(ch):  # i18n: aus
			return false
	return true


## Für Dienste, die nur Text weiterreichen.
static func to_text(packet: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(packet)


static func from_text(text: String) -> PackedByteArray:
	if text.length() > MAX_TEXT * 2 or text.length() < 64:
		return PackedByteArray()
	for ch in text:
		if not "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=".contains(ch):  # i18n: aus
			return PackedByteArray()
	return Marshalls.base64_to_raw(text)


## "1.2.3.4:5678" oder "[2001:db8::1]:5678".
static func addr(ip: String, port: int) -> String:
	return ("[%s]:%d" if ip.contains(":") else "%s:%d") % [ip, port]


## Adresse lesen: [ip, port] oder [] (ungültig, Rundruf, 0.0.0.0).
static func parse_addr(text: String) -> Array:
	var cut := text.rfind(":")
	if cut < 1 or text.length() > 60:
		return []
	var ip := text.left(cut).trim_prefix("[").trim_suffix("]")
	var port_text := text.substr(cut + 1)
	if not port_text.is_valid_int() or not ip.is_valid_ip_address():
		return []
	var port := int(port_text)
	if port < 1 or port > 65535 or ip.begins_with("0.") or ip.begins_with("255.") or ip == "::":
		return []
	if not ip.contains(":") and int(ip.get_slice(".", 0)) >= 224:
		return []
	return [ip, port]
