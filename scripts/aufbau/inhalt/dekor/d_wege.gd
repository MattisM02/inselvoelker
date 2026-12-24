extends RefCounted
## Aufbau-Inhalt, Dekor: Wege und Plätze. Jeder Weg ist eine Kachel von 4 × 4 Einheiten, Anschluss in der Mitte
## der Kanten. Grundstellung der Formen (Drehung um Y in Vierteln, siehe dekor.gd, weg_kachel):
##   gerade −X/+X · kurve −X/+Z · abzweig −X/+X/+Z · kreuzung alle vier · ende nur −X
## Dazu Marktpflaster (Kachel, Mitte mit Volkssymbol), Graben (trocken, entlang Z) und Brücke (6 lang, entlang X).

const K = preload("res://scripts/aufbau/inhalt/dekor/d_kit.gd")

const KACHEL := 4.0
const ARME := {
	"gerade": [Vector2(-1, 0), Vector2(1, 0)],
	"abzweig": [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)],
	"kreuzung": [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, -1)],
	"ende": [Vector2(-1, 0)],
}


static func breite(art: String) -> float:
	return 1.3 if art == "pfad" else 1.7


## art: "pfad" (Trampelpfad) oder "pflaster"; form: gerade, kurve, abzweig, kreuzung, ende.
static func weg(b: K, art: String, form: String) -> void:
	b.saat(art + form)
	var br := breite(art)
	if form == "kurve":
		# Viertelkreis um die Ecke (−2, +2): von der Kante −X zur Kante +Z. Die beiden Randreihen stehen gerade
		# und schließen bündig mit der Kante ab, die Reihen dazwischen überlappen.
		var n := 6
		var lang := PI / (n - 1.0)
		for k in n:
			var w := k / (n - 1.0) * PI * 0.5
			var d := Vector2(cos(w), sin(w))
			var pos := Vector2(-2.0 + 2.0 * sin(w), 2.0 - 2.0 * cos(w))
			if k == 0:
				pos += d * lang * 0.5
			elif k == n - 1:
				pos -= d * lang * 0.5
			_reihe(b, art, br, pos, d, lang, k, k > 0 and k < n - 1)
		return
	var halb := br * 0.5
	for d in ARME[form]:
		var n := 3
		var lang := (KACHEL * 0.5 - halb) / n
		for k in n:
			_reihe(b, art, br, (d as Vector2) * (halb + (k + 0.5) * lang), d, lang, k, false)
	_mitte(b, art, br, form)


## Eine Reihe quer zum Weg an der Stelle pos, Laufrichtung d, Tiefe lang.
static func _reihe(b: K, art: String, br: float, pos: Vector2, d: Vector2, lang: float, k: int, bogen: bool) -> void:
	b.auf(K.at(pos.x, 0, pos.y, Vector3(0, atan2(d.x, d.y), 0)))
	if art == "pfad":
		# Festgetretene Erde: überlappende Platten in wechselnder Höhe, am Rand Kiesel und Gras.
		var w := br * b.zufall(0.82, 1.0)
		b.kasten(Vector3(w, 0.04 + 0.012 * (k % 3), lang * (1.7 if bogen else 1.25)), b.zufall(-0.06, 0.06), 0.02, 0, b.ton(K.PFAD, 0.05))
		b.kasten(Vector3(w * 0.45, 0.06 + 0.01 * (k % 2), lang * 0.9), b.zufall(-0.12, 0.12), 0.03, 0, K.PFAD.lightened(0.1))
		if k % 2 == 0:
			b.stein(Vector3(0.16, 0.09, 0.13), br * 0.5 * (1.0 if k % 4 == 0 else -1.0), b.zufall(-0.2, 0.2), b.ton(K.FELS.lightened(0.2)), b.zufall(0.0, 1.5))
		else:
			b.gras(-br * 0.55 * (1.0 if k % 4 == 1 else -1.0), b.zufall(-0.2, 0.2), 0.24)
	else:
		# Kiesbett, darauf eine Reihe Pflastersteine im Verband.
		b.kasten(Vector3(br + 0.18, 0.04 + 0.006 * (k % 2), lang * (1.3 if bogen else 1.0)), 0, 0.02, 0, K.KIES.darkened(0.06))
		var n := 3 if k % 2 == 0 else 4
		for i in n:
			var sw := br / n
			b.stein(Vector3(sw * 0.88, b.zufall(0.08, 0.11), lang * (1.05 if bogen else 0.86)), -br * 0.5 + (i + 0.5) * sw, 0, b.ton(K.PFLASTER, 0.07), b.zufall(-0.04, 0.04))
	b.zu()


