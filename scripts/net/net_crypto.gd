extends RefCounted
## Zweite Sicherung über der DTLS-Verbindung: Jede Nachricht wird mit Schlüsseln aus dem Einladungscode
## verschlüsselt (AES-256-CBC) und signiert (HMAC-SHA-256, Encrypt-then-MAC). Wer den Code nicht kennt,
## kann weder mitlesen noch Nachrichten fälschen oder wiederholen – auch nicht als Zwischenstation, die
## die DTLS-Verbindung selbst aufbaut (das Zertifikat des Hosts ist selbst signiert und wird nicht geprüft).
## Zähler je Richtung verhindern Wiederholen, Auslassen und Umsortieren.

const STRETCH_ROUNDS := 20000
const NONCE_BYTES := 16
const IV_BYTES := 16
const MAC_BYTES := 32
const CONTEXT := "inselvoelker-online-v1"


## Hauptschlüssel aus dem Geheimnis des Einladungscodes (gestreckt, damit Raten teuer ist).
static func master_key(secret: PackedByteArray) -> PackedByteArray:
	var h := CONTEXT.to_utf8_buffer()
	h.append_array(secret)
	for i in STRETCH_ROUNDS:
		var hc := HashingContext.new()
		hc.start(HashingContext.HASH_SHA256)
		hc.update(h)
		hc.update(secret)
		h = hc.finish()
	return h


static func nonce() -> PackedByteArray:
	return Crypto.new().generate_random_bytes(NONCE_BYTES)


## Eine Richtung der Sitzung: Schlüssel und Zähler.
class Channel:
	var enc: PackedByteArray
	var mac: PackedByteArray
	var seq := 0


## Verschlüsselte Sitzung zwischen Host und einem Gast. Beide Zufallswerte (Nonces) fließen in die
## Schlüssel ein: Eine aufgezeichnete Sitzung lässt sich nicht erneut abspielen.
class Session:
	var tx := Channel.new()
	var rx := Channel.new()
	var _crypto := Crypto.new()
	var _aes := AESContext.new()

	func _init(master: PackedByteArray, nonce_client: PackedByteArray, nonce_host: PackedByteArray, is_host: bool) -> void:
		var salt := nonce_client.duplicate()
		salt.append_array(nonce_host)
		var c2s := [_derive(master, "c2s-enc", salt), _derive(master, "c2s-mac", salt)]
		var s2c := [_derive(master, "s2c-enc", salt), _derive(master, "s2c-mac", salt)]
		var out: Array = s2c if is_host else c2s
		var inn: Array = c2s if is_host else s2c
		tx.enc = out[0]
		tx.mac = out[1]
		rx.enc = inn[0]
		rx.mac = inn[1]

	func _derive(master: PackedByteArray, label: String, salt: PackedByteArray) -> PackedByteArray:
		var msg := label.to_utf8_buffer()
		msg.append_array(salt)
		return _crypto.hmac_digest(HashingContext.HASH_SHA256, master, msg)

	## Klartext -> Paket: IV (16) | Geheimtext | MAC (32).
	func seal(plain: PackedByteArray) -> PackedByteArray:
		var pad := 16 - plain.size() % 16
		var padded := plain.duplicate()
		for i in pad:
			padded.append(pad)
		var iv := _crypto.generate_random_bytes(IV_BYTES)
		_aes.start(AESContext.MODE_CBC_ENCRYPT, tx.enc, iv)
		var ct := _aes.update(padded)
		_aes.finish()
		var packet := iv.duplicate()
		packet.append_array(ct)
		packet.append_array(_crypto.hmac_digest(HashingContext.HASH_SHA256, tx.mac, _mac_input(tx.seq, packet)))
		tx.seq += 1
		return packet

	## Paket -> {ok, data}. Ein falsches Paket (fremder Code, verändert, wiederholt) liefert ok = false;
	## die Verbindung ist dann zu trennen.
	func open(packet: PackedByteArray) -> Dictionary:
		var n := packet.size() - IV_BYTES - MAC_BYTES
		if n < 16 or n % 16 != 0:
			return {"ok": false, "data": PackedByteArray()}
		var body := packet.slice(0, packet.size() - MAC_BYTES)
		var want := _crypto.hmac_digest(HashingContext.HASH_SHA256, rx.mac, _mac_input(rx.seq, body))
		if not _crypto.constant_time_compare(want, packet.slice(packet.size() - MAC_BYTES)):
			return {"ok": false, "data": PackedByteArray()}
		_aes.start(AESContext.MODE_CBC_DECRYPT, rx.enc, packet.slice(0, IV_BYTES))
		var padded := _aes.update(packet.slice(IV_BYTES, IV_BYTES + n))
		_aes.finish()
		var pad := int(padded[-1]) if not padded.is_empty() else 0
		if pad < 1 or pad > 16 or pad > padded.size():
			return {"ok": false, "data": PackedByteArray()}
		rx.seq += 1
		return {"ok": true, "data": padded.slice(0, padded.size() - pad)}

	func _mac_input(seq: int, body: PackedByteArray) -> PackedByteArray:
		var m := PackedByteArray()
		m.resize(8)
		m.encode_s64(0, seq)
		m.append_array(body)
		return m
