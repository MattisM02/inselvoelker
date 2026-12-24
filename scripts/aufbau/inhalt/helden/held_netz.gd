extends RefCounted
## Meshes der vier Anführer. Gleiches Gerüst, gleiche Gelenke und gleiche Körperbausteine wie die Insulaner und
## Wächter der Figuren-Bibliothek (fig_netz.gd: _beine2, _rumpf, _arme2, _kopf2), darum laufen alle Tätigkeiten
## und die IK-Füße ohne Änderung. Je Volk ein Mesh, eine Schnittfarbe, Ursprung am Boden, Blick nach +Z.
## Der Held ist ein Anführer: edlere Tracht, Umhang mit dem großen Volkszeichen auf dem Rücken, Schulterschmuck,
## Zier über dem Kopf, Schild mit Volkszeichen und eine eigene Stabwaffe. Haare und Bart sind fest (Gruppe 0),
## sie hängen nicht vom Keim ab: Ein Held sieht immer gleich aus.
##
## Erkennungsmerkmal je Volk (der Test prüft, dass es im Mesh steckt):
##   bergvolk: Helm mit Kamm + Streithammer, handelsliga: Federhut + Münzstab, waldlaeufer: Geweih + Wimpelspeer,
##   seefahrerbund: Dreispitz + Ankerstandarte. Alle vier tragen ihr Volkszeichen groß auf Schild und Umhang.

const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")

const GOLD := Color("#d9b24f")
const WEISS := Color("#f0e8d4")
const PELZ := Color("#cdbfa6")
const MOOS := Color("#6f8a58")
const LAUB := Color("#8fa86a")
const ROST := Color("#9a5a3c")
const ELFEN := Color("#e2d3b0")

static var _cache := {}


static func _t(st: SurfaceTool, mesh: Mesh, xf: Transform3D, col: Color, gelenk := 0, maske := 0.0) -> void:
	FigNetz.teil(st, mesh, xf, col, gelenk, maske)