static func _mitte(b: K, art: String, br: float, form: String) -> void:
	if art == "pfad":
		if form == "ende":
			b.walze(br * 0.55, br * 0.55, 0.05, 0.1, 0.025, 0, K.PFAD, 8)
			b.walze(br * 0.3, br * 0.3, 0.07, 0.0, 0.035, 0.05, K.PFAD.lightened(0.1), 7)
		else:
			b.kasten(Vector3(br, 0.062, br), 0, 0.031, 0, K.PFAD)
			b.kasten(Vector3(br * 0.5, 0.075, br * 0.5), 0.05, 0.0375, 0, K.PFAD.lightened(0.1))
		return
	b.kasten(Vector3(br + 0.18, 0.05, br + 0.18), 0, 0.025, 0, K.KIES.darkened(0.06))
	for i in 3:
		for j in 3:
			var sw := br / 3.0
			b.stein(Vector3(sw * 0.88, b.zufall(0.08, 0.11), sw * 0.88), (i - 1) * sw + (0.0 if j != 1 else 0.0), (j - 1) * sw, b.ton(K.PFLASTER, 0.07), b.zufall(-0.05, 0.05))
	if form == "ende":
		# Randsteine schließen den Weg ab.
		for i in 3:
			b.stein(Vector3(0.3, 0.15, br / 3.0 * 0.9), br * 0.5 + 0.2, (i - 1) * br / 3.0, b.ton(K.PFLASTER.darkened(0.1), 0.05))


## Marktpflaster: Kachel 4 × 4 aus großen Platten im Verband.
static func marktpflaster(b: K) -> void:
	b.saat("marktpflaster")
	b.kasten(Vector3(KACHEL, 0.05, KACHEL), 0, 0.025, 0, K.KIES.darkened(0.06))
	for j in 5:
		var z := -1.6 + j * 0.8
		if j % 2 == 0:
			for i in 5:
				b.stein(Vector3(0.72, b.zufall(0.08, 0.1), 0.72), -1.6 + i * 0.8, z, b.ton(K.PFLASTER, 0.07))
		else:
			for i in 4:
				b.stein(Vector3(0.72, b.zufall(0.08, 0.1), 0.72), -1.2 + i * 0.8, z, b.ton(K.PFLASTER, 0.07))
			for sx in [-1.0, 1.0]:
				b.stein(Vector3(0.32, 0.09, 0.72), sx * 1.8, z, b.ton(K.PFLASTER.darkened(0.05), 0.05))


## Mitte des Marktplatzes: zwei Steinringe um eine Platte mit dem Symbol des Volks.
static func marktmitte(b: K) -> void:
	b.saat("marktmitte")
	b.kasten(Vector3(KACHEL, 0.05, KACHEL), 0, 0.025, 0, K.KIES.darkened(0.06))
	for ring in 2:
		var n := 14 if ring == 0 else 8
		var r := 1.55 if ring == 0 else 0.98
		for i in n:
			var w := TAU * i / n
			b.stein(Vector3(TAU * r / n * 0.86, b.zufall(0.08, 0.1), 0.46), cos(w) * r, sin(w) * r, b.ton(K.PFLASTER if ring == 0 else K.PFLASTER.darkened(0.1), 0.06), -w + PI * 0.5)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.stein(Vector3(0.62, 0.09, 0.62), sx * 1.65, sz * 1.65, b.ton(K.PFLASTER.darkened(0.06), 0.05))
	b.walze(0.66, 0.66, 0.11, 0, 0.055, 0, b.s.stein.lightened(0.08), 8)
	b.symbol(0, 0.13, 0, 0.72, b.s.akzent.lerp(b.s.stein, 0.25), true)


