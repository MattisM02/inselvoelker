extends RefCounted
## Abbau- und Arbeits-Bewegungen der Insulaner: Holzen, Hacken, Graben, Ernten, Scheren, Hämmern, Tragen.
##
## Anders als die übrigen Tätigkeiten entstehen sie nicht aus Gelenkwinkeln, sondern aus dem, was man sieht:
## der Bahn des Werkzeugs, dem Becken, dem Rumpf und den Füßen am Boden. Arme und Beine rechnet ein Zwei-Glieder-
## Löser dazu. So bleiben die Füße stehen, beide Hände am Stiel, und der Schlag endet genau am Treffpunkt.
## Gerechnet wird einmal je Tätigkeit (64 Stützstellen), danach liest fig_posen.gd nur noch ab.
##
## Raum der Figur: +Z vorn, +X links (die rechte Hand liegt bei -X), Meter.
## Tabellen: Zeilen aus [Phase 0..1, Art, {Größe: Wert}]. Art beschreibt die Ankunft an der Zeile:
##   0 weich, 1 beschleunigt (harter Halt: der Aufprall), 2 gebremst (ausschwingen), 3 gleichmäßig.
## Eine Größe gilt von ihrer letzten Zeile bis zur nächsten; steht sie nur einmal da, ist sie fest.

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")

const WEICH := 0
const HART := 1
const AUS := 2
const GLEICH := 3

const N := P.PROBEN
## Fußspitze (um sie hebt sich die Ferse) und Knöchel in der Ruhepose, je Seite gespiegelt.
const BALLEN := Vector3(0.11, 0.0, 0.17)
const KNOECHEL := Vector3(0.11, 0.08, 0.0)
const FERSE_Z := -0.095

static var _folgen := {}
static var _spuren := {}
static var _mess := {}
static var _messung := {}


## Pose der Tätigkeit nr zum Takt t (0..1): zwischen zwei Stützstellen gemischt wie im Shader.
static func pose(nr: int, t: float, p: FigRig.Pose) -> void:
	var f := folge(nr)
	var x := fposmod(t, 1.0) * N
	var a := mini(int(x), N - 1)
	var b := (a + 1) % N
	var w := x - a
	var pa: FigRig.Pose = f[a]
	var pb: FigRig.Pose = f[b]
	if w < 0.0001:
		for j in p.d.size():
			p.d[j] = pa.d[j]
	else:
		for j in p.d.size():
			p.d[j] = Quaternion.from_euler(pa.d[j]).slerp(Quaternion.from_euler(pb.d[j]), w).get_euler()
	p.ort = pa.ort.lerp(pb.ort, w)
	p.wz = pa.wz


## Alle Stützstellen einer Tätigkeit (einmal gerechnet).
static func folge(nr: int) -> Array:
	if _folgen.has(nr):
		return _folgen[nr]
	var f: Array = []
	_mess = {}
	for s in N:
		var p := FigRig.Pose.new(P.GELENKE.size())
		_stelle(nr, float(s) / N, p)
		P.erde(p)
		f.append(p)
	_folgen[nr] = f
	_messung[nr] = _mess
	return f


## Wie gut der Löser die Tätigkeit traf: größte Abstände in Metern (Hände zum Ziel, Füße zum Standort).
## Für den Test und zum Einrichten neuer Bewegungen.
static func messung(nr: int) -> Dictionary:
	folge(nr)
	return _messung[nr]


static func _merke(name: String, wert: float) -> void:
	_mess[name] = maxf(float(_mess.get(name, 0.0)), wert)


# --- Tabellen lesen -----------------------------------------------------------------

static func _spur(schluessel: String, zeilen: Array) -> Dictionary:
	if _spuren.has(schluessel):
		return _spuren[schluessel]
	var spuren := {}
	for zeile in zeilen:
		for name in zeile[2]:
			if not spuren.has(name):
				spuren[name] = []
			var wert: Variant = zeile[2][name]
			if _richtung(name):
				wert = (wert as Vector3).normalized()
			(spuren[name] as Array).append([float(zeile[0]), wert, int(zeile[1])])
	_spuren[schluessel] = spuren
	return spuren


static func _richtung(name: String) -> bool:
	return name.begins_with("stiel") or name.begins_with("schneide")


## Alle Größen einer Tabelle zur Phase t.
static func werte(schluessel: String, zeilen: Array, t: float) -> Dictionary:
	var spuren := _spur(schluessel, zeilen)
	var aus := {}
	for name in spuren:
		aus[name] = _lies(spuren[name], t, _richtung(name))
	return aus


static func _lies(k: Array, t: float, kugel: bool) -> Variant:
	var n := k.size()
	if n == 1:
		return k[0][1]
	var i := 0
	while i < n and float(k[i][0]) <= t:
		i += 1
	var a: Array = k[(i - 1 + n) % n]
	var b: Array = k[i % n]
	var ta := float(a[0]) - (1.0 if i == 0 else 0.0)
	var tb := float(b[0]) + (1.0 if i == n else 0.0)
	var w := clampf((t - ta) / maxf(tb - ta, 0.00001), 0.0, 1.0)
	match int(b[2]):
		WEICH:
			w = w * w * (3.0 - 2.0 * w)
		HART:
			w = w * w
		AUS:
			w = 1.0 - (1.0 - w) * (1.0 - w)
	if kugel:
		return (a[1] as Vector3).slerp(b[1], w)
	return lerp(a[1], b[1], w)


# --- Löser --------------------------------------------------------------------------

static var _rig := {"gelenke": P.GELENKE}


static func _xf(p: FigRig.Pose, gelenk: int) -> Transform3D:
	return FigRig._kette(_rig, p, gelenk)


