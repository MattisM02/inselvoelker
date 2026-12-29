extends RefCounted
## Aufbau-Inhalt, Gebäude: der Baukasten. Setzt ein Gebäude aus Kästen, Walzen, Kugeln und Keilen zusammen – flache
## Flächen, Farbe je Ecke, EIN Material, keine Texturen, keine Konturen. 1 Einheit = etwa 1 m (ein Insulaner ist
## etwa 1,8 hoch), Ursprung am Boden in der Mitte, Eingang nach +Z.
##
## Bau-Zustände (stufe): 0 Grundriss · 1 halbfertig · 2 fertig. Ein Gebäude beschreibt nur den fertigen Bau; der
## Baukasten lässt je Zustand weg, was noch nicht steht, und ergänzt Schnüre, Stapel, Gerüst und Sparren.

const STEIN := Color("#cfc6b4")
const FELS := Color("#96948e")
const ERDE := Color("#8b6a49")
const STROH := Color("#cfa860")
const HOLZ_HELL := Color("#a47a50")
const STAMM := Color("#8a5d3a")
## Fensterscheiben und Glut leuchten im Abend-Material (dekor.gd, material_abend); der Alpha-Wert ist das Zeichen dafür.
## Das normale Material ist deckend und beachtet ihn nicht.
const FENSTER := Color(0.953, 0.843, 0.604, 0.65)
const GLUT := Color(0.941, 0.635, 0.306, 0.5)
const EISEN := Color("#757a80")
const LEHM := Color("#b9785c")
const ZIEGEL := Color("#b9684d")
const WOLLE := Color("#f1ead6")
const GOLD := Color("#e0bf78")
const WIESE := Color("#a9bf7c")
const DUNKEL := Color("#3d3029")

static var _formen := {}
## Helligkeit am Fuß eines Baus (sRGB-Faktor) und Höhe, ab der er voll hell ist; Streuung je Bauteil (±).
const FUSS := 0.84
const FUSS_HOEHE := 1.8
const TON := 0.035

## Stil des Volks: dach, dach2, akzent, holz, putz, stein, planke (siehe gebaeude.gd, stil()).
var s: Dictionary
var stufe := 2
## Grundfläche (X, Z) und Höhe des fertigen Baus.
var fl := Vector2(3, 3)
var hoehe := 3.0
## Ab hier nur noch Beiwerk (Fässer, Kisten, Zäune): steht erst am fertigen Bau.
var deko := false
var dreiecke := 0

var _st: SurfaceTool
var _xf: Array[Transform3D] = [Transform3D.IDENTITY]
var _cut := INF
var _frei := false


func _init(stil: Dictionary, stufe_: int) -> void:
	s = stil
	stufe = stufe_
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Dieselbe Farbe zusätzlich roh in CUSTOM0 (wie bei den Figuren, #486): Wer die Gebäude als MultiMesh zeichnet,
	# liest sie im Web/iPad (GLES3) von dort, weil COLOR mit der Instanzfarbe malgenommen wird.
	_st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA8_UNORM)


static func at(x: float, y: float, z: float, rot := Vector3.ZERO, gr := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot).scaled_local(gr), Vector3(x, y, z))


## Dreiecke einer Grundform in Einheitsgröße (einmal erzeugt, dann nur noch verschoben und gestreckt).
static func _form(key: String) -> PackedVector3Array:
	if _formen.has(key):
		return _formen[key]
	var p := key.split("|")
	var mesh: PrimitiveMesh
	match p[0]:
		"k":
			mesh = BoxMesh.new()
		"p":
			mesh = PrismMesh.new()
		"s":
			var sp := SphereMesh.new()
			sp.radius = 1.0
			sp.height = 2.0
			sp.radial_segments = int(p[1])
			sp.rings = int(p[2])
			mesh = sp
		_:
			var c := CylinderMesh.new()
			c.top_radius = float(p[1])
			c.bottom_radius = float(p[2])
			c.height = 1.0
			c.radial_segments = int(p[3])
			c.rings = 1
			mesh = c
	var arrays := mesh.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var out := PackedVector3Array()
	out.resize(idx.size())
	for i in idx.size():
		out[i] = verts[idx[i]]
	_formen[key] = out
	return out


