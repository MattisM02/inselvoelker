extends RefCounted
## Treffpunkt für den kurzen Einladungscode: Schlüssel und Nachrichten, mit denen sich Host und Gast finden.
## Aus dem Geheimnis des Codes wird ein Schlüssel gestreckt (teuer, damit Raten nichts bringt). Daraus kommen
## der Name des Treffpunkts beim Vermittlungsdienst und die Schlüssel für die kurzen Nachrichten, in denen
## beide Seiten ihre Adressen tauschen. Der Dienst sieht nur einen zufälligen Namen und Datenmüll – keine
## Adressen, keine Namen, keine Spielinhalte. Siehe docs/online.md.

## Strecken: ein SHA-256 über BLOCKS Blöcke zu je 64 KB, die alle das Geheimnis enthalten (rund 2,6 Millionen
## Runden der Hashfunktion). 57 Bit Geheimnis × diese Arbeit sind so teuer zu raten wie der lange Code
## (64 Bit × 20.000 Runden, net_crypto.gd).
const BLOCK_BYTES := 65536
const BLOCKS := 2560
const CONTEXT := "inselvoelker-treffpunkt-v1"
const IV_BYTES := 16
const MAC_BYTES := 32
const MAX_TEXT := 3000
const MAX_CANDIDATES := 12

## Tests dürfen das Strecken abkürzen.
static var blocks := BLOCKS


## Hauptschlüssel des Treffpunkts aus dem Geheimnis des kurzen Codes. Dauert rund eine Sekunde: im Hintergrund rufen.
static func stretch(secret: PackedByteArray) -> PackedByteArray:
	var unit := CONTEXT.to_utf8_buffer()
	unit.append_array(secret)
	var block := PackedByteArray()
	while block.size() < BLOCK_BYTES:
		block.append_array(unit)
	block.resize(BLOCK_BYTES)
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	for i in blocks:
		hc.update(block)
	hc.update(secret)
	return hc.finish()


## Alles, was aus dem Hauptschlüssel folgt: {topic, g_enc, g_mac, h_enc, h_mac, probe}.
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
	# Form: n = Kennung des Versuchs (32 Hex-Zeichen), c = Adressen ("ip:port").
	if not msg.get("n") is String or str(msg.n).length() != 32 or not str(msg.n).is_valid_hex_number():
		return {}
	if not msg.get("c") is Array or msg.c.size() > MAX_CANDIDATES:
		return {}
	for a in msg.c:
		if not a is String or parse_addr(a).is_empty():
			return {}
	return msg


## Für Dienste, die nur Text weiterreichen.
static func to_text(packet: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(packet)


static func from_text(text: String) -> PackedByteArray:
	if text.length() > MAX_TEXT * 2 or text.length() < 64:
		return PackedByteArray()
	for ch in text:
		if not "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=".contains(ch):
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