## Zwei Glieder (Oberarm + Unterarm, Schenkel + Schienbein) so drehen, dass ihr Ende am Ziel liegt.
## beuge: +1 Knie, -1 Ellbogen. dreh: Drehung des oberen Glieds um seine Längsachse (wohin Knie/Ellbogen zeigt).
## Gibt zurück, wie weit das Ende vom Ziel bleibt (0, wenn es reicht).
static func _glied(p: FigRig.Pose, ober: int, unter: int, ende: Vector3, ziel: Vector3, beuge: float, dreh: float, tief := -PI) -> float:
	var ex := _xf(p, int(P.GELENKE[ober][1]))
	var o0: Vector3 = P.GELENKE[ober][2]
	var u0: Vector3 = P.GELENKE[unter][2]
	var d: Vector3 = ex.basis.inverse() * (ziel - ex * o0)
	d = Basis(Vector3.UP, -dreh) * d
	var l1 := (o0 - u0).length()
	var l2 := (u0 - ende).length()
	var lang := clampf(d.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.004)
	var rest := absf(d.length() - lang)
	d = d.normalized() * lang
	var beta := acos(clampf((lang * lang - l1 * l1 - l2 * l2) / (2.0 * l1 * l2), -1.0, 1.0)) * beuge
	var qy := -l1 - l2 * cos(beta)
	var qz := -l2 * sin(beta)
	var gamma := asin(clampf(d.x / maxf(-qy, 0.001), -1.0, 1.0))
	var alpha := wrapf(atan2(d.z, d.y) - atan2(qz, qy * cos(gamma)), tief, tief + TAU)
	p.d[ober] = Vector3(alpha, dreh, gamma)
	p.d[unter] = Vector3(beta, 0, 0)
	return rest


## Bein: Der Fuß steht bei `ort` (x, Höhe über dem Boden, z), zeigt nach `gier`; kipp > 0 hebt die Ferse (der Fuß
## rollt über die Spitze), kipp < 0 hebt die Spitze (er steht auf der Ferse).
static func _bein(p: FigRig.Pose, seite: float, ort: Vector3, gier: float, kipp := 0.0) -> float:
	var fuss := Basis.from_euler(Vector3(kipp, gier, 0))
	var dreh_z := BALLEN.z if kipp >= 0.0 else FERSE_Z
	var punkt := ort + Basis(Vector3.UP, gier) * Vector3(0, 0, dreh_z)
	var knoechel := punkt + fuss * Vector3(0, KNOECHEL.y, -dreh_z)
	var b := P.BL if seite > 0.0 else P.BR
	var s := P.SL if seite > 0.0 else P.SR
	var f := P.FL if seite > 0.0 else P.FR
	var rest := _glied(p, b, s, Vector3(seite * KNOECHEL.x, KNOECHEL.y, 0), knoechel, 1.0, gier - (p.d[P.W] as Vector3).y)
	p.d[f] = (_xf(p, s).basis.inverse() * fuss).get_euler()
	return rest


## Arm: Handgelenk an `ziel`. ell dreht den Ellbogen zusätzlich nach außen (rechts < 0, links > 0).
static func _arm(p: FigRig.Pose, seite: float, ziel: Vector3, ell := 0.0) -> float:
	var o := P.OL if seite > 0.0 else P.OR
	var u := P.UL if seite > 0.0 else P.UR
	var ex := _xf(p, P.R)
	var d: Vector3 = ex.basis.inverse() * (ziel - ex * (P.GELENKE[o][2] as Vector3))
	var dreh := clampf(atan2(d.x, maxf(d.z, 0.0) + 0.15), -1.3, 1.3) + ell
	return _glied(p, o, u, Vector3(seite * P.SCHULTER, 0.56, 0), ziel, -1.0, dreh, -PI - 0.6)


static func _hand(p: FigRig.Pose, seite: float) -> Vector3:
	return _xf(p, P.UL if seite > 0.0 else P.UR) * Vector3(seite * P.SCHULTER, 0.56, 0)


## Werkzeug in der rechten Hand: der Stiel zeigt nach `stiel`, die Schneide (im Mesh -Y) nach `schneide`.
static func _werkzeug(p: FigRig.Pose, stiel: Vector3, schneide: Vector3) -> void:
	var z := stiel.normalized()
	var y := -(schneide - z * schneide.dot(z)).normalized()
	var soll := Basis(y.cross(z), y, z)
	p.d[P.HR] = (_xf(p, P.UR).basis.inverse() * soll).get_euler()


## Der Kopf schaut zum Ziel (anteil 0..1), so weit der Hals es hergibt.
static func _blick(p: FigRig.Pose, ziel: Vector3, anteil := 0.85, dazu := Vector3.ZERO) -> void:
	var ex := _xf(p, P.R)
	var d: Vector3 = ex.basis.inverse() * (ziel - ex * Vector3(0, 1.3, 0))
	var gier := clampf(atan2(d.x, d.z), -1.15, 1.15)
	var nick := clampf(atan2(-d.y, Vector2(d.x, d.z).length()), -0.5, 0.75)
	p.d[P.K] = Vector3(nick, gier, 0) * anteil + dazu


