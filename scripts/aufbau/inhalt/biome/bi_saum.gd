extends Node3D
## Aufbau-Inhalt, Biome: natürlicher Saum zwischen zwei Biomen.
## Statt einer harten Kante greifen die Bodendecker beider Seiten ineinander: Farn und Jungbäume laufen aus dem
## Wald in die Wiese aus, Geröll rollt vom Fels ins Gras, am Kornfeld steht ein Feldrain. Reine Optik, nur Deko
## der Bibliothek (keine Rohstoffquellen), je Art und Variante ein MultiMesh.
##
## Fertiger Streifen entlang einer Linie (Seite a liegt links der Laufrichtung, b rechts):
##   add_child(BiSaum.neu("wald", "wiese", PackedVector3Array([von, knick, nach]), 3.0, 7))
## Wer selbst streut (eigenes Gelände, eigene MultiMeshes), fragt je Punkt nur die Auswahl ab:
##   var w := BiSaum.wahl("wald", "wiese", t, rng)    # t: -1 tief in a … 0 Kante … +1 tief in b
##   if not w.is_empty(): BiProps.mesh(w[0], 0, w[1]) mit Größe w[2] setzen

const P = preload("res://scripts/aufbau/inhalt/biome/bi_props.gd")

## Was ein Biom an seinen Rand schickt: [Art, Variante, Gewicht, Größe von, Größe bis]. Nur Kleines, das auch
## jenseits der Kante glaubhaft steht; in fremdes Land hinein werden die Teile kleiner.
const RAND := {
	"wiese": [["gras", 0, 4, 0.9, 1.2], ["gras", 2, 2, 0.9, 1.2], ["gras", 5, 2, 0.9, 1.2], ["gras", 4, 2, 0.9, 1.1],
		["blume", 0, 2, 0.9, 1.1], ["blume", 1, 2, 0.9, 1.1], ["blume", 6, 1, 0.9, 1.1], ["blumeninsel", 0, 1, 0.7, 0.9]],
	"wald": [["farn", 0, 4, 0.8, 1.2], ["farn", 3, 3, 0.9, 1.2], ["farn", 1, 2, 0.9, 1.1], ["jungbaum", 0, 2, 0.8, 1.2],
		["jungbaum", 1, 2, 0.8, 1.2], ["jungbaum", 2, 1, 0.8, 1.1], ["busch", 0, 1, 0.7, 1.0], ["busch", 6, 1, 0.7, 0.95],
		["moos", 0, 2, 0.8, 1.2], ["wurzel", 0, 1, 0.8, 1.0], ["stumpf", 1, 1, 0.9, 1.1], ["pilz", 0, 1, 0.9, 1.1]],
	"fels": [["stein", 6, 4, 0.9, 1.5], ["stein", 0, 3, 0.8, 1.5], ["stein", 2, 2, 0.8, 1.3], ["stein", 7, 1, 0.8, 1.2],
		["geroell", 0, 2, 0.7, 1.1], ["geroell", 1, 1, 0.6, 0.9], ["moos", 1, 1, 0.8, 1.1], ["gras", 1, 2, 0.8, 1.0]],
	"lehm": [["scholle", 0, 4, 0.8, 1.3], ["scholle", 1, 3, 0.8, 1.3], ["stein", 0, 2, 0.5, 0.8], ["gras", 1, 2, 0.8, 1.0],
		["busch", 4, 1, 0.7, 1.0]],
	"korn": [["rain", 0, 4, 0.9, 1.15], ["rain", 2, 1, 0.9, 1.1], ["rain", 1, 1, 0.8, 1.0], ["gras", 1, 3, 0.9, 1.2],
		["gras", 6, 3, 0.9, 1.2], ["blume", 4, 2, 0.9, 1.1]],
	"heide": [["heidekraut", 0, 3, 0.8, 1.1], ["heidekraut", 3, 3, 0.8, 1.1], ["heidekraut", 1, 2, 0.9, 1.1],
		["heidekraut", 4, 1, 0.8, 1.0], ["busch", 7, 1, 0.7, 1.0], ["gras", 0, 3, 0.9, 1.2], ["gras", 5, 2, 0.9, 1.2],
		["stein", 5, 1, 0.8, 1.1]],
}

## Halbe Breite des Streifens in Metern und Teile je laufendem Meter.
var breite := 3.0
var dichte := 2.2