## Flaches Dreieck (Prisma), Spitze nach oben (+Y), Fläche in der XY-Ebene, Dicke in Z. Der Zylinder mit drei
## Segmenten der Figuren-Bibliothek wird von Godot zu vier Ecken aufgeweitet (ergäbe eine Raute): darum eigenes Mesh.
static func _dreieck(radius: float, dick: float) -> ArrayMesh:
	var key := "dreieck_%.3f_%.3f" % [radius, dick]
	if _cache.has(key):
		return _cache[key]
	var ecken := [Vector2(0, radius), Vector2(-radius * 0.866, -radius * 0.5), Vector2(radius * 0.866, -radius * 0.5)]
	var v := PackedVector3Array()
	for z in [dick * 0.5, -dick * 0.5]:
		for e in ecken:
			v.append(Vector3(e.x, e.y, z))
	var idx := PackedInt32Array([0, 2, 1, 3, 4, 5])
	for k in 3:
		var a := k
		var b := (k + 1) % 3
		idx.append_array(PackedInt32Array([a, b, b + 3, a, b + 3, a + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cache[key] = m
	return m


## Volkszeichen als flaches Stück; normale +Z (Brust), -Z (Rücken) oder +X (Schild). Die Spitze des Dreiecks
## zeigt nach oben. kipp dreht das Zeichen um die X-Achse (der Umhang hängt schräg, der Schildarm ist in den
## Kampfhaltungen etwa 85 Grad nach vorn gebeugt: SCHILD_KIPP gleicht das aus).
static func _zeichen(st: SurfaceTool, ort: Vector3, normale: Vector3, groesse: float, form: String, farbe: Color, gelenk: int, kipp := 0.0) -> void:
	var b := Basis.IDENTITY
	if normale.z < -0.5:
		b = Basis(Vector3.UP, PI)
	elif normale.x > 0.5:
		b = Basis(Vector3.UP, PI * 0.5)
	var drehung := Basis.from_euler(Vector3(kipp, 0, 0))
	if form == "triangle":
		_t(st, _dreieck(groesse * 0.62, 0.013), Transform3D(drehung * b, ort), farbe, gelenk)
		return
	# Zylinder (Achse Y) flach legen: Fläche nach +Z, -Z oder +X.
	var lage := Basis.from_euler(Vector3(PI * 0.5, 0, 0))
	if normale.z < -0.5:
		lage = Basis.from_euler(Vector3(-PI * 0.5, 0, 0))
	elif normale.x > 0.5:
		lage = Basis.from_euler(Vector3(0, 0, -PI * 0.5)) * Basis(Vector3.UP, PI * 0.5)
	var m: Mesh
	var extra := Basis.IDENTITY
	match form:
		"circle":
			m = FigNetz.cyl(groesse * 0.5, groesse * 0.5, 0.014, 10)
		"diamond":
			m = FigNetz.cyl(groesse * 0.55, groesse * 0.55, 0.014, 4)
			extra = Basis.IDENTITY.scaled(Vector3(0.75, 1.0, 1.0))
		_:
			m = FigNetz.cyl(groesse * 0.6, groesse * 0.6, 0.014, 4)
			extra = Basis(Vector3.UP, PI * 0.25)
	_t(st, m, Transform3D(drehung * lage * extra, ort), farbe, gelenk)


## Umhang: Schulterkragen, dann drei Bahnen in einer schrägen Ebene bis zur Wade (hinten weiter weg als an den
## Schultern), Faltenstreifen an den Seiten, Saum in Gold und das große Volkszeichen mittig auf dem Rücken.
## Hängt am Rumpf.
const KIPP := 0.14
const SCHILD_KIPP := 1.45


static func _umhang(st: SurfaceTool, col: Color, form: String, lang := 0.62, breit := 0.5, zeichen := WEISS) -> void:
	# Schulterkragen: von hinten über beide Schultern
	_t(st, FigNetz.cyl(0.19, 0.3, 0.1, 8), FigNetz._oval(0, 1.075, -0.03, 0.9), col.darkened(0.14), P.R)
	var teil_h := lang / 3.0
	for k in 3:
		var y := 1.05 - teil_h * (float(k) + 0.5)
		var z := -0.225 - KIPP * (1.05 - y)
		var f := col.darkened(0.06 * float(k))
		_t(st, FigNetz.box(breit - 0.03 * float(k), teil_h / cos(KIPP) + 0.004, 0.045), FigNetz.at(0, y, z, Vector3(KIPP, 0, 0)), f, P.R)
	# Faltenstreifen an den Seiten
	for side in [1.0, -1.0]:
		var ym := 1.05 - lang * 0.5
		_t(st, FigNetz.box(0.03, lang * 0.92, 0.03), FigNetz.at(side * breit * 0.38, ym, -0.225 - KIPP * (1.05 - ym) - 0.028, Vector3(KIPP, 0, 0)), col.darkened(0.22), P.R)
	var ys := 1.05 - lang
	_t(st, FigNetz.box(breit - 0.1, 0.035, 0.06), FigNetz.at(0, ys, -0.225 - KIPP * (1.05 - ys) - 0.005, Vector3(KIPP, 0, 0)), GOLD.darkened(0.15), P.R)
	_wappen_hinten(st, form, col, zeichen, 1.05 - lang * 0.5)


## Großes Volkszeichen auf dem Umhang: Rand, Grund, Zeichen (liegt auf der Außenseite der Bahnen).
static func _wappen_hinten(st: SurfaceTool, form: String, grund: Color, zeichen: Color, y: float) -> void:
	var z := -0.225 - KIPP * (1.05 - y) - 0.026
	var n := Vector3(0, 0, -1)
	_zeichen(st, Vector3(0, y, z), n, 0.38, form, grund.darkened(0.32), P.R, KIPP)
	_zeichen(st, Vector3(0, y, z - 0.008), n, 0.33, form, grund.lightened(0.06), P.R, KIPP)
	_zeichen(st, Vector3(0, y, z - 0.016), n, 0.22, form, zeichen, P.R, KIPP)


## Feste Haare (Gruppe 0): kurzer Schopf bis in den Nacken, unter Hut und Helm.
static func _haar(st: SurfaceTool, col: Color) -> void:
	_t(st, FigNetz.box(0.34, 0.22, 0.17), FigNetz.at(0, 1.34, -0.105), col, P.K, FigNetz.MASKE_HAAR)
	_t(st, FigNetz.box(0.32, 0.08, 0.3), FigNetz.at(0, 1.452, -0.01), col, P.K, FigNetz.MASKE_HAAR)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.box(0.05, 0.16, 0.1), FigNetz.at(side * 0.175, 1.33, 0.06), col, P.K, FigNetz.MASKE_HAAR)


## Fester Bart (Gruppe 0), zwei Stufen und Schnurrbart.
static func _bart(st: SurfaceTool, col: Color) -> void:
	_t(st, FigNetz.box(0.27, 0.1, 0.12), FigNetz.at(0, 1.215, 0.115), col, P.K, FigNetz.MASKE_HAAR)
	_t(st, FigNetz.cyl(0.0, 0.1, 0.14, 5), FigNetz.at(0, 1.115, 0.13, Vector3(PI, 0, 0), Vector3(1.2, 1.0, 0.8)), col, P.K, FigNetz.MASKE_HAAR)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.box(0.075, 0.03, 0.03), FigNetz.at(side * 0.04, 1.245, 0.19, Vector3(0, 0, side * -0.3)), col, P.K, FigNetz.MASKE_HAAR)


## Gemeinsamer Körper aus den neuen Bausteinen. t: hose, stiefel, umschlag, kittel, guertel, weite, aermel, stulpe.
static func _koerper(st: SurfaceTool, t: Dictionary) -> void:
	FigNetz._beine2(st, t.hose, t.stiefel, t.get("umschlag", Color(0, 0, 0, 0)))
	FigNetz._rumpf(st, t.hose, t.kittel, t.guertel, t.get("weite", 0.0))
	FigNetz._arme2(st, t.aermel, t.get("stulpe", Color(0, 0, 0, 0)))
	FigNetz._kopf2(st)


## Runder Schild am linken Unterarm: Rand, Tafel, Buckel, großes Volkszeichen außen. Mitte am Unterarm, +X.
static func _rundschild(st: SurfaceTool, col: Color, r: float, dick: float, rand: Color, buckel: Color, form: String, zeichen: Color) -> void:
	var hoch := Vector3(0, 0, PI * 0.5)
	var sx := P.SCHULTER + 0.085
	_t(st, FigNetz.cyl(r, r, dick, 10), FigNetz.at(sx, 0.69, 0, hoch), rand, P.UL)
	_t(st, FigNetz.cyl(r - 0.045, r - 0.045, dick - 0.004, 10), FigNetz.at(sx + dick * 0.35, 0.69, 0, hoch), col, P.UL)
	_zeichen(st, Vector3(sx + dick * 0.35 + (dick - 0.004) * 0.5 + 0.007, 0.69, 0), Vector3(1, 0, 0), r * 1.1, form, zeichen, P.UL, SCHILD_KIPP)
	_t(st, FigNetz.ball(0.06, 6, 2), FigNetz.at(sx + dick * 0.9, 0.69, 0), buckel, P.UL)


## Stab in der rechten Hand: Schaft nach +Z (wie der Speer des Wächters), Länge und Kopf je Volk.
static func _schaft(st: SurfaceTool, laenge: float, dicke: float, col: Color) -> Vector3:
	var h := Vector3(-P.SCHULTER, 0.56, 0)
	_t(st, FigNetz.cyl(dicke, dicke * 1.2, laenge, 6), FigNetz.at(h.x, h.y, 0.24, Vector3(PI * 0.5, 0, 0)), col, P.HR)
	return h


static func _fuss(h: Vector3, z: float, quer := Vector3(PI * 0.5, 0, 0)) -> Transform3D:
	return FigNetz.at(h.x, h.y, z, quer)


static func _beende(st: SurfaceTool, key: String) -> ArrayMesh:
	var mesh := FigNetz._end(st, AABB(Vector3(-2.2, -0.6, -2.2), Vector3(4.4, 3.8, 4.4)))
	_cache[key] = mesh
	return mesh


# --- Bergvolk: Schildwart ---------------------------------------------------------------

## Breiter Schildträger: Brustpanzer mit Dreieck, Stahlschultern, Armschienen, Pelzkragen, Helm mit Kamm und
## Wangenplatten, grauer Bart, großer Rundschild, Streithammer. Kurzer dicker Umhang.
static func bergvolk(col: Color) -> ArrayMesh:
	var key := "b_%s" % col.to_html(false)
	if _cache.has(key):
		return _cache[key]
	var st := FigNetz._begin()
	var stahl := FigNetz.STEEL
	var leder := FigNetz.LEATHER.darkened(0.12)
	_koerper(st, {
		"hose": Color("#4a3d33"), "stiefel": Color("#2f241b"), "umschlag": stahl.darkened(0.2),
		"kittel": leder, "guertel": leder.darkened(0.4), "weite": 0.1, "aermel": leder.lightened(0.05), "stulpe": stahl.darkened(0.15),
	})
	_umhang(st, col.darkened(0.1), "triangle", 0.5, 0.58, FigNetz.LEINEN)
	# Brustpanzer, Bauchplatte, Gürtelschnalle, Lederlaschen am Rock
	_t(st, FigNetz.cyl(0.25, 0.275, 0.21, 8), FigNetz._oval(0, 0.97, 0.005, 0.78), stahl, P.R)
	_t(st, FigNetz.cyl(0.275, 0.292, 0.04, 8), FigNetz._oval(0, 0.865, 0.005, 0.8), stahl.darkened(0.25), P.R)
	_t(st, FigNetz.cyl(0.236, 0.258, 0.1, 8), FigNetz._oval(0, 0.79, 0.005, 0.8), stahl.darkened(0.08), P.R)
	_zeichen(st, Vector3(0, 0.97, 0.226), Vector3(0, 0, 1), 0.2, "triangle", col, P.R)
	_zeichen(st, Vector3(0, 0.96, 0.232), Vector3(0, 0, 1), 0.11, "triangle", GOLD, P.R)
	_t(st, FigNetz.box(0.12, 0.09, 0.03), FigNetz.at(0, 0.73, 0.2), GOLD, P.R)
	for k in 3:
		_t(st, FigNetz.box(0.1, 0.26, 0.025), FigNetz.at((float(k) - 1.0) * 0.12, 0.52, 0.215, Vector3(-0.08, 0, 0)), leder.darkened(0.05 * float(k % 2)), P.R)
	# Schulterplatten und Pelzkragen
	for side in [1.0, -1.0]:
		var ober: int = P.OL if side > 0.0 else P.OR
		_t(st, FigNetz.cyl(0.13, 0.17, 0.12, 7), FigNetz.at(side * P.SCHULTER, 1.04, 0), stahl, ober)
		_t(st, FigNetz.cyl(0.09, 0.13, 0.07, 7), FigNetz.at(side * P.SCHULTER, 1.11, 0), stahl.lightened(0.12), ober)
		_t(st, FigNetz.cyl(0.0, 0.035, 0.07, 4), FigNetz.at(side * P.SCHULTER, 1.17, 0), GOLD, ober)
	_t(st, FigNetz.cyl(0.26, 0.27, 0.1, 8), FigNetz._oval(0, 1.1, 0.0, 0.88), PELZ, P.R)
	for k in 6:
		var w := TAU * float(k) / 6.0
		_t(st, FigNetz.ball(0.065, 5, 2), FigNetz.at(sin(w) * 0.255, 1.14, cos(w) * 0.235 * 0.88, Vector3.ZERO, Vector3(1.0, 0.7, 1.0)), PELZ.lightened(0.05 * float(k % 2)), P.R)
	# Kopf: Haar im Nacken, Bart, Helm mit Kamm und Wangenplatten
	_haar(st, Color("#bdb8ac"))
	_bart(st, Color("#d2cec2"))
	_t(st, FigNetz.cyl(0.16, 0.23, 0.2, 8), FigNetz.at(0, 1.45, 0), stahl, P.K)
	_t(st, FigNetz.cyl(0.23, 0.235, 0.04, 8), FigNetz.at(0, 1.35, 0), stahl.darkened(0.22), P.K)
	_t(st, FigNetz.box(0.05, 0.12, 0.42), FigNetz.at(0, 1.61, 0), col, P.K)
	_t(st, FigNetz.box(0.07, 0.05, 0.44), FigNetz.at(0, 1.545, 0), stahl.darkened(0.1), P.K)
	_t(st, FigNetz.box(0.04, 0.14, 0.03), FigNetz.at(0, 1.3, 0.21), stahl.darkened(0.2), P.K)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.box(0.05, 0.16, 0.14), FigNetz.at(side * 0.2, 1.29, 0.04), stahl.darkened(0.1), P.K)
	# Schild: groß, dicker Rand, Nieten, Dreieck
	_rundschild(st, col, 0.38, 0.06, stahl.darkened(0.15), stahl.lightened(0.1), "triangle", GOLD.lightened(0.1))
	for k in 8:
		var w := TAU * float(k) / 8.0
		_t(st, FigNetz.ball(0.03, 4, 2), FigNetz.at(P.SCHULTER + 0.115, 0.69 + cos(w) * 0.32, sin(w) * 0.32), stahl.lightened(0.2), P.UL)
	# Streithammer: Schaft, schwerer Kopf mit Spitze, Zwinge in Volksfarbe, Lederband
	var h := _schaft(st, 1.9, 0.024, FigNetz.WOOD.darkened(0.1))
	_t(st, FigNetz.box(0.14, 0.2, 0.34), FigNetz.at(h.x, h.y, 1.18), stahl.darkened(0.12), P.HR)
	_t(st, FigNetz.cyl(0.0, 0.05, 0.2, 4), _fuss(h, 1.4), stahl, P.HR)
	_t(st, FigNetz.cyl(0.0, 0.05, 0.14, 4), FigNetz.at(h.x, h.y, 0.93, Vector3(-PI * 0.5, 0, 0)), stahl, P.HR)
	_t(st, FigNetz.cyl(0.04, 0.04, 0.06, 6), _fuss(h, 1.0), col, P.HR)
	_t(st, FigNetz.cyl(0.032, 0.032, 0.24, 6), _fuss(h, 0.55), leder.darkened(0.2), P.HR)
	return _beende(st, key)