## Die ganze Figur aus Körper- (k) und Werkzeug-Größen (w) stellen.
##   k: becken (Versatz), gier (Becken dreht), roll, rumpf (Euler), fl/fr (Fuß: x, Höhe, z), fl_g/fr_g (Fußrichtung),
##      fl_k/fr_k (Ferse heben), blick (Ziel der Augen), kopf (Euler dazu)
##   w: hand (rechtes Handgelenk), stiel, schneide, griff (linke Hand: Abstand am Stiel) oder links (freies Ziel),
##      ell_r, ell_l (Ellbogen nach außen)
static func _figur(p: FigRig.Pose, wz: int, k: Dictionary, w: Dictionary) -> void:
	p.wz = wz
	p.ort = k.becken
	p.d[P.W] = Vector3(0, k.get("gier", 0.0), k.get("roll", 0.0))
	p.d[P.R] = k.rumpf
	_merke("bein_l", _bein(p, 1.0, k.fl, k.get("fl_g", 0.0), k.get("fl_k", 0.0)))
	_merke("bein_r", _bein(p, -1.0, k.fr, k.get("fr_g", 0.0), k.get("fr_k", 0.0)))
	_merke("hand_r", _arm(p, -1.0, w.hand, w.get("ell_r", 0.0)))
	var stiel: Vector3 = w.get("stiel", Vector3(0, 0, 1))
	_werkzeug(p, stiel, w.get("schneide", Vector3(0, -1, 0)))
	var links: Vector3
	if w.has("links"):
		links = w.links
	else:
		# Die Linke fasst den Stiel im Abstand `griff` von der Rechten; reicht der Arm nicht, rutscht sie näher.
		var rechts := _hand(p, -1.0)
		var schulter := _xf(p, P.R) * (P.GELENKE[P.OL][2] as Vector3)
		var griff := float(w.get("griff", 0.2))
		links = rechts + stiel.normalized() * griff
		for i in 6:
			if links.distance_to(schulter) <= 0.452 or absf(griff) <= 0.1:
				break
			griff = move_toward(griff, 0.0, 0.03)
			links = rechts + stiel.normalized() * griff
	_merke("hand_l", _arm(p, 1.0, links, w.get("ell_l", 0.0)))
	if k.has("blick"):
		_blick(p, k.blick, k.get("blick_w", 0.85), k.get("kopf", Vector3.ZERO))
	else:
		p.d[P.K] = k.get("kopf", Vector3.ZERO)


## Tabellen je Tätigkeit: Werkzeug, Körper, Werkzeugbahn, eigene Zeit des Werkzeugs (oder leer).
static func _tafel(nr: int) -> Array:
	match nr:
		P.AXT:
			return [P.WZ_AXT, AXT_K, AXT_W, AXT_U]
		P.HACKE:
			return [P.WZ_HACKE, HACKE_K, HACKE_W, HACKE_U]
		P.SPATEN:
			return [P.WZ_SPATEN, SPATEN_K, SPATEN_W, []]
		P.SICHEL:
			return [P.WZ_SICHEL, SICHEL_K, SICHEL_W, []]
		P.SCHERE:
			return [P.WZ_SCHERE, SCHERE_K, SCHERE_W, []]
		P.HAMMER:
			return [P.WZ_HAMMER, HAMMER_K, HAMMER_W, []]
	return []


static func _stelle(nr: int, t: float, p: FigRig.Pose) -> void:
	if nr == P.TRAGEN:
		_tragen(t, p)
		return
	var tafel := _tafel(nr)
	var name: String = P.NAMEN[nr]
	var u := t
	if not (tafel[3] as Array).is_empty():
		u = werte(name + "_u", tafel[3], t).u
	var k := werte(name + "_k", tafel[1], t)
	var w := werte(name + "_w", tafel[2], u)
	if nr == P.SCHERE:
		# Schnippeln: zu jedem Schnitt zuckt die Schere kurz vor und dreht sich um den Griff.
		var zuck := 0.0
		for e in P.EREIGNISSE[P.SCHERE]:
			if str(e[1]) == "schnitt":
				zuck += FigRig.puls(t, float(e[0]) - 0.022, float(e[0]), float(e[0]) + 0.03)
		w.hand = (w.hand as Vector3) + (w.stiel as Vector3).normalized() * 0.03 * zuck
		w.schneide = (w.schneide as Vector3).rotated((w.stiel as Vector3).normalized(), 0.5 * zuck)
	_figur(p, tafel[0], k, w)


# --- Holzen -------------------------------------------------------------------------
# Der Holzfäller steht schräg vor dem Stamm, der rechte Fuß vorn. Er holt über die linke Schulter aus, verlagert
# das Gewicht nach hinten, dreht dann aus Hüfte und Rumpf in den Schlag und fällt mit dem Gewicht auf den
# vorderen Fuß. Die Axt bleibt im Holz stecken (36/64), federt kurz, er atmet, hebelt sie frei und holt neu aus.