## Wählt für einen Punkt quer zur Kante ein Teil oder nichts. t: -1 tief in a, 0 auf der Kante, +1 tief in b.
## Auf der eigenen Seite kommt ein Biom häufiger zu Wort, jenseits der Kante dünnt es rasch aus; ganz außen
## bleibt der Streifen leer, damit er nahtlos in die gewöhnliche Streuung des Bioms übergeht.
## Rückgabe: [Art, Variante, Größe] oder [].
static func wahl(a: String, b: String, t: float, rng: RandomNumberGenerator) -> Array:
	t = clampf(t, -1.0, 1.0)
	# Wie weit a nach b hinüberreicht (und umgekehrt): an der Kante je zur Hälfte, außen fast nur das eigene.
	var anteil_b := smoothstep(-0.75, 0.75, t)
	var biom := b if rng.randf() < anteil_b else a
	# Fremd auf der anderen Seite: je tiefer, desto seltener.
	var fremd := (biom == a and t > 0.0) or (biom == b and t < 0.0)
	var tief := absf(t)
	var bleibt := (1.0 - tief) if fremd else (1.0 - tief * tief * 0.85)
	if rng.randf() > bleibt:
		return []
	var liste: Array = RAND.get(biom, [])
	if liste.is_empty():
		return []
	var summe := 0.0
	for e: Array in liste:
		summe += float(e[2])
	var wurf := rng.randf() * summe
	for e: Array in liste:
		wurf -= float(e[2])
		if wurf <= 0.0:
			var g := rng.randf_range(e[3], e[4])
			if fremd:
				g *= lerpf(1.0, 0.7, tief)
			return [e[0], e[1], g]
	return []


## Streut entlang einer Linie. Rückgabe: Dictionary "art/variante" -> Array von Transform3D.
## hoehe: optional Callable(x, z) -> y für eigenes Gelände.
static func streu(a: String, b: String, linie: PackedVector3Array, breite_ := 3.0, startwert := 1, dichte_ := 2.2, hoehe := Callable()) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = startwert * 6151 + hash(a + ">" + b)
	var aus := {}
	for i in linie.size() - 1:
		var von := linie[i]
		var nach := linie[i + 1]
		var laenge := von.distance_to(nach)
		if laenge < 0.01:
			continue
		var laengs := (nach - von) / laenge
		# b liegt rechts der Laufrichtung.
		var quer := Vector3(-laengs.z, 0, laengs.x)
		for k in int(round(laenge * dichte_ * 2.0)):
			var t := rng.randf_range(-1.0, 1.0)
			var s := rng.randf()
			var w := wahl(a, b, t, rng)
			var yaw := rng.randf() * TAU
			if w.is_empty():
				continue
			var p := von + laengs * (s * laenge) + quer * (t * breite_)
			p.y = float(hoehe.call(p.x, p.z)) if hoehe.is_valid() else lerpf(von.y, nach.y, s)
			# Streifen-Props (Feldrain, Schilfsaum) legen sich längs der Kante.
			if w[0] == "rain" and int(w[1]) == 0:
				yaw = atan2(-laengs.z, laengs.x) + rng.randf_range(-0.3, 0.3)
			var key := "%s/%d" % [w[0], w[1]]
			if not aus.has(key):
				aus[key] = []
			aus[key].append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)).scaled(Vector3.ONE * float(w[2])), p))
	return aus


## Fertiger Saum als Knoten: je Art und Variante ein MultiMesh ohne Schattenwurf.
static func neu(a: String, b: String, linie: PackedVector3Array, breite_ := 3.0, startwert := 1, dichte_ := 2.2, hoehe := Callable()) -> Node3D:
	var saum = load("res://scripts/aufbau/inhalt/biome/bi_saum.gd").new()
	saum.name = StringName("Saum_%s_%s" % [a, b])
	saum.breite = breite_
	saum.dichte = dichte_
	var listen := streu(a, b, linie, breite_, startwert, dichte_, hoehe)
	for key in listen:
		var teile: PackedStringArray = str(key).split("/")
		var liste: Array = listen[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = P.mesh(teile[0], P.VOLL, int(teile[1]))
		mm.instance_count = liste.size()
		for i in liste.size():
			mm.set_instance_transform(i, liste[i])
		var mi := MultiMeshInstance3D.new()
		mi.name = StringName("Saum_%s_%s" % [teile[0], teile[1]])
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		saum.add_child(mi)
	return saum
