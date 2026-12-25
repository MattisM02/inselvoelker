extends RefCounted
## Aufbau-Inhalt, Biome: Boden je Biom.
## Zwei Wege für den Einbau:
##   1. hoehe(...) und farbe(...) liefern Welle und Facettenfarbe an einem Punkt – damit färbt und formt
##      der Aufbau sein eigenes Gelände.
##   2. flicken(...) baut einen fertigen runden Geländeflicken (Low Poly, eine Normale je Fläche).
## Alles aus einem Startwert: gleiche Zahl, gleicher Boden.

const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")
const F = preload("res://scripts/aufbau/inhalt/biome/bi_farben.gd")

## Höhe der Wellen je Biom (Meter). Wiese und Korn bleiben flach (Bauland, Felder).
const WELLE := {"wiese": 0.14, "wald": 0.4, "fels": 1.0, "lehm": 1.15, "korn": 0.08, "heide": 0.18}
## Der Rand eines Flickens liegt knapp über null, damit er auf einer Grundfläche nicht flimmert.
const RAND_Y := 0.03

static var _noise := {}


static func _n(startwert: int, art: int, freq: float) -> FastNoiseLite:
	var key := "%d/%d" % [startwert, art]
	if not _noise.has(key):
		var n := FastNoiseLite.new()
		n.seed = startwert * 31 + art
		n.noise_type = FastNoiseLite.TYPE_CELLULAR if art == 2 else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = freq
		n.fractal_octaves = 2
		_noise[key] = n
	return _noise[key]


## Geländehöhe des Bioms an einem Punkt (ohne Randabfall), immer >= 0.
static func hoehe(biom: String, x: float, z: float, startwert := 1) -> float:
	var amp: float = WELLE.get(biom, 0.2)
	var a := _n(startwert, 0, 0.07).get_noise_2d(x, z) * 0.5 + 0.5
	match biom:
		"fels":
			# Stufen wie Felsbänke.
			var b := _n(startwert, 1, 0.16).get_noise_2d(x, z) * 0.5 + 0.5
			var h := a * 0.7 + b * 0.3
			return (snappedf(h, 0.2) * 0.75 + h * 0.25) * amp
		"lehm":
			# Runde Hügel: nur die Kuppen heben sich.
			var k := _n(startwert, 1, 0.11).get_noise_2d(x, z)
			return pow(maxf(0.0, k * 0.5 + 0.5), 1.6) * amp
	return a * amp


## Facettenfarbe des Bodens an einem Punkt.
static func farbe(biom: String, x: float, z: float, startwert := 1) -> Color:
	var p: Array = F.palette(biom)
	var a := _n(startwert, 3, 0.13).get_noise_2d(x, z)
	var fein := M.rausch(Vector3(x, 0, z), startwert)
	var c: Color = p[0]
	if a > 0.22:
		c = p[1]
	elif a < -0.24:
		c = p[2]
	match biom:
		"wiese":
			if fein > 0.93:
				c = p[3]
		"wald":
			# Nadelstreu in Flecken.
			if _n(startwert, 4, 0.2).get_noise_2d(x, z) > 0.34:
				c = p[3]
		"fels":
			# Platten: jede Zelle ein Grauton, dazwischen selten ein warmes Erzband.
			var zelle := _n(startwert, 2, 0.22).get_noise_2d(x, z)
			c = p[int(absf(zelle) * 9.0) % 3]
			if fein > 0.95:
				c = p[3]
		"lehm":
			# Brachliegend: trockene Erde mit deutlichen dunklen Rissen an den Zellgrenzen.
			if absf(_n(startwert, 2, 0.3).get_noise_2d(x, z)) < 0.1:
				c = p[3]
		"korn":
			# Furchen in Reihen.
			var reihe := int(floor((x * 0.42 + z * 0.91) / 0.9))
			c = p[0] if posmod(reihe, 3) != 0 else p[3]
			if a > 0.3:
				c = p[1]
		"heide":
			# Schafwiese wie die Wiese: nur vereinzelte helle Grasbüschel.
			if fein > 0.93:
				c = p[3]
	return M.heller(c, (fein - 0.5) * 0.06)


static func _punkt(biom: String, i: int, j: int, schritt: float, radius: float, startwert: int) -> Vector3:
	var x := (i + 0.5 * (j & 1)) * schritt
	var z := j * schritt * 0.866
	var jit := Vector3(i, j, startwert)
	x += (M.rausch(jit, 1) - 0.5) * schritt * 0.5
	z += (M.rausch(jit, 2) - 0.5) * schritt * 0.5
	var r := sqrt(x * x + z * z)
	# Unruhiger Umriss, damit kein Zirkelkreis entsteht.
	var rand := radius * (0.93 + 0.07 * sin(atan2(z, x) * 5.0 + startwert) * cos(atan2(z, x) * 3.0 - startwert * 0.7))
	if r > rand:
		x *= rand / r
		z *= rand / r
		r = rand
	var abfall := smoothstep(rand, rand * 0.72, r)
	return Vector3(x, RAND_Y + hoehe(biom, x, z, startwert) * abfall, z)


## Fertiger runder Geländeflicken um den Ursprung.
static func flicken(biom: String, radius := 11.0, startwert := 1, schritt := 1.0) -> ArrayMesh:
	var st := M.begin()
	var n := int(ceil(radius / schritt)) + 2
	var m := int(ceil(radius / (schritt * 0.866))) + 2
	for j in range(-m, m):
		for i in range(-n, n):
			var a: Vector3
			var b: Vector3
			var c: Vector3
			for t in 2:
				if (j & 1) == 0:
					if t == 0:
						a = _punkt(biom, i, j, schritt, radius, startwert)
						b = _punkt(biom, i + 1, j, schritt, radius, startwert)
						c = _punkt(biom, i, j + 1, schritt, radius, startwert)
					else:
						a = _punkt(biom, i + 1, j, schritt, radius, startwert)
						b = _punkt(biom, i + 1, j + 1, schritt, radius, startwert)
						c = _punkt(biom, i, j + 1, schritt, radius, startwert)
				else:
					if t == 0:
						a = _punkt(biom, i, j, schritt, radius, startwert)
						b = _punkt(biom, i + 1, j, schritt, radius, startwert)
						c = _punkt(biom, i + 1, j + 1, schritt, radius, startwert)
					else:
						a = _punkt(biom, i, j, schritt, radius, startwert)
						b = _punkt(biom, i + 1, j + 1, schritt, radius, startwert)
						c = _punkt(biom, i, j + 1, schritt, radius, startwert)
				var flaeche := (b - a).cross(c - a).length() * 0.5
				if flaeche < schritt * schritt * 0.02:
					continue
				var mitte := (a + b + c) / 3.0
				M.tri_oben(st, a, b, c, farbe(biom, mitte.x, mitte.z, startwert))
	return M.end(st)


## Höhe auf einem Flicken (mit Randabfall), passend zu flicken(...): hier stehen die Props.
static func hoehe_im_flicken(biom: String, x: float, z: float, radius := 11.0, startwert := 1) -> float:
	var r := sqrt(x * x + z * z)
	return RAND_Y + hoehe(biom, x, z, startwert) * smoothstep(radius * 0.93, radius * 0.93 * 0.72, r)
