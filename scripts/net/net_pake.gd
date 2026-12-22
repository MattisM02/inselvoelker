extends RefCounted
## Schlüsselaustausch mit Passwort (CPace über X25519, nach draft-irtf-cfrg-cpace): Aus dem kurzen
## Einladungscode wird ein Punkt auf der Kurve (Elligator 2), beide Seiten schicken je einen Wert und
## kommen nur dann auf denselben Schlüssel, wenn beide denselben Code benutzt haben.
## Wer mithört, lernt nichts über den Code; wer den Code raten will, hat je Versuch genau einen Tipp und
## muss dafür mit dem Host reden (Sperre nach Fehlversuchen). Darum reicht ein Code aus 6 Zeichen.
## Die Kurvenrechnung ist TweetNaCl nachgebaut (16 Glieder zu 16 Bit, Montgomery-Leiter) und läuft in
## GDScript: rund 50–150 ms je Austausch. Siehe docs/online.md, „Sicherheit im Einzelnen“.

const CONTEXT := "inselvoelker-cpace-v1"
const POINT_BYTES := 32

var secret := PackedByteArray()
var public := PackedByteArray()
var sid := PackedByteArray()


## Neue Seite des Austauschs: Code (normalisiert) und Sitzungskennung (beide Seiten gleich).
func _init(code: String, p_sid: PackedByteArray) -> void:
	sid = p_sid.duplicate()
	secret = Crypto.new().generate_random_bytes(32)
	public = scalarmult(secret, generator(code, p_sid))


## Gemeinsamer Schlüssel aus dem Wert der Gegenseite; leer, wenn der Wert ungültig ist.
## guest_side: Reihenfolge der Werte in der Abschrift (Gast zuerst), damit beide dasselbe hashen.
func shared(other: PackedByteArray, guest_side: bool) -> PackedByteArray:
	if other.size() != POINT_BYTES:
		return PackedByteArray()
	var k := scalarmult(secret, other)
	if k == PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]):
		return PackedByteArray()
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(("%s-isk" % CONTEXT).to_utf8_buffer())  # i18n: aus
	hc.update(sid)
	hc.update(k)
	hc.update(public if guest_side else other)
	hc.update(other if guest_side else public)
	return hc.finish()


## Punkt aus Code und Sitzungskennung (Elligator 2 auf Curve25519, nur u-Koordinate).
static func generator(code: String, sid: PackedByteArray) -> PackedByteArray:
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(CONTEXT.to_utf8_buffer())
	hc.update(code.to_utf8_buffer())
	hc.update(PackedByteArray([0]))
	hc.update(sid)
	var h := hc.finish()
	var r := _unpack(h)
	# u = 2 r² ; x1 = -A / (1 + u) ; g(x1) Quadrat? sonst x = -x1 - A
	var a := _fe_small(486662)
	var u := _mul(_fe_small(2), _mul(r, r))
	var den := _add(_fe_small(1), u)
	if _pack(den) == _pack(_fe_small(0)):
		den = _fe_small(1)
	var x1 := _sub(_fe_small(0), _mul(a, _inv(den)))
	var gx := _add(_mul(_mul(x1, x1), _add(x1, a)), x1)
	var x := x1 if _is_square(gx) else _sub(_sub(_fe_small(0), x1), a)
	return _pack(x)


# --- Feldrechnung mod 2^255 - 19 (TweetNaCl) -------------------------------------------

static func _fe_small(v: int) -> PackedInt64Array:
	var o := PackedInt64Array()
	o.resize(16)
	o[0] = v & 0xffff
	o[1] = v >> 16
	return o


static func _car(o: PackedInt64Array) -> void:
	for i in 16:
		var c := o[i] >> 16
		o[i] -= c << 16
		if i < 15:
			o[i + 1] += c
		else:
			o[0] += 38 * c


static func _add(a: PackedInt64Array, b: PackedInt64Array) -> PackedInt64Array:
	var o := PackedInt64Array()
	o.resize(16)
	for i in 16:
		o[i] = a[i] + b[i]
	return o