## Eigene Zeit des Werkzeugs: Der Schlag (ab 0,445) beschleunigt bis zum Aufprall bei 0,5625.
const AXT_U: Array = [
	[0.0, GLEICH, {"u": 0.0}], [0.4, GLEICH, {"u": 0.4}], [0.445, GLEICH, {"u": 0.47}], [0.5625, HART, {"u": 0.5625}],
	[1.0, GLEICH, {"u": 1.0}],
]
const AXT_K: Array = [
	[0.0, WEICH, {
		"becken": Vector3(0.0, -0.025, 0.0), "gier": 0.4, "rumpf": Vector3(0.1, 0.1, 0.0),
		"fl": Vector3(0.2, 0, -0.12), "fl_g": 0.6, "fr": Vector3(-0.17, 0, 0.14), "fr_g": 0.2,
		"fl_k": 0.0, "fr_k": 0.0, "blick": Vector3(0.05, 0.55, 0.9),
	}],
	[0.4, WEICH, {"becken": Vector3(0.075, -0.025, -0.055), "gier": 0.56, "rumpf": Vector3(-0.1, 0.62, 0.05), "fr_k": 0.22}],
	[0.44, WEICH, {"becken": Vector3(0.06, -0.02, -0.04), "gier": 0.52, "rumpf": Vector3(-0.1, 0.64, 0.05), "fr_k": 0.12}],
	[0.5625, GLEICH, {"becken": Vector3(-0.06, -0.075, 0.05), "gier": 0.25, "rumpf": Vector3(0.2, -0.35, -0.04), "fr_k": 0.0, "fl_k": 0.3}],
	[0.6, AUS, {"becken": Vector3(-0.07, -0.09, 0.06), "gier": 0.23, "rumpf": Vector3(0.25, -0.38, -0.04), "fl_k": 0.34}],
	[0.69, WEICH, {"becken": Vector3(-0.06, -0.075, 0.05), "gier": 0.25, "rumpf": Vector3(0.21, -0.35, -0.04), "fl_k": 0.3}],
	[0.82, WEICH, {"becken": Vector3(-0.02, -0.04, 0.03), "gier": 0.33, "rumpf": Vector3(0.17, -0.1, 0.0), "fl_k": 0.08}],
]
const AXT_W: Array = [
	[0.0, WEICH, {"hand": Vector3(0.03, 0.825, 0.27), "stiel": Vector3(0.645, 0.56, -0.53), "schneide": Vector3(0.3, 0.3, 0.9), "griff": 0.3}],
	[0.4, AUS, {"hand": Vector3(0.27, 1.07, 0.02), "stiel": Vector3(-0.17, 0.66, -0.74), "schneide": Vector3(0.6, 0.5, 0.6), "griff": 0.34}],
	[0.47, WEICH, {"hand": Vector3(0.26, 1.07, 0.03), "stiel": Vector3(-0.24, 0.58, -0.78), "schneide": Vector3(0.6, 0.5, 0.6), "griff": 0.34}],
	[0.52, GLEICH, {"hand": Vector3(0.06, 0.93, 0.34), "stiel": Vector3(0.85, 0.5, -0.1), "schneide": Vector3(-0.1, 0.1, 0.95), "griff": 0.26}],
	[0.5625, GLEICH, {"hand": Vector3(-0.05, 0.78, 0.42), "stiel": Vector3(0.557, -0.39, 0.733), "schneide": Vector3(-0.77, -0.59, 0.27), "griff": 0.13}],
	[0.578, GLEICH, {"hand": Vector3(-0.045, 0.795, 0.41), "stiel": Vector3(0.557, -0.43, 0.733)}],
	[0.594, GLEICH, {"hand": Vector3(-0.052, 0.775, 0.422), "stiel": Vector3(0.557, -0.375, 0.733)}],
	[0.625, AUS, {"hand": Vector3(-0.05, 0.78, 0.42), "stiel": Vector3(0.557, -0.39, 0.733), "schneide": Vector3(-0.77, -0.59, 0.27), "griff": 0.13}],
	[0.72, WEICH, {"hand": Vector3(-0.05, 0.78, 0.42), "stiel": Vector3(0.557, -0.39, 0.733), "schneide": Vector3(-0.77, -0.59, 0.27), "griff": 0.13}],
	[0.78, WEICH, {"hand": Vector3(-0.03, 0.85, 0.36), "stiel": Vector3(0.557, -0.52, 0.72), "schneide": Vector3(-0.77, -0.59, 0.27), "griff": 0.13}],
	[0.88, WEICH, {"hand": Vector3(0.0, 0.84, 0.3), "stiel": Vector3(0.75, 0.1, 0.3), "schneide": Vector3(-0.3, -0.3, 0.9), "griff": 0.2}],
]


# --- Stein und Erz ------------------------------------------------------------------
# Die Spitzhacke kommt über die linke Schulter hoch, fällt in einer steilen Bahn auf den Fels (34/64), prallt ab,
# fällt zurück und bleibt liegen. Dann richtet sich der Hauer halb auf und atmet durch, ehe er neu ausholt.

const HACKE_U: Array = [
	[0.0, GLEICH, {"u": 0.0}], [0.36, GLEICH, {"u": 0.36}], [0.415, GLEICH, {"u": 0.44}], [0.53125, HART, {"u": 0.53125}],
	[1.0, GLEICH, {"u": 1.0}],
]
const HACKE_K: Array = [
	[0.0, WEICH, {
		"becken": Vector3(0.0, -0.03, 0.0), "gier": 0.25, "rumpf": Vector3(0.22, 0.1, 0.0),
		"fl": Vector3(0.17, 0, -0.1), "fl_g": 0.45, "fr": Vector3(-0.16, 0, 0.12), "fr_g": 0.05,
		"fl_k": 0.0, "fr_k": 0.0, "blick": Vector3(0.05, 0.25, 0.9),
	}],
	[0.36, WEICH, {"becken": Vector3(0.05, -0.015, -0.05), "gier": 0.38, "rumpf": Vector3(-0.14, 0.4, 0.04), "fr_k": 0.15}],
	[0.41, WEICH, {"becken": Vector3(0.04, -0.02, -0.045), "gier": 0.37, "rumpf": Vector3(-0.16, 0.42, 0.04), "fr_k": 0.1}],
	[0.53125, GLEICH, {"becken": Vector3(-0.03, -0.12, 0.03), "gier": 0.1, "rumpf": Vector3(0.6, -0.3, -0.02), "fr_k": 0.0, "fl_k": 0.25}],
	[0.57, AUS, {"becken": Vector3(-0.03, -0.135, 0.035), "gier": 0.09, "rumpf": Vector3(0.65, -0.32, -0.02), "fl_k": 0.28}],
	[0.66, WEICH, {"becken": Vector3(-0.02, -0.1, 0.02), "gier": 0.12, "rumpf": Vector3(0.5, -0.2, 0.0), "fl_k": 0.2}],
	[0.8, WEICH, {"becken": Vector3(0.0, -0.04, 0.0), "gier": 0.2, "rumpf": Vector3(0.24, 0.0, 0.0), "fl_k": 0.0}],
	[0.92, WEICH, {"becken": Vector3(0.0, -0.025, 0.0), "gier": 0.24, "rumpf": Vector3(0.18, 0.08, 0.0)}],
]
const HACKE_W: Array = [
	[0.0, WEICH, {"hand": Vector3(0.0, 0.76, 0.28), "stiel": Vector3(0.72, 0.3, 0.6), "schneide": Vector3(0, -1, 0.2), "griff": 0.24}],
	[0.36, AUS, {"hand": Vector3(0.2, 1.07, 0.12), "stiel": Vector3(0.3, 0.75, -0.55), "schneide": Vector3(0.2, 0.5, 0.85), "griff": 0.28}],
	[0.44, WEICH, {"hand": Vector3(0.21, 1.08, 0.1), "stiel": Vector3(0.28, 0.7, -0.62), "schneide": Vector3(0.2, 0.55, 0.8), "griff": 0.28}],
	[0.49, GLEICH, {"hand": Vector3(0.1, 1.0, 0.3), "stiel": Vector3(0.35, 0.9, 0.25), "schneide": Vector3(0, -0.25, 0.97), "griff": 0.2}],
	[0.53125, GLEICH, {"hand": Vector3(0.0, 0.64, 0.38), "stiel": Vector3(0.1, -0.15, 0.98), "schneide": Vector3(0, -0.99, -0.15), "griff": 0.11}],
	[0.555, AUS, {"hand": Vector3(0.0, 0.7, 0.37), "stiel": Vector3(0.1, 0.04, 0.99)}],
	[0.59, HART, {"hand": Vector3(0.0, 0.655, 0.38), "stiel": Vector3(0.1, -0.12, 0.98)}],
	[0.61, AUS, {"hand": Vector3(0.0, 0.67, 0.38), "stiel": Vector3(0.1, -0.08, 0.98)}],
	[0.66, WEICH, {"hand": Vector3(0.0, 0.67, 0.37), "stiel": Vector3(0.1, -0.11, 0.98), "schneide": Vector3(0, -0.99, -0.15), "griff": 0.12}],
	[0.8, WEICH, {"hand": Vector3(0.0, 0.76, 0.3), "stiel": Vector3(0.6, 0.15, 0.78), "schneide": Vector3(0, -1, 0.1), "griff": 0.2}],
]