# --- Handelsliga: Marktmeister ----------------------------------------------------------

## Breiter Federhut, langer Mantel mit Rückenzeichen, Weste in Volksfarbe, Goldkette, Schärpe, Beutel,
## Zierschild, Stab mit Münzring und Waage.
static func handelsliga(col: Color) -> ArrayMesh:
	var key := "h_%s" % col.to_html(false)
	if _cache.has(key):
		return _cache[key]
	var st := FigNetz._begin()
	var creme := Color("#f0dfbd")
	_koerper(st, {
		"hose": Color("#5b4636"), "stiefel": Color("#3b2d22"), "umschlag": GOLD.darkened(0.35),
		"kittel": creme, "guertel": FigNetz.LEATHER.darkened(0.3), "weite": 0.03, "aermel": Color("#e9d4ad"), "stulpe": col.darkened(0.1),
	})
	_umhang(st, col, "circle", 0.78, 0.5, GOLD.lightened(0.15))
	# Weste in Volksfarbe über dem Kittel, mit Goldsaum und Knöpfen
	_t(st, FigNetz.cyl(0.2, 0.265, 0.4, 8), FigNetz._oval(0, 0.84, 0.01, 0.82), col.lightened(0.05), P.R)
	_t(st, FigNetz.cyl(0.266, 0.268, 0.03, 8), FigNetz._oval(0, 0.645, 0.01, 0.82), GOLD.darkened(0.12), P.R)
	for k in 4:
		_t(st, FigNetz.ball(0.022, 4, 2), FigNetz.at(0.045, 0.7 + 0.1 * float(k), 0.185 - 0.004 * float(k)), GOLD, P.R)
	# Schärpe schräg über die Brust, Halskrause, Goldkette mit Anhänger
	_t(st, FigNetz.box(0.07, 0.6, 0.02), FigNetz.at(0.02, 0.92, 0.19, Vector3(-0.05, 0, -0.62)), GOLD.darkened(0.05), P.R)
	_t(st, FigNetz.cyl(0.125, 0.15, 0.045, 8), FigNetz.at(0, 1.115, 0.0), FigNetz.LEINEN, P.R)
	for k in 7:
		var u := (float(k) - 3.0) / 3.0
		_t(st, FigNetz.ball(0.026, 4, 2), FigNetz.at(u * 0.14, 1.02 - (1.0 - u * u) * 0.1, 0.16 + (1.0 - absf(u)) * 0.025), GOLD, P.R)
	_zeichen(st, Vector3(0, 0.9, 0.18), Vector3(0, 0, 1), 0.1, "circle", GOLD, P.R)
	# Schulterpolster in Volksfarbe
	for side in [1.0, -1.0]:
		var ober: int = P.OL if side > 0.0 else P.OR
		_t(st, FigNetz.cyl(0.12, 0.14, 0.05, 7), FigNetz.at(side * P.SCHULTER, 1.045, 0), col.darkened(0.18), ober)
		_t(st, FigNetz.cyl(0.12, 0.12, 0.012, 7), FigNetz.at(side * P.SCHULTER, 1.073, 0), GOLD, ober)
	# Beutel und Schlüsselbund am Gürtel
	_t(st, FigNetz.ball(0.1, 6, 3), FigNetz.at(0.25, 0.62, -0.08, Vector3.ZERO, Vector3(0.9, 1.0, 0.9)), FigNetz.SACK, P.R)
	_t(st, FigNetz.cyl(0.04, 0.05, 0.04, 6), FigNetz.at(0.25, 0.71, -0.08), GOLD.darkened(0.2), P.R)
	_t(st, FigNetz.cyl(0.015, 0.015, 0.12, 4), FigNetz.at(-0.25, 0.6, 0.0), GOLD.darkened(0.1), P.R)
	_t(st, FigNetz.ball(0.03, 4, 2), FigNetz.at(-0.25, 0.53, 0.0), GOLD, P.R)
	# Kopf: Haar, Bart (kurz, kaum), breiter Hut mit Band und großer Feder
	_haar(st, Color("#7a5a3c"))
	_t(st, FigNetz.cyl(0.43, 0.45, 0.05, 10), FigNetz.at(0, 1.5, 0), col, P.K)
	_t(st, FigNetz.cyl(0.45, 0.45, 0.02, 10), FigNetz.at(0, 1.5, 0), GOLD.darkened(0.1), P.K)
	FigNetz.ohne_boden = true
	_t(st, FigNetz.cyl(0.19, 0.225, 0.2, 10), FigNetz.at(0, 1.62, 0), col.darkened(0.25), P.K)
	FigNetz.ohne_boden = false
	FigNetz.ohne_deckel = true
	_t(st, FigNetz.cyl(0.228, 0.228, 0.045, 10), FigNetz.at(0, 1.55, 0), GOLD, P.K)
	FigNetz.ohne_deckel = false
	_t(st, FigNetz.box(0.04, 0.32, 0.09), FigNetz.at(0.2, 1.74, -0.05, Vector3(0.3, 0, -0.45)), FigNetz.LEINEN, P.K)
	_t(st, FigNetz.box(0.03, 0.22, 0.07), FigNetz.at(0.27, 1.88, -0.06, Vector3(0.3, 0, -0.9)), FigNetz.LEINEN.darkened(0.08), P.K)
	_t(st, FigNetz.box(0.025, 0.2, 0.06), FigNetz.at(0.17, 1.72, -0.09, Vector3(0.5, 0, -0.35)), col.lightened(0.3), P.K)
	# Zierschild mit Münzzeichen
	_rundschild(st, col.lightened(0.05), 0.29, 0.045, GOLD.darkened(0.1), GOLD, "circle", GOLD.lightened(0.2))
	# Stab mit Münzring und Waage
	var h := _schaft(st, 1.85, 0.022, FigNetz.WOOD)
	var ring := Vector3(0, PI * 0.5, 0)
	_t(st, FigNetz.cyl(0.15, 0.15, 0.04, 12), FigNetz.at(h.x, h.y, 1.32, ring), GOLD, P.HR)
	_t(st, FigNetz.cyl(0.09, 0.09, 0.05, 12), FigNetz.at(h.x, h.y, 1.32, ring), col.darkened(0.15), P.HR)
	_t(st, FigNetz.box(0.32, 0.025, 0.025), FigNetz.at(h.x, h.y, 1.0), GOLD.darkened(0.12), P.HR)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.cyl(0.065, 0.04, 0.025, 7), FigNetz.at(h.x + side * 0.16, h.y - 0.1, 1.0), GOLD, P.HR)
		_t(st, FigNetz.cyl(0.004, 0.004, 0.1, 3), FigNetz.at(h.x + side * 0.16, h.y - 0.05, 1.0), GOLD.darkened(0.2), P.HR)
	_t(st, FigNetz.ball(0.04, 5, 2), FigNetz.at(h.x, h.y, 1.5), GOLD, P.HR)
	return _beende(st, key)


