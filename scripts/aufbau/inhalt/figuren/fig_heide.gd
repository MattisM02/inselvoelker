extends Node
## Leben auf der Heide: eine Schafherde, die von selbst grast, wandert, kaut und ruht, und ein paar Vögel, die
## picken, auffliegen, kreisen und wieder landen. Braucht eine Schar (fig_schar.gd), die die Tiere zeichnet.
##
##   var heide := FigHeide.new()
##   heide.schar = schar
##   add_child(heide)
##   heide.herde(Vector3(10, 0, 4), 6.0, 7)
##   heide.voegel(Vector3(10, 0, 4), 9.0, 5)

const T = preload("res://scripts/aufbau/inhalt/figuren/fig_tiere.gd")
const FigSchar = preload("res://scripts/aufbau/inhalt/figuren/fig_schar.gd")

var schar: FigSchar
var keim := 7:
	set(value):
		keim = value
		_rng.seed = value

var _rng := RandomNumberGenerator.new()
var _schafe: Array = []
var _voegel: Array = []


func _init() -> void:
	_rng.seed = keim


## Herde um mitte im Umkreis radius. Etwa jedes dritte Tier ist ein Lamm.
func herde(mitte: Vector3, radius: float, anzahl: int) -> Array:
	var ids: Array = []
	for i in anzahl:
		var lamm := i % 3 == 2
		var id := schar.schaf(0.58 if lamm else 1.0)
		schar.setze(id, _platz(mitte, radius, id), _rng.randf() * TAU)
		_schafe.append({"id": id, "mitte": mitte, "radius": radius, "lamm": lamm, "bis": _rng.randf_range(0.0, 4.0), "tut": ""})
		ids.append(id)
	return ids


## Vögel, die um mitte am Boden picken und in der Höhe hoehe kreisen.
func voegel(mitte: Vector3, radius: float, anzahl: int, hoehe := 5.0) -> Array:
	var ids: Array = []
	for i in anzahl:
		var id := schar.vogel()
		var ort := _punkt(mitte, radius * 0.6)
		schar.setze(id, ort, _rng.randf() * TAU)
		schar.frei(id)
		_voegel.append({
			"id": id, "mitte": mitte, "radius": radius, "hoehe": hoehe * _rng.randf_range(0.8, 1.25),
			"bis": _rng.randf_range(1.0, 7.0), "tut": "boden", "von": ort, "nach": ort, "t": 0.0, "dauer": 1.0,
			"winkel": _rng.randf() * TAU, "richtung": 1.0 if i % 2 == 0 else -1.0, "kreis": radius * _rng.randf_range(0.55, 1.0),
		})
		ids.append(id)
	return ids


## Etwas kommt den Tieren zu nah: Schafe im Umkreis laufen ein Stück weg, Vögel fliegen auf.
func scheuche(ort: Vector3, umkreis := 3.0) -> void:
	for s in _schafe:
		var weg: Vector3 = schar.ort(s.id) - ort
		weg.y = 0.0
		if weg.length() < umkreis:
			var ziel: Vector3 = schar.ort(s.id) + weg.normalized() * _rng.randf_range(3.0, 5.0)
			schar.gehe(s.id, ziel, 3.4, T.S_RENNEN)
			s.tut = "weg"
			s.bis = 30.0
	for v in _voegel:
		if v.tut == "boden" and schar.ort(v.id).distance_to(ort) < umkreis * 1.5:
			_auf(v)


## Nimmt alle Tiere wieder aus der Schar.
func raeume() -> void:
	for e in _schafe + _voegel:
		if schar.gibt(e.id):
			schar.entferne(e.id)
	_schafe.clear()
	_voegel.clear()


func _punkt(mitte: Vector3, radius: float) -> Vector3:
	var w := _rng.randf() * TAU
	var r := radius * sqrt(_rng.randf())
	return mitte + Vector3(cos(w) * r, 0, sin(w) * r)


## Ein Punkt im Umkreis, an dem kein anderes Schaf steht (damit die Herde nicht ineinander läuft).
func _platz(mitte: Vector3, radius: float, selbst: int) -> Vector3:
	var bester := mitte
	var weit := -1.0
	for versuch in 8:
		var p := _punkt(mitte, radius)
		var nah := INF
		for s in _schafe:
			if s.id != selbst:
				nah = minf(nah, (schar.ort(s.id) as Vector3).distance_to(p))
		if nah > weit:
			weit = nah
			bester = p
		if nah > 1.5:
			break
	return bester


func _boden(p: Vector3) -> Vector3:
	if schar.boden.is_valid():
		p.y = schar.boden.call(p.x, p.z)
	return p


func _process(delta: float) -> void:
	if schar == null:
		return
	for s in _schafe:
		_schaf(s, delta)
	for v in _voegel:
		_vogel(v, delta)