# --- Lehm graben --------------------------------------------------------------------
# Spaten ansetzen und einstechen (11/64), den linken Fuß auf das Blatt stellen und es mit dem Gewicht tiefer
# treten (24/64), lockern, schwer anheben, zur Seite schwingen und abwerfen (50/64).

const SPATEN_K: Array = [
	[0.0, WEICH, {
		"becken": Vector3(0.0, -0.03, -0.02), "gier": 0.0, "rumpf": Vector3(0.3, -0.15, 0.0),
		"fl": Vector3(0.15, 0, 0.1), "fl_g": 0.1, "fr": Vector3(-0.16, 0, -0.08), "fr_g": -0.25,
		"fl_k": 0.0, "blick": Vector3(0.0, 0.0, 0.55),
	}],
	[0.1, WEICH, {"becken": Vector3(0.0, -0.02, -0.03), "rumpf": Vector3(0.24, -0.2, 0.0)}],
	[0.171875, GLEICH, {"becken": Vector3(0.0, -0.075, 0.0), "rumpf": Vector3(0.52, -0.3, 0.0)}],
	[0.2, AUS, {"becken": Vector3(0.0, -0.085, 0.0), "rumpf": Vector3(0.55, -0.3, 0.0), "fl": Vector3(0.15, 0, 0.1)}],
	[0.27, WEICH, {"becken": Vector3(-0.05, -0.06, -0.03), "rumpf": Vector3(0.46, -0.3, -0.05), "fl": Vector3(0.09, 0.2, 0.2)}],
	[0.31, WEICH, {"fl": Vector3(0.05, 0.17, 0.3), "fl_g": 0.0}],
	[0.375, HART, {"becken": Vector3(0.0, -0.1, 0.03), "rumpf": Vector3(0.56, -0.3, 0.0), "fl": Vector3(0.05, 0.05, 0.3)}],
	[0.4, AUS, {"becken": Vector3(0.0, -0.11, 0.03), "rumpf": Vector3(0.58, -0.3, 0.0)}],
	[0.44, WEICH, {"fl": Vector3(0.05, 0.05, 0.3), "fl_g": 0.0}],
	[0.48, WEICH, {"fl": Vector3(0.11, 0.1, 0.2)}],
	[0.52, WEICH, {"becken": Vector3(0.0, -0.09, -0.05), "rumpf": Vector3(0.4, -0.22, 0.0), "fl": Vector3(0.15, 0, 0.1), "fl_g": 0.1}],
	[0.58, WEICH, {"becken": Vector3(0.0, -0.1, -0.07), "rumpf": Vector3(0.34, -0.18, 0.0)}],
	[0.69, WEICH, {"becken": Vector3(0.0, -0.035, -0.03), "rumpf": Vector3(0.2, -0.05, 0.0), "blick": Vector3(0.0, 0.0, 0.55)}],
	[0.74, WEICH, {"becken": Vector3(0.02, -0.035, -0.03), "rumpf": Vector3(0.2, 0.18, 0.0), "blick": Vector3(-0.8, 0.1, 0.3)}],
	[0.78125, GLEICH, {"becken": Vector3(-0.04, -0.035, 0.0), "rumpf": Vector3(0.22, -0.5, -0.05)}],
	[0.83, AUS, {"becken": Vector3(-0.05, -0.035, 0.0), "rumpf": Vector3(0.22, -0.62, -0.05), "blick": Vector3(-0.8, 0.1, 0.3)}],
	[0.94, WEICH, {"becken": Vector3(0.0, -0.03, -0.02), "rumpf": Vector3(0.28, -0.18, 0.0), "blick": Vector3(0.0, 0.0, 0.55)}],
]
const SPATEN_W: Array = [
	[0.0, WEICH, {"hand": Vector3(0.0, 0.86, 0.25), "stiel": Vector3(0.0, -0.9, 0.44), "schneide": Vector3(0, -0.4, -1), "griff": 0.22}],
	[0.1, WEICH, {"hand": Vector3(0.0, 0.95, 0.2), "stiel": Vector3(0.0, -0.95, 0.3), "schneide": Vector3(0, -0.3, -1), "griff": 0.22}],
	[0.171875, HART, {"hand": Vector3(0.0, 0.78, 0.29), "stiel": Vector3(0.0, -0.97, 0.24), "schneide": Vector3(0, -0.25, -1), "griff": 0.22}],
	[0.19, AUS, {"hand": Vector3(0.0, 0.79, 0.287)}],
	[0.22, WEICH, {"hand": Vector3(0.0, 0.78, 0.29)}],
	[0.31, WEICH, {"hand": Vector3(0.0, 0.78, 0.29), "stiel": Vector3(0.0, -0.97, 0.24)}],
	[0.375, HART, {"hand": Vector3(0.0, 0.66, 0.32), "stiel": Vector3(0.0, -0.97, 0.24)}],
	[0.44, WEICH, {"hand": Vector3(0.0, 0.66, 0.32), "stiel": Vector3(0.0, -0.97, 0.24), "schneide": Vector3(0, -0.25, -1), "griff": 0.22}],
	[0.58, WEICH, {"hand": Vector3(0.0, 0.6, 0.14), "stiel": Vector3(0.0, -0.9, 0.44), "schneide": Vector3(0, -0.45, -1), "griff": 0.24}],
	[0.69, HART, {"hand": Vector3(0.02, 0.8, 0.12), "stiel": Vector3(0.25, -0.4, 0.88), "schneide": Vector3(0, -1, -0.4), "griff": 0.25}],
	[0.74, WEICH, {"hand": Vector3(0.06, 0.82, 0.1), "stiel": Vector3(0.45, -0.38, 0.8), "schneide": Vector3(0, -1, -0.4), "griff": 0.25}],
	[0.78125, HART, {"hand": Vector3(-0.08, 0.84, 0.2), "stiel": Vector3(-0.5, -0.2, 0.84), "schneide": Vector3(-0.5, -0.85, -0.3), "griff": 0.22}],
	[0.83, AUS, {"hand": Vector3(-0.1, 0.84, 0.2), "stiel": Vector3(-0.68, -0.25, 0.7), "schneide": Vector3(-0.75, -0.2, -0.6), "griff": 0.2}],
	[0.94, WEICH, {"hand": Vector3(0.0, 0.86, 0.24), "stiel": Vector3(0.0, -0.85, 0.52), "schneide": Vector3(0, -0.4, -1), "griff": 0.22}],
]