# --- Waldläufer: Pfadmeister ------------------------------------------------------------

## Kapuzenumhang in Moosgrün mit Blattsaum und Rückenzeichen, Geweih auf der Kapuze, Köcher mit Pfeilen,
## Zopf, schlanker Speer mit Wimpel, Blattschild mit Zierband und Raute.
static func waldlaeufer(col: Color) -> ArrayMesh:
	var key := "w_%s" % col.to_html(false)
	if _cache.has(key):
		return _cache[key]
	var st := FigNetz._begin()
	var tuch := MOOS.darkened(0.12)
	_koerper(st, {
		"hose": Color("#5a5040"), "stiefel": Color("#3a2c20"), "umschlag": LAUB.darkened(0.3),
		"kittel": tuch.lightened(0.12), "guertel": FigNetz.LEATHER.darkened(0.3), "aermel": tuch.lightened(0.1), "stulpe": FigNetz.LEATHER.darkened(0.15),
	})
	_umhang(st, tuch, "diamond", 0.7, 0.54, LAUB.lightened(0.25))
	# Blattsaum am Umhang
	for k in 7:
		var x := -0.21 + 0.07 * float(k)
		_t(st, FigNetz.cyl(0.0, 0.045, 0.12, 4), FigNetz.at(x, 0.43 - absf(x) * 0.08, -0.225 - KIPP * 0.62 - 0.03, Vector3(PI + KIPP, 0, 0)), LAUB, P.R)
	# Lederharnisch mit Raute, Blätterkragen
	_t(st, FigNetz.cyl(0.21, 0.225, 0.17, 8), FigNetz._oval(0, 0.965, 0.006, 0.8), FigNetz.LEATHER, P.R)
	_t(st, FigNetz.box(0.04, 0.5, 0.025), FigNetz.at(0, 0.88, 0.19, Vector3(-0.1, 0, 0.7)), FigNetz.LEATHER.darkened(0.15), P.R)
	_zeichen(st, Vector3(0, 0.95, 0.19), Vector3(0, 0, 1), 0.13, "diamond", col, P.R)
	_t(st, FigNetz.box(0.1, 0.07, 0.03), FigNetz.at(0, 0.73, 0.2), GOLD.darkened(0.2), P.R)
	for k in 6:
		var w := TAU * float(k) / 6.0
		_t(st, FigNetz.cyl(0.0, 0.06, 0.14, 4), FigNetz.at(sin(w) * 0.2, 1.1, cos(w) * 0.18, Vector3(PI * 0.5 - 0.5 * cos(w) * 0.0, 0, 0) + Vector3(0, w, 0)), LAUB.darkened(0.1 * float(k % 2)), P.R)
	# Messer und Beutel am Gürtel
	_t(st, FigNetz.box(0.04, 0.17, 0.05), FigNetz.at(-0.22, 0.62, 0.08, Vector3(0, 0, 0.15)), FigNetz.LEATHER.darkened(0.2), P.R)
	_t(st, FigNetz.box(0.03, 0.06, 0.04), FigNetz.at(-0.225, 0.73, 0.08), FigNetz.WOOD.darkened(0.2), P.R)
	# Kapuze: umschließt den Kopf, Spitze nach hinten; Zopf in Volksfarbe gebunden
	_t(st, FigNetz.cyl(0.0, 0.24, 0.5, 6), FigNetz.at(0, 1.5, -0.08, Vector3(-1.1, 0, 0)), tuch, P.K)
	_t(st, FigNetz.box(0.4, 0.16, 0.16), FigNetz.at(0, 1.26, -0.15), tuch, P.K)
	_t(st, FigNetz.cyl(0.225, 0.232, 0.07, 8), FigNetz.at(0, 1.49, 0.0), tuch.darkened(0.15), P.K)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.box(0.05, 0.24, 0.14), FigNetz.at(side * 0.21, 1.34, 0.01), tuch.darkened(0.08), P.K)
	_t(st, FigNetz.box(0.07, 0.3, 0.07), FigNetz.at(0.05, 1.05, -0.3, Vector3(0.12, 0, 0)), Color("#8b6a45"), P.K, FigNetz.MASKE_HAAR)
	_t(st, FigNetz.box(0.085, 0.04, 0.085), FigNetz.at(0.05, 1.18, -0.29, Vector3(0.12, 0, 0)), col, P.K)
	# Geweih: je Seite Hauptstange und drei Zacken
	for side in [1.0, -1.0]:
		_t(st, FigNetz.cyl(0.018, 0.03, 0.4, 5), FigNetz.at(side * 0.16, 1.72, -0.03, Vector3(0, 0, -side * 0.45)), ELFEN, P.K)
		_t(st, FigNetz.cyl(0.012, 0.02, 0.22, 4), FigNetz.at(side * 0.31, 1.89, -0.03, Vector3(0.4, 0, -side * 0.15)), ELFEN, P.K)
		_t(st, FigNetz.cyl(0.012, 0.02, 0.18, 4), FigNetz.at(side * 0.27, 1.8, 0.08, Vector3(-0.5, 0, -side * 0.7)), ELFEN, P.K)
		_t(st, FigNetz.cyl(0.01, 0.017, 0.16, 4), FigNetz.at(side * 0.23, 1.86, -0.12, Vector3(0.6, 0, -side * 0.5)), ELFEN.darkened(0.06), P.K)
	# Köcher mit Pfeilen auf dem Rücken, schräg; Riemen
	_t(st, FigNetz.cyl(0.07, 0.065, 0.5, 6), FigNetz.at(0.1, 1.0, -0.34, Vector3(0.1, 0, -0.25)), FigNetz.LEATHER, P.R)
	for k in 3:
		_t(st, FigNetz.cyl(0.01, 0.01, 0.2, 3), FigNetz.at(0.07 + 0.03 * float(k), 1.34, -0.35, Vector3(0.1, 0, -0.25)), ELFEN.darkened(0.2), P.R)
		_t(st, FigNetz.box(0.02, 0.06, 0.02), FigNetz.at(0.06 + 0.03 * float(k), 1.45, -0.35, Vector3(0.1, 0, -0.25)), col, P.R)
	# Blattschild: gedrehter Rhombus, Mittelrippe in Volksfarbe, Raute außen
	var sx := P.SCHULTER + 0.095
	_t(st, FigNetz.box(0.04, 0.46, 0.3), FigNetz.at(sx, 0.69, 0, Vector3(0.6, 0, 0)), LAUB.darkened(0.2), P.UL)
	_t(st, FigNetz.box(0.045, 0.4, 0.24), FigNetz.at(sx + 0.008, 0.69, 0, Vector3(0.6, 0, 0)), LAUB, P.UL)
	_t(st, FigNetz.box(0.05, 0.44, 0.04), FigNetz.at(sx + 0.02, 0.69, 0, Vector3(0.6, 0, 0)), col, P.UL)
	_zeichen(st, Vector3(sx + 0.036, 0.69, 0), Vector3(1, 0, 0), 0.2, "diamond", WEISS, P.UL, SCHILD_KIPP)
	# Schlanker Speer mit Blattspitze, Wimpel und Federn
	var h := _schaft(st, 2.05, 0.019, FigNetz.WOOD.lightened(0.05))
	_t(st, FigNetz.cyl(0.0, 0.055, 0.3, 4), _fuss(h, 1.38), ELFEN.darkened(0.3), P.HR)
	_t(st, FigNetz.box(0.012, 0.16, 0.34), FigNetz.at(h.x, h.y - 0.08, 1.05, Vector3(-0.1, 0, 0)), col, P.HR)
	_t(st, FigNetz.box(0.012, 0.1, 0.2), FigNetz.at(h.x, h.y - 0.07, 0.8, Vector3(-0.1, 0, 0)), col.darkened(0.2), P.HR)
	_t(st, FigNetz.cyl(0.03, 0.03, 0.04, 6), _fuss(h, 1.2), LAUB.darkened(0.2), P.HR)
	for k in 3:
		_t(st, FigNetz.box(0.012, 0.05, 0.09), FigNetz.at(h.x + 0.03, h.y - 0.02 - 0.04 * float(k), 1.12 - 0.06 * float(k), Vector3(0, 0, 0.5)), LAUB, P.HR)
	return _beende(st, key)