static func _sub(a: PackedInt64Array, b: PackedInt64Array) -> PackedInt64Array:
	var o := PackedInt64Array()
	o.resize(16)
	for i in 16:
		o[i] = a[i] - b[i]
	return o


static func _mul(a: PackedInt64Array, b: PackedInt64Array) -> PackedInt64Array:
	var t := PackedInt64Array()
	t.resize(31)
	for i in 16:
		var ai := a[i]
		for j in 16:
			t[i + j] += ai * b[j]
	for i in 15:
		t[i] += 38 * t[i + 16]
	t.resize(16)
	_car(t)
	_car(t)
	return t


static func _inv(i: PackedInt64Array) -> PackedInt64Array:
	var c := i.duplicate()
	for a in range(253, -1, -1):
		c = _mul(c, c)
		if a != 2 and a != 4:
			c = _mul(c, i)
	return c


## v^((p-1)/2) ist 0 oder 1 (p-1)/2 = 2^254 - 10.
static func _is_square(v: PackedInt64Array) -> bool:
	var c := v.duplicate()
	# Bits 253 … 4 sind 1, Bits 3 … 0 sind 0110.
	for b in range(252, -1, -1):
		c = _mul(c, c)
		if b >= 4 or b == 2 or b == 1:
			c = _mul(c, v)
	var p := _pack(c)
	var one := _pack(_fe_small(1))
	return p == one or p == _pack(_fe_small(0))


static func _unpack(n: PackedByteArray) -> PackedInt64Array:
	var o := PackedInt64Array()
	o.resize(16)
	for i in 16:
		o[i] = n[2 * i] + (n[2 * i + 1] << 8)
	o[15] &= 0x7fff
	return o


static func _pack(n: PackedInt64Array) -> PackedByteArray:
	var t := n.duplicate()
	_car(t)
	_car(t)
	_car(t)
	var m := PackedInt64Array()
	m.resize(16)
	for _j in 2:
		m[0] = t[0] - 0xffed
		for i in range(1, 15):
			m[i] = t[i] - 0xffff - ((m[i - 1] >> 16) & 1)
			m[i - 1] &= 0xffff
		m[15] = t[15] - 0x7fff - ((m[14] >> 16) & 1)
		var b := (m[15] >> 16) & 1
		m[14] &= 0xffff
		if b == 0:
			t = m.duplicate()
	var o := PackedByteArray()
	o.resize(32)
	for i in 16:
		o[2 * i] = t[i] & 0xff
		o[2 * i + 1] = (t[i] >> 8) & 0xff
	return o


## X25519 (RFC 7748): Skalar (32 Bytes, wird geklemmt) mal Punkt (u-Koordinate, 32 Bytes).
static func scalarmult(n: PackedByteArray, p: PackedByteArray) -> PackedByteArray:
	var z := n.duplicate()
	z[31] = (n[31] & 127) | 64
	z[0] &= 248
	var x := _unpack(p)
	var a := _fe_small(1)
	var b := x.duplicate()
	var c := _fe_small(0)
	var d := _fe_small(1)
	var k121665 := _fe_small(121665)
	for i in range(254, -1, -1):
		var r := (z[i >> 3] >> (i & 7)) & 1
		if r == 1:
			var s := a
			a = b
			b = s
			s = c
			c = d
			d = s
		var e := _add(a, c)
		a = _sub(a, c)
		c = _add(b, d)
		b = _sub(b, d)
		d = _mul(e, e)
		var f := _mul(a, a)
		a = _mul(c, a)
		c = _mul(b, e)
		e = _add(a, c)
		a = _sub(a, c)
		b = _mul(a, a)
		c = _sub(d, f)
		a = _mul(c, k121665)
		a = _add(a, d)
		c = _mul(c, a)
		a = _mul(d, f)
		d = _mul(b, x)
		b = _mul(e, e)
		if r == 1:
			var s := a
			a = b
			b = s
			s = c
			c = d
			d = s
	return _pack(_mul(a, _inv(c)))