# --- Ernten -------------------------------------------------------------------------
# Tief gebückt: Die Linke fasst ein Büschel Halme, die Sichel holt rechts aus, zieht in einem flachen Bogen durch
# (26/64) und schwingt aus. Die Linke hebt das Büschel, dreht nach links und legt es ab (46/64).

const SICHEL_K: Array = [
	[0.0, WEICH, {
		"becken": Vector3(0.0, -0.18, -0.08), "gier": 0.0, "rumpf": Vector3(0.92, -0.1, 0.0),
		"fl": Vector3(0.17, 0, 0.12), "fl_g": 0.15, "fr": Vector3(-0.17, 0, -0.1), "fr_g": -0.3,
		"blick": Vector3(0.1, 0.3, 0.7),
	}],
	[0.25, WEICH, {"becken": Vector3(-0.02, -0.19, -0.08), "rumpf": Vector3(0.95, -0.25, 0.0)}],
	[0.40625, GLEICH, {"becken": Vector3(0.02, -0.18, -0.09), "rumpf": Vector3(0.9, 0.3, 0.0)}],
	[0.47, AUS, {"becken": Vector3(0.03, -0.17, -0.09), "rumpf": Vector3(0.86, 0.4, 0.0), "blick": Vector3(0.1, 0.3, 0.7)}],
	[0.62, WEICH, {"becken": Vector3(0.04, -0.12, -0.07), "rumpf": Vector3(0.6, 0.5, 0.06), "blick": Vector3(0.6, 0.1, 0.2)}],
	[0.72, WEICH, {"becken": Vector3(0.06, -0.2, -0.07), "rumpf": Vector3(0.8, 0.6, 0.12), "blick": Vector3(0.6, 0.1, 0.2)}],
	[0.86, WEICH, {"becken": Vector3(0.01, -0.16, -0.08), "rumpf": Vector3(0.84, 0.1, 0.0), "blick": Vector3(0.1, 0.3, 0.7)}],
]
const SICHEL_W: Array = [
	[0.0, WEICH, {"hand": Vector3(-0.2, 0.42, 0.42), "stiel": Vector3(-0.5, 0.0, 0.85), "schneide": Vector3(1, 0.1, 0.5), "links": Vector3(0.15, 0.5, 0.56)}],
	[0.25, WEICH, {"hand": Vector3(-0.27, 0.33, 0.5), "stiel": Vector3(-0.75, -0.05, 0.65), "schneide": Vector3(0.7, 0.0, 0.75), "links": Vector3(0.15, 0.5, 0.56)}],
	[0.3, WEICH, {"hand": Vector3(-0.27, 0.33, 0.5), "stiel": Vector3(-0.75, -0.05, 0.65), "schneide": Vector3(0.7, 0.0, 0.75)}],
	[0.40625, HART, {"hand": Vector3(0.0, 0.34, 0.4), "stiel": Vector3(-0.15, 0.0, 0.99), "schneide": Vector3(1, 0.0, 0.15), "links": Vector3(0.17, 0.52, 0.5)}],
	[0.47, AUS, {"hand": Vector3(0.02, 0.42, 0.3), "stiel": Vector3(0.3, 0.2, 0.93), "schneide": Vector3(0.95, 0.1, -0.3), "links": Vector3(0.17, 0.56, 0.46)}],
	[0.62, WEICH, {"hand": Vector3(-0.12, 0.58, 0.28), "stiel": Vector3(0.1, 0.1, 0.99), "schneide": Vector3(1, 0, 0), "links": Vector3(0.4, 0.5, 0.2)}],
	[0.72, WEICH, {"hand": Vector3(-0.1, 0.5, 0.3), "stiel": Vector3(0.0, 0.0, 1.0), "schneide": Vector3(1, 0, 0), "links": Vector3(0.42, 0.3, 0.12)}],
	[0.8, WEICH, {"links": Vector3(0.4, 0.45, 0.2)}],
	[0.9, WEICH, {"hand": Vector3(-0.18, 0.45, 0.4), "stiel": Vector3(-0.4, 0.0, 0.9), "schneide": Vector3(1, 0.1, 0.4), "links": Vector3(0.18, 0.52, 0.5)}],
]