# --- Seefahrerbund: Fahrtenführer -------------------------------------------------------

## Dreispitz mit Kokarde, langer Seemannsrock mit Messingknöpfen und Rückenzeichen, Epauletten, Seil am
## Gürtel, Fernrohr, eckiger Schild mit Quadrat und Wellenband, Anker-Standarte mit Wimpel statt Speer.
static func seefahrerbund(col: Color) -> ArrayMesh:
	var key := "s_%s" % col.to_html(false)
	if _cache.has(key):
		return _cache[key]
	var st := FigNetz._begin()
	var rock := col.darkened(0.18)
	_koerper(st, {
		"hose": Color("#6c7487"), "stiefel": Color("#2e2a2a"), "umschlag": WEISS.darkened(0.1),
		"kittel": FigNetz.LEINEN, "guertel": rock.darkened(0.3), "weite": 0.04, "aermel": rock.lightened(0.04), "stulpe": GOLD.darkened(0.15),
	})
	_umhang(st, rock, "square", 0.7, 0.52, WEISS)
	# Seemannsrock über dem Hemd: Brust, Rockschöße, Knopfleiste, Revers
	_t(st, FigNetz.cyl(0.21, 0.262, 0.4, 8), FigNetz._oval(0, 0.85, 0.012, 0.82), rock, P.R)
	_t(st, FigNetz.box(0.34, 0.34, 0.05), FigNetz.at(0, 0.5, 0.11, Vector3(-0.04, 0, 0)), rock.darkened(0.06), P.R)
	_t(st, FigNetz.box(0.34, 0.03, 0.055), FigNetz.at(0, 0.34, 0.125, Vector3(-0.04, 0, 0)), GOLD.darkened(0.15), P.R)
	for k in 5:
		_t(st, FigNetz.ball(0.024, 4, 2), FigNetz.at(0.0, 0.5 + 0.12 * float(k), 0.2 - 0.002 * float(k)), GOLD, P.R)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.box(0.08, 0.24, 0.025), FigNetz.at(side * 0.09, 0.98, 0.195, Vector3(-0.06, 0, side * 0.22)), WEISS, P.R)
		_t(st, FigNetz.box(0.18, 0.05, 0.2), FigNetz.at(side * P.SCHULTER, 1.05, 0), GOLD, P.OL if side > 0.0 else P.OR)
		_t(st, FigNetz.box(0.18, 0.025, 0.04), FigNetz.at(side * P.SCHULTER, 1.0, 0.12), GOLD.darkened(0.2), P.OL if side > 0.0 else P.OR)
		for k in 3:
			_t(st, FigNetz.cyl(0.006, 0.006, 0.07, 3), FigNetz.at(side * (P.SCHULTER + (float(k) - 1.0) * 0.05), 0.99, 0.0), GOLD, P.OL if side > 0.0 else P.OR)
	_t(st, FigNetz.cyl(0.14, 0.23, 0.09, 8), FigNetz._oval(0, 1.105, 0.0, 0.85), WEISS, P.R)
	_zeichen(st, Vector3(0, 0.92, 0.205), Vector3(0, 0, 1), 0.085, "square", GOLD, P.R)
	# Seil und Fernrohr am Gürtel
	_t(st, FigNetz.cyl(0.1, 0.1, 0.1, 7), FigNetz.at(-0.27, 0.58, -0.05), FigNetz.STRAW, P.R)
	_t(st, FigNetz.cyl(0.07, 0.07, 0.11, 7), FigNetz.at(-0.27, 0.58, -0.05), FigNetz.STRAW.darkened(0.3), P.R)
	_t(st, FigNetz.cyl(0.03, 0.04, 0.26, 6), FigNetz.at(0.25, 0.56, -0.05, Vector3(0.3, 0, 0.12)), GOLD.darkened(0.2), P.R)
	_t(st, FigNetz.cyl(0.042, 0.042, 0.03, 6), FigNetz.at(0.25, 0.46, -0.02, Vector3(0.3, 0, 0.12)), FigNetz.LEATHER, P.R)
	# Kopf: Haar im Nacken, Dreispitz: flache Krone, drei hochgeschlagene Krempen, Kokarde
	_haar(st, Color("#4a3a2c"))
	_t(st, FigNetz.cyl(0.2, 0.23, 0.14, 7), FigNetz.at(0, 1.56, 0), rock.darkened(0.18), P.K)
	_t(st, FigNetz.box(0.5, 0.05, 0.16), FigNetz.at(0, 1.5, 0.26, Vector3(-0.35, 0, 0)), rock.darkened(0.3), P.K)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.box(0.16, 0.05, 0.46), FigNetz.at(side * 0.27, 1.5, -0.02, Vector3(0.0, 0.0, side * 0.3)), rock.darkened(0.3), P.K)
	_t(st, FigNetz.box(0.46, 0.05, 0.14), FigNetz.at(0, 1.52, -0.26, Vector3(0.3, 0, 0)), rock.darkened(0.3), P.K)
	_t(st, FigNetz.box(0.5, 0.025, 0.04), FigNetz.at(0, 1.55, 0.28, Vector3(-0.35, 0, 0)), GOLD, P.K)
	_t(st, FigNetz.cyl(0.05, 0.05, 0.03, 7), FigNetz.at(0, 1.62, 0.2, Vector3(PI * 0.5 - 0.5, 0, 0)), WEISS, P.K)
	_t(st, FigNetz.ball(0.025, 4, 2), FigNetz.at(0, 1.64, 0.22), col, P.K)
	_t(st, FigNetz.box(0.04, 0.2, 0.05), FigNetz.at(0.22, 1.62, -0.04, Vector3(0.2, 0, -0.5)), WEISS, P.K)
	# Eckiger Schild mit Quadrat
	var sx := P.SCHULTER + 0.09
	_t(st, FigNetz.box(0.05, 0.54, 0.4), FigNetz.at(sx, 0.69, 0), rock.darkened(0.3), P.UL)
	_t(st, FigNetz.box(0.05, 0.47, 0.33), FigNetz.at(sx + 0.012, 0.69, 0), col, P.UL)
	_zeichen(st, Vector3(sx + 0.04, 0.72, 0), Vector3(1, 0, 0), 0.3, "square", WEISS, P.UL, SCHILD_KIPP)
	_t(st, FigNetz.ball(0.045, 5, 2), FigNetz.at(sx + 0.05, 0.72, 0), GOLD, P.UL)
	# Anker-Standarte: Schaft, Ankerkopf mit Querstock, Wimpel
	var h := _schaft(st, 1.9, 0.022, FigNetz.WOOD.darkened(0.05))
	_t(st, FigNetz.box(0.22, 0.03, 0.035), FigNetz.at(h.x, h.y, 1.3), GOLD.darkened(0.1), P.HR)
	_t(st, FigNetz.cyl(0.026, 0.026, 0.3, 5), FigNetz.at(h.x, h.y, 1.18, Vector3(PI * 0.5, 0, 0)), GOLD.darkened(0.1), P.HR)
	_t(st, FigNetz.ball(0.05, 5, 2), FigNetz.at(h.x, h.y + 0.07, 1.45), GOLD.darkened(0.1), P.HR)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.box(0.03, 0.03, 0.16), FigNetz.at(h.x + side * 0.1, h.y - 0.07, 1.06, Vector3(0, 0, side * 0.7)), GOLD.darkened(0.1), P.HR)
	_t(st, FigNetz.box(0.012, 0.2, 0.34), FigNetz.at(h.x, h.y - 0.1, 0.78, Vector3(0.08, 0, 0)), col, P.HR)
	_t(st, FigNetz.box(0.013, 0.07, 0.34), FigNetz.at(h.x + 0.001, h.y - 0.1, 0.78, Vector3(0.08, 0, 0)), WEISS, P.HR)
	return _beende(st, key)