func _schaf(s: Dictionary, delta: float) -> void:
	if schar.unterwegs(s.id):
		return
	s.bis -= delta
	if s.bis > 0.0 and s.tut != "weg":
		return
	var wurf := _rng.randf()
	if s.tut == "weg" or wurf < 0.2:
		# Ein paar Schritte weiter; Lämmer hüpfen gern.
		var ziel := _platz(s.mitte, s.radius, s.id)
		var nah: Vector3 = schar.ort(s.id).lerp(ziel, _rng.randf_range(0.4, 0.8))
		if s.lamm and _rng.randf() < 0.45:
			schar.gehe(s.id, nah, 1.9, T.S_HUEPFEN)
		else:
			schar.gehe(s.id, nah, _rng.randf_range(0.55, 0.8))
		s.tut = "geht"
		s.bis = 0.0
	elif wurf < 0.68:
		schar.spiele(s.id, T.S_GRASEN, _rng.randf_range(0.85, 1.2))
		s.tut = "grast"
		s.bis = _rng.randf_range(6.0, 14.0)
	elif wurf < 0.82:
		schar.spiele(s.id, T.S_KAUEN)
		s.tut = "kaut"
		s.bis = _rng.randf_range(3.5, 7.0)
	elif wurf < 0.92:
		schar.ruhe(s.id)
		s.tut = "steht"
		s.bis = _rng.randf_range(3.0, 6.0)
	else:
		schar.spiele(s.id, T.S_LIEGEN)
		s.tut = "liegt"
		s.bis = _rng.randf_range(9.0, 18.0)


func _auf(v: Dictionary) -> void:
	v.tut = "steigt"
	v.von = schar.ort(v.id)
	v.winkel = _rng.randf() * TAU
	v.nach = v.mitte + Vector3(cos(v.winkel) * v.kreis, v.hoehe, sin(v.winkel) * v.kreis)
	v.t = 0.0
	v.dauer = maxf(1.2, (v.von as Vector3).distance_to(v.nach) / 4.2)
	schar.spiele(v.id, T.V_FLIEGEN, 1.15)


func _vogel(v: Dictionary, delta: float) -> void:
	var id: int = v.id
	match v.tut:
		"boden":
			if schar.unterwegs(id):
				return
			v.bis -= delta
			if v.bis > 0.0:
				return
			var wurf := _rng.randf()
			if wurf < 0.28:
				_auf(v)
			elif wurf < 0.55:
				var ziel := _boden(schar.ort(id) + Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6)))
				schar.gehe(id, ziel, 0.55, T.V_HUEPFEN)
				v.bis = 0.3
			else:
				schar.spiele(id, T.V_PICKEN if wurf < 0.85 else T.V_SITZEN)
				v.bis = _rng.randf_range(1.5, 4.5)
		"steigt", "sinkt":
			v.t += delta / float(v.dauer)
			var k := smoothstep(0.0, 1.0, minf(1.0, v.t))
			var a: Vector3 = v.von
			var b: Vector3 = v.nach
			var p := a.lerp(b, k)
			# Bogen: erst hoch, dann hinüber (beim Sinken umgekehrt).
			var bogen := sin(minf(1.0, v.t) * PI) * 0.35 * absf(b.y - a.y)
			p.y += bogen if v.tut == "steigt" else -bogen * 0.4
			var richtung := b - a
			schar.setze(id, p)
			schar.blick(id, atan2(richtung.x, richtung.z))
			if v.t >= 1.0:
				if v.tut == "steigt":
					v.tut = "kreist"
					v.bis = _rng.randf_range(5.0, 12.0)
					v.t = 0.0
				else:
					v.tut = "boden"
					v.bis = _rng.randf_range(2.0, 6.0)
					schar.setze(id, _boden(b))
					schar.spiele(id, T.V_SITZEN)
		"kreist":
			v.bis -= delta
			v.t += delta
			var tempo: float = 3.6 / float(v.kreis)
			v.winkel += tempo * delta * float(v.richtung)
			var p2: Vector3 = v.mitte + Vector3(cos(v.winkel) * v.kreis, v.hoehe + 0.4 * sin(v.t * 0.7), sin(v.winkel) * v.kreis)
			schar.setze(id, p2)
			schar.blick(id, atan2(-sin(v.winkel) * v.richtung, cos(v.winkel) * v.richtung))
			# Ein paar Schläge, dann gleiten.
			var gleitet := fmod(v.t, 3.2) > 1.5
			var soll := T.V_GLEITEN if gleitet else T.V_FLIEGEN
			if schar.taetigkeit(id) != soll:
				schar.spiele(id, soll)
			if v.bis <= 0.0:
				v.tut = "sinkt"
				v.von = p2
				v.nach = _boden(_punkt(v.mitte, v.radius * 0.6))
				v.t = 0.0
				v.dauer = maxf(1.4, (v.von as Vector3).distance_to(v.nach) / 3.6)
				schar.spiele(id, T.V_GLEITEN)