# --- Schafe scheren -----------------------------------------------------------------
# Auf dem rechten Knie neben dem Schaf, der linke Fuß steht vorn. Die Linke hält das Tier, die Schere fährt in drei
# langen Zügen die Flanke entlang und schnippelt dabei; dann zieht die Linke das Vlies ab und legt es beiseite.

const SCHERE_K: Array = [
	[0.0, WEICH, {
		"becken": Vector3(0.0, -0.2, 0.0), "gier": 0.0, "rumpf": Vector3(0.42, -0.12, 0.0),
		"fl": Vector3(0.15, 0, 0.2), "fl_g": 0.1, "fr": Vector3(-0.13, 0.0, -0.47), "fr_g": 0.0, "fr_k": 1.25,
		"blick": Vector3(-0.1, 0.55, 0.5),
	}],
	[0.22, WEICH, {"rumpf": Vector3(0.44, 0.1, 0.0), "becken": Vector3(0.01, -0.2, 0.0)}],
	[0.27, WEICH, {"rumpf": Vector3(0.48, -0.12, 0.0), "becken": Vector3(0.0, -0.2, 0.0)}],
	[0.47, WEICH, {"rumpf": Vector3(0.5, 0.1, 0.0)}],
	[0.52, WEICH, {"rumpf": Vector3(0.54, -0.12, 0.0)}],
	[0.7, WEICH, {"rumpf": Vector3(0.56, 0.1, 0.0), "blick": Vector3(-0.1, 0.55, 0.5)}],
	[0.8, WEICH, {"rumpf": Vector3(0.4, 0.3, 0.05), "becken": Vector3(0.02, -0.19, -0.01), "blick": Vector3(0.5, 0.4, 0.2)}],
	[0.9, WEICH, {"rumpf": Vector3(0.38, 0.35, 0.05), "blick": Vector3(0.5, 0.3, 0.1)}],
]
const SCHERE_W: Array = [
	[0.0, WEICH, {"hand": Vector3(-0.24, 0.66, 0.26), "stiel": Vector3(0.75, -0.05, 0.66), "schneide": Vector3(0, -1, 0), "links": Vector3(0.2, 0.8, 0.5)}],
	[0.22, GLEICH, {"hand": Vector3(0.0, 0.68, 0.3), "stiel": Vector3(0.8, 0.0, 0.6)}],
	[0.27, WEICH, {"hand": Vector3(-0.24, 0.58, 0.27), "stiel": Vector3(0.75, -0.05, 0.66)}],
	[0.47, GLEICH, {"hand": Vector3(0.0, 0.6, 0.31), "stiel": Vector3(0.8, 0.0, 0.6)}],
	[0.52, WEICH, {"hand": Vector3(-0.24, 0.5, 0.28), "stiel": Vector3(0.75, -0.05, 0.66)}],
	[0.7, GLEICH, {"hand": Vector3(0.0, 0.52, 0.32), "stiel": Vector3(0.8, 0.0, 0.6), "links": Vector3(0.2, 0.8, 0.5)}],
	[0.76, WEICH, {"hand": Vector3(-0.2, 0.6, 0.2), "stiel": Vector3(0.6, 0.3, 0.74), "links": Vector3(0.1, 0.66, 0.5)}],
	[0.84, WEICH, {"links": Vector3(0.3, 0.7, 0.3)}],
	[0.92, WEICH, {"hand": Vector3(-0.22, 0.64, 0.22), "stiel": Vector3(0.7, 0.1, 0.7), "links": Vector3(0.42, 0.36, 0.1)}],
]

# --- Bauen --------------------------------------------------------------------------
# Die Linke hält das Werkstück, die Rechte schlägt aus Ellbogen und Handgelenk: ein fester Schlag (16/64), ein
# zweiter, leichterer (38/64), dann ein kurzes Absetzen und Nachfassen.

const HAMMER_K: Array = [
	[0.0, WEICH, {
		"becken": Vector3(0.0, -0.03, 0.0), "gier": 0.1, "rumpf": Vector3(0.14, 0.05, 0.0),
		"fl": Vector3(0.14, 0, 0.1), "fl_g": 0.2, "fr": Vector3(-0.14, 0, -0.06), "fr_g": -0.15,
		"blick": Vector3(-0.1, 0.9, 0.5),
	}],
	[0.16, WEICH, {"becken": Vector3(0.0, -0.022, -0.01), "rumpf": Vector3(0.1, 0.12, 0.0)}],
	[0.25, GLEICH, {"becken": Vector3(0.0, -0.045, 0.01), "rumpf": Vector3(0.22, -0.02, 0.0)}],
	[0.29, AUS, {"becken": Vector3(0.0, -0.05, 0.012), "rumpf": Vector3(0.24, -0.03, 0.0)}],
	[0.5, WEICH, {"becken": Vector3(0.0, -0.028, -0.005), "rumpf": Vector3(0.13, 0.09, 0.0)}],
	[0.59375, GLEICH, {"becken": Vector3(0.0, -0.04, 0.008), "rumpf": Vector3(0.2, 0.0, 0.0)}],
	[0.63, AUS, {"becken": Vector3(0.0, -0.043, 0.01), "rumpf": Vector3(0.21, -0.01, 0.0)}],
	[0.8, WEICH, {"becken": Vector3(0.0, -0.03, 0.0), "rumpf": Vector3(0.15, 0.04, 0.0)}],
]
const HAMMER_W: Array = [
	[0.0, WEICH, {"hand": Vector3(-0.1, 1.02, 0.16), "stiel": Vector3(0.05, 0.2, 0.97), "schneide": Vector3(0, -1, 0.2), "links": Vector3(0.1, 0.86, 0.37)}],
	[0.15, AUS, {"hand": Vector3(-0.2, 1.12, 0.2), "stiel": Vector3(-0.5, 0.75, 0.3), "schneide": Vector3(0.2, -0.3, 0.9)}],
	[0.19, WEICH, {"hand": Vector3(-0.2, 1.13, 0.19), "stiel": Vector3(-0.54, 0.75, 0.24), "schneide": Vector3(0.2, -0.25, 0.92)}],
	[0.25, HART, {"hand": Vector3(-0.067, 0.99, 0.16), "stiel": Vector3(0.05, 0.0, 1.0), "schneide": Vector3(0, -1, 0)}],
	[0.275, AUS, {"hand": Vector3(-0.07, 1.03, 0.15), "stiel": Vector3(0.05, 0.14, 0.99), "schneide": Vector3(0, -1, 0.14)}],
	[0.34, WEICH, {"hand": Vector3(-0.07, 1.02, 0.15), "stiel": Vector3(0.05, 0.1, 0.99), "schneide": Vector3(0, -1, 0.1)}],
	[0.5, AUS, {"hand": Vector3(-0.17, 1.08, 0.2), "stiel": Vector3(-0.35, 0.7, 0.6), "schneide": Vector3(0.1, -0.6, 0.78)}],
	[0.53, WEICH, {"hand": Vector3(-0.17, 1.085, 0.195), "stiel": Vector3(-0.38, 0.72, 0.56), "schneide": Vector3(0.1, -0.56, 0.8)}],
	[0.59375, HART, {"hand": Vector3(-0.067, 0.99, 0.16), "stiel": Vector3(0.05, 0.0, 1.0), "schneide": Vector3(0, -1, 0), "links": Vector3(0.1, 0.86, 0.37)}],
	[0.615, AUS, {"hand": Vector3(-0.069, 1.015, 0.155), "stiel": Vector3(0.05, 0.08, 0.99), "schneide": Vector3(0, -1, 0.08)}],
	[0.68, WEICH, {"hand": Vector3(-0.07, 1.0, 0.16), "stiel": Vector3(0.05, 0.03, 1.0), "schneide": Vector3(0, -1, 0.03), "links": Vector3(0.1, 0.86, 0.37)}],
	[0.8, WEICH, {"hand": Vector3(-0.1, 0.98, 0.14), "stiel": Vector3(0.1, 0.1, 0.99), "schneide": Vector3(0, -1, 0.1), "links": Vector3(0.11, 0.88, 0.37)}],
	[0.9, WEICH, {"links": Vector3(0.1, 0.86, 0.37)}],
]