## Trockener Graben, 4 lang entlang Z: dunkle Sohle zwischen zwei Erdwällen mit Grasnarbe. Kein Wasser.
static func graben(b: K) -> void:
	b.saat("graben")
	b.kasten(Vector3(1.3, 0.04, KACHEL), 0, 0.02, 0, K.ERDE.darkened(0.48))
	for sx in [-1.0, 1.0]:
		# Böschung innen: unten dunkel, oben heller; außen der Wall mit Grasnarbe.
		b.kasten(Vector3(0.6, 0.2, KACHEL), sx * 0.86, 0.08, 0, K.ERDE.darkened(0.3), Vector3(0, 0, -sx * 0.5))
		b.kasten(Vector3(0.6, 0.24, KACHEL), sx * 1.22, 0.2, 0, K.ERDE.darkened(0.12), Vector3(0, 0, -sx * 0.5))
		b.kasten(Vector3(0.8, 0.26, KACHEL), sx * 1.66, 0.12, 0, K.WIESE.darkened(0.14), Vector3(0, 0, sx * 0.34))
		b.kasten(Vector3(0.34, 0.1, KACHEL), sx * 1.42, 0.35, 0, K.WIESE.darkened(0.08))
		for k in 3:
			b.gras(sx * b.zufall(1.35, 1.5), -1.4 + k * 1.4 + b.zufall(-0.3, 0.3), 0.3, K.WIESE.darkened(0.2))
	for k in 5:
		b.stein(Vector3(0.22, 0.12, 0.18), b.zufall(-0.45, 0.45), -1.7 + k * 0.85, b.ton(K.FELS, 0.1), b.zufall(0.0, 1.5), 0.03)
		b.gras(b.zufall(-0.5, 0.5), -1.3 + k * 0.8, 0.22, K.STROH.darkened(0.12))


## Kleine Bogenbrücke, 6 lang entlang X, Fahrbahn 2 breit: Steinlager, Bohlen, Geländer.
static func bruecke(b: K) -> void:
	b.saat("bruecke")
	var hoch := 0.8
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(1.0, 0.62, 2.3), sx * 2.3, 0.31, 0, b.s.stein.darkened(0.1))
		b.kasten(Vector3(0.5, 0.3, 2.5), sx * 2.85, 0.15, 0, b.s.stein.darkened(0.16))
		# Tragbalken unter den Bohlen.
		for sz in [-0.8, 0.8]:
			b.balken(Vector3(sx * 2.0, 0.5, sz), Vector3(0, hoch - 0.16, sz), 0.16, b.s.holz)
	var n := 9
	for k in n:
		var x := -3.0 + (k + 0.5) * 6.0 / n
		var y := hoch * cos(x / 3.0 * PI * 0.5)
		var steig := -hoch * PI / 6.0 * sin(x / 3.0 * PI * 0.5)
		b.kasten(Vector3(6.0 / n * 1.06, 0.1, 2.0), x, y + 0.02, 0, b.ton(b.s.planke, 0.06), Vector3(0, 0, atan(steig)))
	for sz in [-0.95, 0.95]:
		var davor := Vector3.ZERO
		for k in 5:
			var x := -2.4 + k * 1.2
			var y := hoch * cos(x / 3.0 * PI * 0.5)
			b.kasten(Vector3(0.12, 0.95, 0.12), x, y + 0.45, sz, b.s.holz)
			var kopf := Vector3(x, y + 0.86, sz)
			if k > 0:
				b.balken(davor, kopf, 0.09, K.HOLZ_HELL)
				b.balken(davor - Vector3(0, 0.4, 0), kopf - Vector3(0, 0.4, 0), 0.06, K.HOLZ_HELL.darkened(0.08))
			davor = kopf
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.18, 0.1, 0.18), sx * 2.4, hoch * cos(0.8 * PI * 0.5) + 0.97, sz, b.s.akzent)