func _put(key: String, xf: Transform3D, col: Color) -> void:
	var t: Transform3D = _xf[-1] * xf
	if not _frei:
		if stufe == 0:
			return
		if stufe == 1 and (deko or t.origin.y > _cut):
			return
	var verts := _form(key)
	_st.set_smooth_group(-1)
	# Jedes Bauteil eine Spur heller oder dunkler (kein gedrechseltes Einheitsbraun), und zum Boden hin dunkler:
	# Das Haus steht so sichtbar auf dem Grund (wie ein weicher Kontaktschatten an der Wand).
	var ton := 1.0 + (fposmod(sin(t.origin.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453, 1.0) - 0.5) * 2.0 * TON
	for v in verts:
		var p := t * v
		var f := ton * lerpf(FUSS, 1.0, clampf(p.y / FUSS_HOEHE, 0.0, 1.0))
		var c := Color(clampf(col.r * f, 0.0, 1.0), clampf(col.g * f, 0.0, 1.0), clampf(col.b * f, 0.0, 1.0), col.a)
		_st.set_color(c)
		_st.set_custom(0, Color(c.r, c.g, c.b, 1.0))
		_st.add_vertex(p)
	dreiecke += verts.size() / 3


## Alles Folgende steht in diesem Bezug (z. B. ein gedrehter Anbau), bis zu().
func auf(xf: Transform3D) -> void:
	_xf.append(_xf[-1] * xf)


func zu() -> void:
	_xf.pop_back()


func fertig() -> bool:
	return stufe == 2


## Kasten der Größe gr, Mitte bei (x, y, z).
func kasten(gr: Vector3, x: float, y: float, z: float, col: Color, rot := Vector3.ZERO) -> void:
	_put("k", at(x, y, z, rot, gr), col)


## Walze oder Kegel (oben/unten Radius), Mitte bei (x, y, z).
func walze(oben: float, unten: float, h: float, x: float, y: float, z: float, col: Color, seg := 6, rot := Vector3.ZERO) -> void:
	var r := maxf(oben, unten)
	seg = _rund(seg, r)
	_put("c|%.3f|%.3f|%d" % [oben / r, unten / r, seg], at(x, y, z, rot, Vector3(r, h, r)), col)


func kugel(r: float, x: float, y: float, z: float, col: Color, gr := Vector3.ONE, seg := 6, ringe := 3, rot := Vector3.ZERO) -> void:
	var welt := r * maxf(gr.x, gr.z) * _xf[-1].basis.get_scale().x
	if welt >= 0.9:
		seg += 5
		ringe += 2
	elif welt >= 0.28:
		seg += 3
		ringe += 1
	_put("s|%d|%d" % [seg, ringe], at(x, y, z, rot, gr * r), col)


## Mehr Ecken für alles, was im Dorf groß genug ist, um als rund gelesen zu werden (Türme, Öfen, Fässer);
## Kleinteile und gewollt kantige Formen (Zeltdach mit vier Seiten) bleiben, wie sie sind.
func _rund(seg: int, r: float) -> int:
	if seg < 5:
		return seg
	var welt := r * _xf[-1].basis.get_scale().x
	if welt >= 0.9:
		return mini(seg * 2, 16)
	if welt >= 0.28:
		return seg + seg / 2
	return seg


## Kegel- oder Zeltdach in drei Lagen, die wie Schindelreihen übereinander greifen; Maße und Lage wie
## walze(0, r, h, …), also Mitte bei (x, y, z). seg = 4 mit rot (0, PI/4, 0) ergibt ein Zeltdach.
func kegeldach(r: float, h: float, x: float, y: float, z: float, col: Color, seg := 8, rot := Vector3.ZERO) -> void:
	if not _frei:
		if stufe == 0 or (stufe == 1 and (deko or (_xf[-1] * Vector3(x, y, z)).y > _cut)):
			return
	var war_frei := _frei
	_frei = true
	var lagen := 3
	for k in lagen:
		var unten := r * (1.0 - float(k) / lagen) + (0.0 if k == 0 else r * 0.07)
		var oben := r * (1.0 - float(k + 1) / lagen)
		walze(oben, unten, h / lagen, x, y - h * 0.5 + h * (k + 0.5) / lagen, z, col.darkened(0.05 * (k % 2)), seg, rot)
	# Traufkante: ein schmaler, dunklerer Ring unter dem Rand.
	walze(r * 1.0, r * 1.03, h * 0.05, x, y - h * 0.5 - h * 0.02, z, col.darkened(0.2), seg, rot)
	_frei = war_frei


## Keil (Dreieck in X/Y mit der Spitze oben, Tiefe Z), Mitte bei (x, y, z).
func keil(gr: Vector3, x: float, y: float, z: float, col: Color, rot := Vector3.ZERO) -> void:
	_put("p", at(x, y, z, rot, gr), col)


## Liegender Stamm entlang X (laengs_z: entlang Z) mit hellen Schnittflächen.
func stamm(r: float, l: float, x: float, y: float, z: float, col: Color, laengs_z := false) -> void:
	var rot := Vector3(PI * 0.5, 0, 0) if laengs_z else Vector3(0, 0, PI * 0.5)
	walze(r, r, l, x, y, z, col, 6, rot)
	walze(r * 0.8, r * 0.8, l + 0.03, x, y, z, col.lightened(0.38), 6, rot)


func fass(x: float, z: float, r := 0.32, h := 0.8) -> void:
	walze(r * 0.9, r * 0.9, h, x, h * 0.5, z, STAMM, 7)
	walze(r, r, h * 0.5, x, h * 0.5, z, STAMM.lightened(0.08), 7)
	for t in [0.22, 0.78]:
		walze(r * 0.97, r * 0.97, 0.06, x, h * t, z, EISEN, 7)
	walze(r * 0.8, r * 0.8, 0.03, x, h + 0.005, z, STAMM.lightened(0.2), 7)


func kiste(x: float, z: float, g := 0.65, y := 0.0, dreh := 0.0) -> void:
	kasten(Vector3(g, g, g), x, y + g * 0.5, z, HOLZ_HELL, Vector3(0, dreh, 0))
	kasten(Vector3(g * 1.04, g * 0.14, g * 1.04), x, y + g * 0.5, z, HOLZ_HELL.darkened(0.18), Vector3(0, dreh, 0))


func sack(x: float, z: float, y := 0.0) -> void:
	kugel(0.34, x, y + 0.36, z, Color("#d8c9a2"), Vector3(1, 1.15, 0.9), 5, 3)
	kasten(Vector3(0.14, 0.12, 0.14), x, y + 0.78, z, Color("#c4b48c"))


## Fahne in Volksfarbe: Stange ab Höhe y, Tuch zeigt nach +X.
func fahne(x: float, y: float, z: float, h := 1.4) -> void:
	kasten(Vector3(0.07, h, 0.07), x, y + h * 0.5, z, s.holz)
	kasten(Vector3(0.8, 0.45, 0.04), x + 0.43, y + h - 0.26, z, s.akzent)
	keil(Vector3(0.45, 0.3, 0.04), x + 0.96, y + h - 0.26, z, s.akzent, Vector3(0, 0, -PI * 0.5))
	kugel(0.07, x, y + h + 0.05, z, GOLD, Vector3.ONE, 5, 2)


func schaf(x: float, z: float, dreh: float) -> void:
	auf(at(x, 0, z, Vector3(0, dreh, 0)))
	kugel(0.4, 0, 0.56, 0, WOLLE, Vector3(0.9, 0.85, 1.25))
	kugel(0.19, 0, 0.7, 0.54, Color("#4a3d33"), Vector3.ONE, 5, 2)
	for sx in [-0.18, 0.18]:
		for sz in [-0.24, 0.24]:
			kasten(Vector3(0.09, 0.34, 0.09), sx, 0.17, sz, Color("#4a3d33"))
	zu()


## Zaun von a nach b (Boden), Pfosten an beiden Enden.
func zaun(a: Vector2, b: Vector2, h := 0.9) -> void:
	var mid := (a + b) * 0.5
	var yaw := atan2(-(b.y - a.y), b.x - a.x)
	for p in [a, b]:
		kasten(Vector3(0.14, h, 0.14), p.x, h * 0.5, p.y, s.holz)
	for y in [h * 0.42, h * 0.78]:
		kasten(Vector3(a.distance_to(b), 0.09, 0.06), mid.x, y, mid.y, HOLZ_HELL, Vector3(0, yaw, 0))


# --- Bau-Zustände -----------------------------------------------------------------

## Erster Aufruf jedes Gebäudes: Grundfläche (X, Z) und Höhe. Im Zustand 0 entsteht hier der Grundriss, im
## Zustand 1 das Gerüst; anteil = bis zu welcher Höhe der halbfertige Bau schon steht.
func platz(w: float, d: float, h: float, anteil := 0.5, geruest := true) -> void:
	fl = Vector2(w, d)
	hoehe = h
	_frei = true
	if stufe == 0:
		_grundriss(w, d)
	elif stufe == 1:
		_cut = h * anteil
		if geruest:
			_geruest(w, d, minf(_cut + 0.7, h))
	_frei = false


## Grundriss: gestampfte Erde, Steinreihe am Rand, Eckpflöcke mit Schnur, Stapel aus Brettern und Steinen.
func _grundriss(w: float, d: float) -> void:
	kasten(Vector3(w, 0.06, d), 0, 0.03, 0, ERDE.lightened(0.12))
	var n := int(ceil(w / 0.62))
	for k in n:
		var x := -w * 0.5 + (k + 0.5) * w / n
		for sz in [-1.0, 1.0]:
			if sz > 0.0 and absf(x) < 0.5:
				continue  # Lücke für die Tür
			kasten(Vector3(w / n * 0.82, 0.18, 0.28), x, 0.09, sz * (d * 0.5 - 0.14), STEIN.darkened(0.05 * ((k + int(sz)) % 3)))
	n = int(ceil((d - 0.6) / 0.62))
	for k in n:
		var z := -(d - 0.6) * 0.5 + (k + 0.5) * (d - 0.6) / n
		for sx in [-1.0, 1.0]:
			kasten(Vector3(0.28, 0.18, (d - 0.6) / n * 0.82), sx * (w * 0.5 - 0.14), 0.09, z, STEIN.darkened(0.05 * (k % 3)))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			walze(0.05, 0.07, 0.8, sx * w * 0.5, 0.4, sz * d * 0.5, HOLZ_HELL, 5)
		kasten(Vector3(0.025, 0.025, d), sx * w * 0.5, 0.62, 0, Color("#e8dcc0"))
	for sz in [-1.0, 1.0]:
		kasten(Vector3(w, 0.025, 0.025), 0, 0.62, sz * d * 0.5, Color("#e8dcc0"))
	# Baustoff: Bretterstapel und ein paar Steine in der Mitte.
	var l := minf(1.6, w * 0.45)
	for k in 5:
		kasten(Vector3(l, 0.07, 0.24), -w * 0.12 + 0.04 * (k % 2), 0.1 + 0.075 * k, -d * 0.1 + (0.13 if k % 2 == 0 else -0.13), HOLZ_HELL.lightened(0.05 * (k % 3)), Vector3(0, 0.12, 0))
	for k in 4:
		kasten(Vector3(0.34, 0.24, 0.28), w * 0.22 + 0.2 * (k % 2), 0.18 + (0.24 if k == 3 else 0.0), d * 0.12 + 0.3 * (k / 2), STEIN.darkened(0.07 * (k % 3)), Vector3(0, 0.3 * k, 0))


## Gerüst: Stangen an den Ecken, Querhölzer, Laufbrett hinten, Leiter an der Seite.
func _geruest(w: float, d: float, h: float) -> void:
	var x := w * 0.5 + 0.22
	var z := d * 0.5 + 0.22
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			walze(0.06, 0.08, h + 0.5, sx * x, (h + 0.5) * 0.5, sz * z, HOLZ_HELL, 5)
		kasten(Vector3(0.09, 0.09, z * 2.0 + 0.3), sx * x, h, 0, HOLZ_HELL.lightened(0.1))
		kasten(Vector3(0.09, 0.09, z * 2.0 + 0.3), sx * x, h * 0.5, 0, HOLZ_HELL.lightened(0.1))
	kasten(Vector3(x * 2.0 + 0.3, 0.09, 0.09), 0, h - 0.1, -z, HOLZ_HELL.lightened(0.1))
	kasten(Vector3(x * 2.0, 0.06, 0.5), 0, h * 0.5 + 0.08, -z - 0.2, HOLZ_HELL.lightened(0.18))
	# Leiter an der rechten Seite.
	auf(at(x + 0.35, 0, d * 0.2, Vector3(0, 0, 0.2)))
	for sz in [-0.2, 0.2]:
		kasten(Vector3(0.06, h + 0.3, 0.06), 0, (h + 0.3) * 0.5, sz, s.holz)
	var n := int(h / 0.4)
	for k in n:
		kasten(Vector3(0.05, 0.05, 0.4), 0, 0.3 + k * 0.4, 0, HOLZ_HELL)
	zu()


# --- Haus -------------------------------------------------------------------------

## Satteldach aus zwei Platten, First entlang X: w Länge, d Tiefe der Wände, y Traufhöhe, hr Firsthöhe darüber.
func satteldach(w: float, d: float, y: float, hr: float, col: Color, ueber := 0.3, dicke := 0.14) -> void:
	var halb := d * 0.5 + ueber
	var steig := hr / (d * 0.5)
	var ang := atan(steig)
	var lang := halb / cos(ang)
	var breit := w + ueber * 2.0
	# Feste Maße (Brettstärken, Reihenabstand) in Metern der Welt, auch in einem verkleinerten Bezug (Wahrzeichen).
	var m := 1.0 / _xf[-1].basis.get_scale().x
	# Je Seite eine Unterlage und darauf Schindelreihen: jede Reihe etwas flacher als das Dach, so greift ihr unterer
	# Rand über die nächste (Stufen, die das Licht fangen, statt einer glatten Platte).
	var n := clampi(int(round(lang / m / 0.42)), 3, 7)
	for sz in [-1.0, 1.0]:
		var c: Color = col if sz > 0.0 else col.darkened(0.06)
		kasten(Vector3(breit - 0.06, dicke * 0.6, lang - 0.04), 0, y + hr - steig * halb * 0.5 + dicke * 0.3, sz * halb * 0.5, c.darkened(0.14), Vector3(sz * ang, 0, 0))
		for k in n:
			var t := (k + 0.5) / n
			kasten(Vector3(breit, dicke * 0.55, lang / n * 1.1), 0, y + hr - steig * halb * t + dicke * 0.66, sz * halb * t, c.darkened(0.05 * (k % 2)), Vector3(sz * (ang - 0.13), 0, 0))
		# Windbretter an beiden Giebeln und Sparrenköpfe unter der Traufe.
		for sx in [-1.0, 1.0]:
			kasten(Vector3(0.07 * m, 0.2 * m, lang + 0.06 * m), sx * (breit * 0.5 + 0.02 * m), y + hr - steig * halb * 0.5 + 0.02 * m, sz * halb * 0.5, s.holz, Vector3(sz * ang, 0, 0))
		var koepfe := maxi(2, int(round(w / m / 0.75)) + 1)
		for k in koepfe:
			var x := -w * 0.5 + 0.12 * m + (w - 0.24 * m) * k / (koepfe - 1.0)
			kasten(Vector3(0.09, 0.09, 0.34) * m, x, y + hr - steig * (halb - 0.14 * m) - 0.06 * m, sz * (halb - 0.14 * m), s.holz, Vector3(sz * ang, 0, 0))
	# First: eine liegende Walze statt einer Kante.
	walze(0.13 * m, 0.13 * m, breit + 0.1 * m, 0, y + hr + dicke * 0.72, 0, col.darkened(0.16), 6, Vector3(0, 0, PI * 0.5))


## Sparren des halbfertigen Dachs (gleiche Maße wie satteldach).
func sparren(w: float, d: float, y: float, hr: float) -> void:
	var halb := d * 0.5 + 0.15
	var steig := hr / (d * 0.5)
	var ang := atan(steig)
	var n := maxi(3, int(round(w / 0.9)) + 1)
	for k in n:
		var x := -w * 0.5 + w * k / (n - 1.0)
		for sz in [-1.0, 1.0]:
			kasten(Vector3(0.1, 0.1, halb / cos(ang)), x, y + hr - steig * halb * 0.5, sz * halb * 0.5, HOLZ_HELL, Vector3(sz * ang, 0, 0))
	kasten(Vector3(w + 0.2, 0.12, 0.12), 0, y + hr, 0, HOLZ_HELL.lightened(0.1))


## Haus mit Satteldach (First entlang X): w × d Wände, h Wandhöhe, hr Dachhöhe. Kümmert sich selbst um alle
## Bau-Zustände. o: sockel, wand, dach, giebel, ueber, fachwerk (bool), tuer (x oder null), tor (Breite der
## Tür), fenster ([x, …] vorn), fenster_y, kamin (Vector2 oder null).
func haus(w: float, d: float, h: float, hr: float, o := {}) -> void:
	if stufe == 0:
		return
	var war_frei := _frei
	_frei = true
	var sk: float = o.get("sockel", 0.25)
	var wand: Color = o.get("wand", s.putz)
	var dach: Color = o.get("dach", s.dach)
	var holz: Color = s.holz
	var stein: Color = o.get("stein", s.stein)
	kasten(Vector3(w + 0.3, sk, d + 0.3), 0, sk * 0.5, 0, stein)
	kasten(Vector3(w + 0.44, sk * 0.45, d + 0.44), 0, sk * 0.225, 0, stein.darkened(0.1))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			kasten(Vector3(0.18, h, 0.18), sx * (w * 0.5 - 0.03), sk + h * 0.5, sz * (d * 0.5 - 0.03), holz)
	for sz in [-1.0, 1.0]:
		kasten(Vector3(w + 0.14, 0.16, 0.18), 0, sk + h - 0.08, sz * (d * 0.5 - 0.03), holz)
		kasten(Vector3(w + 0.14, 0.14, 0.18), 0, sk + 0.07, sz * (d * 0.5 - 0.03), holz)
	if stufe == 1:
		for sx in [-1.0, 1.0]:
			kasten(Vector3(0.18, 0.16, d), sx * (w * 0.5 - 0.03), sk + h - 0.08, 0, holz)
		kasten(Vector3(w, h * 0.45, d), 0, sk + h * 0.225, 0, wand)
		sparren(w, d, sk + h, hr)
		_frei = war_frei
		return
	kasten(Vector3(w, h, d), 0, sk + h * 0.5, 0, wand)
	var giebel: Color = o.get("giebel", wand)
	keil(Vector3(d, hr, w), 0, sk + h + hr * 0.5, 0, giebel, Vector3(0, PI * 0.5, 0))
	satteldach(w, d, sk + h, hr, dach, o.get("ueber", 0.3))
	var vorn := d * 0.5 + 0.02
	if o.get("fachwerk", false):
		kasten(Vector3(w, 0.12, 0.1), 0, sk + h * 0.5, vorn - 0.03, holz)
		var n := maxi(2, int(round(w / 1.2)))
		for k in range(1, n):
			kasten(Vector3(0.13, h, 0.1), -w * 0.5 + w * k / n, sk + h * 0.5, vorn - 0.03, holz)
		for sx in [-1.0, 1.0]:
			kasten(Vector3(0.1, 0.12, d), sx * (w * 0.5 + 0.01), sk + h * 0.5, 0, holz)
			kasten(Vector3(0.1, hr * 0.9, 0.13), sx * (w * 0.5 + 0.01), sk + h + hr * 0.45, 0, holz)
			# Kopfbänder: kurze Streben in den oberen Ecken der Vorderwand.
			kasten(Vector3(0.1, 0.62, 0.1), sx * (w * 0.5 - 0.3), sk + h - 0.3, vorn - 0.03, holz, Vector3(0, 0, sx * 0.78))
	if o.get("tuer") != null:
		tuer(o.tuer, sk, vorn, o.get("tor", 0.85), minf(1.75, h - 0.15), sk + h)
	var laeden: bool = o.get("laeden", wand == s.putz)
	var fy: float = o.get("fenster_y", sk + h * 0.62)
	var erstes := true
	for fx in o.get("fenster", []):
		fenster(fx, fy, vorn, 1.0, laeden)
		if erstes:
			# Ein Fenster auch an der Rückwand, damit das Haus von hinten nicht blind ist.
			fenster(-fx, fy, -vorn, -1.0, false)
			erstes = false
	if o.get("kamin") != null:
		var kp: Vector2 = o.kamin
		var oben := sk + h + hr + 0.45
		var unten := sk + h
		kasten(Vector3(0.48, oben - unten, 0.48), kp.x, (oben + unten) * 0.5, kp.y, s.stein.darkened(0.14))
		kaminkopf(kp.x, oben, kp.y)
	_frei = war_frei


## Haus mit dem Giebel nach vorn (First entlang Z): w Breite der Giebelwand, d Tiefe. Optionen wie haus(); Tür und
## Fenster setzt man selbst an die Giebelwand (z = d / 2 + 0.02). kamin steht im Bezug des gedrehten Hauses:
## Vector2(a, b) landet bei x = b, z = -a.
func giebelhaus(w: float, d: float, h: float, hr: float, o := {}) -> void:
	var p := o.duplicate()
	p["tuer"] = null
	p.erase("fenster")
	auf(at(0, 0, 0, Vector3(0, PI * 0.5, 0)))
	haus(d, w, h, hr, p)
	zu()


## Offener Schuppen (First entlang X): Pfosten auf Steinen, Rähm, Kopfbänder und Satteldach, keine Wände. Kümmert
## sich selbst um die Bau-Zustände. o: dach, ueber, mitte (Pfosten auch in der Mitte der Längsseiten), rueckwand
## (Farbe einer halbhohen Bretterwand hinten).
func schuppen(w: float, d: float, h: float, hr: float, o := {}) -> void:
	if stufe == 0:
		return
	var war_frei := _frei
	_frei = true
	var holz: Color = s.holz
	var xs: Array[float] = [-1.0, 1.0]
	if o.get("mitte", w > 3.2):
		xs = [-1.0, 0.0, 1.0]
	var px := w * 0.5 - 0.08
	var pz := d * 0.5 - 0.08
	for sx in xs:
		for sz in [-1.0, 1.0]:
			kasten(Vector3(0.16, h, 0.16), sx * px, h * 0.5, sz * pz, holz)
			kasten(Vector3(0.32, 0.12, 0.32), sx * px, 0.06, sz * pz, STEIN.darkened(0.1))
			if stufe == 2 and sx != 0.0:
				kasten(Vector3(0.09, 0.56, 0.09), sx * (px - 0.2), h - 0.32, sz * pz, holz, Vector3(0, 0, sx * 0.78))
	for sz in [-1.0, 1.0]:
		kasten(Vector3(w + 0.1, 0.14, 0.16), 0, h - 0.07, sz * pz, holz)
	for sx in [-1.0, 1.0]:
		kasten(Vector3(0.14, 0.12, d), sx * px, h - 0.2, 0, holz)
	if stufe == 1:
		sparren(w, d, h, hr)
	else:
		satteldach(w, d, h, hr, o.get("dach", s.dach), o.get("ueber", 0.3), 0.12)
		if o.get("rueckwand") != null:
			var wand: Color = o.rueckwand
			kasten(Vector3(w - 0.16, h * 0.62, 0.07), 0, h * 0.31, -pz, wand)
			var n := maxi(2, int(round(w / 0.5)))
			for k in range(1, n):
				kasten(Vector3(0.035, h * 0.62, 0.09), -w * 0.5 + w * k / n, h * 0.31, -pz, wand.darkened(0.18))
	_frei = war_frei


## Fenster an einer runden oder seitlichen Wand: um die Hochachse gedreht (winkel 0 = vorn), abstand von der Mitte.
func fenster_um(winkel: float, fy: float, abstand: float, laeden := false, fx := 0.0) -> void:
	auf(at(0, 0, 0, Vector3(0, winkel, 0)))
	fenster(fx, fy, abstand, 1.0, laeden)
	zu()


## Tür an einer Wand mit Blick nach +Z: Rahmen, Blatt mit Bretterfugen, Eisenbändern und Knauf, Sturz, zwei Stufen.
## sk = Unterkante (Sockelhöhe), traufe = Höhe, unter der der Sturz bleiben muss. Breite Tore haben zwei Flügel.
func tuer(tx: float, sk: float, vorn: float, tb: float, th: float, traufe: float) -> void:
	var holz: Color = s.holz
	kasten(Vector3(tb + 0.2, th + 0.1, 0.1), tx, sk + (th + 0.1) * 0.5, vorn, holz)
	kasten(Vector3(tb, th, 0.14), tx, sk + th * 0.5, vorn, holz.darkened(0.28))
	var fugen := 2 if tb < 1.1 else 3
	for k in range(1, fugen + 1):
		var mitte := tb >= 1.1 and k == 2
		kasten(Vector3(0.05 if mitte else 0.03, th - 0.06, 0.15), tx - tb * 0.5 + tb * k / (fugen + 1.0), sk + th * 0.5, vorn, holz.darkened(0.44))
	for t in [0.24, 0.74]:
		kasten(Vector3(tb * 0.94, 0.07, 0.16), tx, sk + th * t, vorn, EISEN.darkened(0.12))
	kugel(0.05, tx + (tb * 0.32 if tb < 1.1 else 0.1), sk + th * 0.5, vorn + 0.09, GOLD, Vector3.ONE, 5, 2)
	# Der Sturz bleibt unter der Dachschräge, auch wenn die Tür bis fast unter die Traufe reicht.
	kasten(Vector3(tb + 0.42, 0.13, 0.15), tx, minf(sk + th + 0.11, traufe - 0.24), vorn, holz.lightened(0.08))
	kasten(Vector3(tb + 0.5, 0.12, 0.5), tx, sk * 0.5, vorn + 0.3, STEIN.darkened(0.08))
	kasten(Vector3(tb + 0.86, 0.06, 0.8), tx, 0.03, vorn + 0.42, STEIN.darkened(0.16))


## Kopf eines Kamins bei (x, oben, z): abgesetzter Kragen, Deckplatte und zwei Tonrohre.
func kaminkopf(x: float, oben: float, z: float) -> void:
	kasten(Vector3(0.56, 0.1, 0.56), x, oben - 0.16, z, s.stein.darkened(0.22))
	kasten(Vector3(0.62, 0.12, 0.62), x, oben, z, s.stein.darkened(0.24))
	for sx in [-1.0, 1.0]:
		walze(0.07, 0.09, 0.24, x + sx * 0.13, oben + 0.18, z, ZIEGEL.darkened(0.08), 6)
		walze(0.05, 0.05, 0.02, x + sx * 0.13, oben + 0.3, z, DUNKEL, 6)


## Fenster an der Vorderwand (seite = 1) oder Rückwand (seite = -1): Rahmen, Scheibe, Kreuz, Sims und Sturz, auf
## Wunsch Läden in Volksfarbe.
func fenster(fx: float, fy: float, z: float, seite: float, laeden: bool) -> void:
	var holz: Color = s.holz
	kasten(Vector3(0.66, 0.7, 0.08), fx, fy, z, holz)
	kasten(Vector3(0.5, 0.54, 0.1), fx, fy, z, FENSTER)
	kasten(Vector3(0.05, 0.54, 0.12), fx, fy, z, holz)
	kasten(Vector3(0.5, 0.05, 0.12), fx, fy + 0.04, z, holz)
	kasten(Vector3(0.8, 0.07, 0.2), fx, fy - 0.385, z + seite * 0.03, holz.lightened(0.14))
	kasten(Vector3(0.76, 0.07, 0.13), fx, fy + 0.385, z, holz.lightened(0.06))
	if laeden:
		for sx in [-1.0, 1.0]:
			kasten(Vector3(0.2, 0.68, 0.06), fx + sx * 0.44, fy, z + seite * 0.01, s.akzent.darkened(0.06))
			kasten(Vector3(0.2, 0.04, 0.07), fx + sx * 0.44, fy + 0.2, z + seite * 0.01, s.akzent.darkened(0.3))
			kasten(Vector3(0.2, 0.04, 0.07), fx + sx * 0.44, fy - 0.2, z + seite * 0.01, s.akzent.darkened(0.3))


## Fertiges Modell: eine Fläche, Farben an den Ecken.
func mesh() -> ArrayMesh:
	_st.generate_normals()
	return _st.commit()