# --- Tragen -------------------------------------------------------------------------
# Schwerer Gang mit voller Kiepe: kurze Schritte, lange am Boden, weit vorgebeugt. Die Füße laufen im Raum der Figur
# genau mit dem Boden zurück, deshalb rutscht nichts, wenn der Takt aus dem Weg kommt (P.SCHRITT[P.TRAGEN]).
# Fersen setzen bei 0 (links) und 0,5 (rechts) auf; danach sackt das Becken, die Last wippt nach.

## Anteil des Durchlaufs, den ein Fuß am Boden bleibt.
const STAND := 0.62


static func _fuss_gang(phi: float, seite: float) -> Array:
	var weg: float = P.SCHRITT[P.TRAGEN]
	var halb := weg * STAND * 0.5
	var z := 0.0
	var hoch := 0.0
	var kipp := 0.0
	if phi < STAND:
		z = halb - weg * phi
		kipp = -0.22 * (1.0 - smoothstep(0.0, 0.07, phi)) + 0.5 * smoothstep(STAND - 0.17, STAND, phi)
	else:
		var s := (phi - STAND) / (1.0 - STAND)
		# Der Fuß löst sich mit der Bodengeschwindigkeit und setzt mit ihr wieder auf.
		var v := weg * (1.0 - STAND)
		var h00 := 2.0 * s * s * s - 3.0 * s * s + 1.0
		var h10 := s * s * s - 2.0 * s * s + s
		var h01 := -2.0 * s * s * s + 3.0 * s * s
		var h11 := s * s * s - s * s
		z = h00 * -halb + h10 * -v + h01 * halb + h11 * -v
		hoch = 0.075 * sin(PI * s) * sin(PI * s)
		kipp = lerpf(0.5, -0.22, smoothstep(0.0, 0.8, s))
	return [Vector3(seite * 0.105, hoch, z + 0.02), kipp]


static func _tragen(t: float, p: FigRig.Pose) -> void:
	p.wz = P.WZ_KIEPE
	var l := _fuss_gang(fposmod(t, 1.0), 1.0)
	var r := _fuss_gang(fposmod(t + 0.5, 1.0), -1.0)
	# Nach jedem Aufsetzen sackt das Becken ein und drückt sich über dem Standbein wieder hoch.
	var sack := 0.5 - 0.5 * cos(TAU * (2.0 * t - 0.14))
	p.ort = Vector3(0.04 * sin(TAU * (t - 0.06)), -0.1 + 0.035 * sack, 0.0)
	p.d[P.W] = Vector3(0, -0.1 * cos(TAU * t), 0.035 * sin(TAU * (t - 0.06)))
	p.d[P.R] = Vector3(0.36 + 0.035 * cos(TAU * (2.0 * t - 0.2)), 0.11 * cos(TAU * t), -0.07 * sin(TAU * (t - 0.06)))
	p.d[P.K] = Vector3(-0.16 - 0.03 * cos(TAU * (2.0 * t - 0.3)), -0.03 * cos(TAU * t), 0.03 * sin(TAU * (t - 0.06)))
	_merke("bein_l", _bein(p, 1.0, l[0], 0.1, l[1]))
	_merke("bein_r", _bein(p, -1.0, r[0], -0.1, r[1]))
	# Beide Hände an den Gurten; sie gehen mit dem Rumpf.
	var brust := _xf(p, P.R)
	_merke("hand_r", _arm(p, -1.0, brust * Vector3(-0.14, 0.94, 0.25), -0.3))
	_merke("hand_l", _arm(p, 1.0, brust * Vector3(0.14, 0.94, 0.25), 0.3))
	# Die Last hängt nach: Sie wippt nach jedem Aufsetzen und pendelt gegen die Schritte.
	p.d[P.LA] = Vector3(0.045 * sin(TAU * (2.0 * t - 0.33)), 0, -0.05 * sin(TAU * (t - 0.14)))
