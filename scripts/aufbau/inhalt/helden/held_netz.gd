extends RefCounted
## Meshes der vier Anführer. Gleiches Gerüst und gleiche Gelenke wie der Wächter (fig_netz.gd), darum laufen
## alle Tätigkeiten der Figuren-Bibliothek ohne Änderung. Je Volk ein Mesh, eine Schnittfarbe, Ursprung am Boden,
## Blick nach +Z. Der Held ist durch Umhang, Schulterschmuck, Helm- oder Hutzier und eine eigene Stabwaffe
## deutlich anders als ein Wächter (Silhouette: höher, breiter, mit Zier über dem Kopf).

const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")

const GOLD := Color("#d9b24f")
const WEISS := Color("#f0e8d4")
const PELZ := Color("#cdbfa6")
const MOOS := Color("#6f8a58")
const LAUB := Color("#8fa86a")
const ROST := Color("#9a5a3c")

static var _cache := {}


static func _t(st: SurfaceTool, mesh: Mesh, xf: Transform3D, col: Color, gelenk := 0, maske := 0.0) -> void:
	FigNetz.teil(st, mesh, xf, col, gelenk, maske)


## Umhang: hängt am Rumpf, von den Schultern bis zur Wade, hinten etwas länger als an den Seiten.
static func _umhang(st: SurfaceTool, col: Color, lang := 0.62, breit := 0.5) -> void:
	_t(st, FigNetz.box(breit, 0.1, 0.07), FigNetz.at(0, 1.07, -0.2, Vector3(0.12, 0, 0)), col.darkened(0.12), P.R)
	_t(st, FigNetz.box(breit - 0.04, lang * 0.55, 0.05), FigNetz.at(0, 1.07 - lang * 0.3, -0.24, Vector3(0.1, 0, 0)), col, P.R)
	_t(st, FigNetz.box(breit - 0.1, lang * 0.5, 0.05), FigNetz.at(0, 1.07 - lang * 0.7, -0.31, Vector3(0.18, 0, 0)), col.darkened(0.1), P.R)
	# Säume an den Kanten
	_t(st, FigNetz.box(breit - 0.1, 0.035, 0.06), FigNetz.at(0, 1.07 - lang * 0.95, -0.35, Vector3(0.18, 0, 0)), GOLD.darkened(0.15), P.R)


## Gemeinsamer Körper: Wams, Gürtel in Volksfarbe, Arme, Beine, Kopf ohne Haar.
static func _koerper(st: SurfaceTool, col: Color, wams: Color) -> void:
	FigNetz._beine(st, FigNetz.TROUSERS.darkened(0.12), FigNetz.BOOT)
	_t(st, FigNetz.cyl(0.21, 0.28, 0.56, 6), FigNetz.at(0, 0.8, 0), wams, P.R, FigNetz.MASKE_STOFF)
	_t(st, FigNetz.cyl(0.22, 0.25, 0.16, 6), FigNetz.at(0, 1.0, 0), wams.darkened(0.16), P.R)
	_t(st, FigNetz.cyl(0.1, 0.21, 0.05, 6), FigNetz.at(0, 1.1, 0), wams.darkened(0.3), P.R)
	_t(st, FigNetz.cyl(0.268, 0.282, 0.09, 6), FigNetz.at(0, 0.645, 0), col, P.R)
	_t(st, FigNetz.box(0.1, 0.09, 0.03), FigNetz.at(0, 0.645, 0.27), GOLD, P.R)
	FigNetz._arme(st, wams.lightened(0.04))
	FigNetz._kopf(st, false)


## Schild am linken Unterarm: Maße und Form je Volk. Mitte am Unterarm, nach außen (+X) gewölbt.
static func _rundschild(st: SurfaceTool, col: Color, r: float, dick: float, rand: Color, buckel: Color) -> void:
	var hoch := Vector3(0, 0, PI * 0.5)
	var sx := P.SCHULTER + 0.085
	_t(st, FigNetz.cyl(r, r, dick, 8), FigNetz.at(sx, 0.69, 0, hoch), rand, P.UL)
	_t(st, FigNetz.cyl(r - 0.045, r - 0.045, dick - 0.004, 8), FigNetz.at(sx + dick * 0.35, 0.69, 0, hoch), col, P.UL)
	_t(st, FigNetz.ball(0.075, 6, 2), FigNetz.at(sx + dick * 0.9, 0.69, 0), buckel, P.UL)


## Stab in der rechten Hand: Schaft nach +Z (wie der Speer des Wächters), Länge und Kopf je Volk.
static func _schaft(st: SurfaceTool, laenge: float, dicke: float, col: Color) -> Vector3:
	var h := Vector3(-P.SCHULTER, 0.56, 0)
	_t(st, FigNetz.cyl(dicke, dicke * 1.2, laenge, 5), FigNetz.at(h.x, h.y, 0.24, Vector3(PI * 0.5, 0, 0)), col, P.HR)
	return h


static func _fuss(h: Vector3, z: float, quer := Vector3(PI * 0.5, 0, 0)) -> Transform3D:
	return FigNetz.at(h.x, h.y, z, quer)


# --- Bergvolk: Schildwart ---------------------------------------------------------

## Breiter Schildträger: Stahlschultern, Pelzkragen, Helm mit Kamm und Wangenplatten, Bart, großer Rundschild,
## Streithammer. Kurzer dicker Umhang.
static func bergvolk(col: Color) -> ArrayMesh:
	var key := "b_%s" % col.to_html(false)
	if _cache.has(key):
		return _cache[key]
	var st := FigNetz._begin()
	var stahl := FigNetz.STEEL
	_koerper(st, col, FigNetz.LEATHER.darkened(0.08))
	_umhang(st, col.darkened(0.1), 0.5, 0.56)
	# Schulterplatten und Panzerkragen
	for side in [1.0, -1.0]:
		var ober: int = P.OL if side > 0.0 else P.OR
		_t(st, FigNetz.cyl(0.13, 0.17, 0.12, 6), FigNetz.at(side * P.SCHULTER, 1.04, 0), stahl, ober)
		_t(st, FigNetz.cyl(0.09, 0.13, 0.07, 6), FigNetz.at(side * P.SCHULTER, 1.11, 0), stahl.lightened(0.12), ober)
	_t(st, FigNetz.cyl(0.3, 0.27, 0.1, 7), FigNetz.at(0, 1.085, 0), PELZ, P.R)
	_t(st, FigNetz.cyl(0.19, 0.24, 0.12, 6), FigNetz.at(0, 0.84, 0.01), stahl.darkened(0.06), P.R)
	# Helm: Glocke, Kamm von vorn nach hinten, Wangenplatten, Nasensteg
	_t(st, FigNetz.cyl(0.16, 0.23, 0.2, 6), FigNetz.at(0, 1.45, 0), stahl, P.K)
	_t(st, FigNetz.cyl(0.23, 0.235, 0.04, 6), FigNetz.at(0, 1.35, 0), stahl.darkened(0.22), P.K)
	_t(st, FigNetz.box(0.05, 0.18, 0.42), FigNetz.at(0, 1.64, 0), col, P.K)
	_t(st, FigNetz.box(0.04, 0.14, 0.03), FigNetz.at(0, 1.3, 0.21), stahl.darkened(0.2), P.K)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.box(0.05, 0.16, 0.14), FigNetz.at(side * 0.2, 1.29, 0.04), stahl.darkened(0.1), P.K)
	# Bart: zwei Stufen, dunkelgrau
	_t(st, FigNetz.box(0.24, 0.12, 0.08), FigNetz.at(0, 1.2, 0.17), FigNetz.HAIR.lightened(0.18), P.K, FigNetz.MASKE_HAAR)
	_t(st, FigNetz.box(0.16, 0.12, 0.07), FigNetz.at(0, 1.11, 0.16), FigNetz.HAIR.lightened(0.18), P.K, FigNetz.MASKE_HAAR)
	# Schild: groß, dicker Rand, Nieten
	_rundschild(st, col, 0.38, 0.06, stahl.darkened(0.15), stahl.lightened(0.1))
	for k in 6:
		var w := TAU * float(k) / 6.0
		_t(st, FigNetz.ball(0.03, 4, 2), FigNetz.at(P.SCHULTER + 0.115, 0.69 + cos(w) * 0.29, sin(w) * 0.29), stahl.lightened(0.2), P.UL)
	# Streithammer: Schaft, schwerer Kopf mit Spitze, Zwinge in Volksfarbe
	var h := _schaft(st, 1.9, 0.024, FigNetz.WOOD.darkened(0.1))
	_t(st, FigNetz.box(0.14, 0.2, 0.34), FigNetz.at(h.x, h.y, 1.18), stahl.darkened(0.12), P.HR)
	_t(st, FigNetz.cyl(0.0, 0.05, 0.2, 4), _fuss(h, 1.4), stahl, P.HR)
	_t(st, FigNetz.cyl(0.0, 0.05, 0.14, 4), FigNetz.at(h.x, h.y, 0.93, Vector3(-PI * 0.5, 0, 0)), stahl, P.HR)
	_t(st, FigNetz.cyl(0.04, 0.04, 0.06, 5), _fuss(h, 1.0), col, P.HR)
	var mesh := FigNetz._end(st, AABB(Vector3(-2.2, -0.6, -2.2), Vector3(4.4, 3.8, 4.4)))
	_cache[key] = mesh
	return mesh


# --- Handelsliga: Marktmeister ----------------------------------------------------

## Breiter Hut mit Feder, langer Mantel, goldene Kette, Beutel am Gürtel, Stab mit Münzring, kleiner Zierschild.
static func handelsliga(col: Color) -> ArrayMesh:
	var key := "h_%s" % col.to_html(false)
	if _cache.has(key):
		return _cache[key]
	var st := FigNetz._begin()
	_koerper(st, col, FigNetz.TUNIC.darkened(0.12))
	_umhang(st, col, 0.78, 0.5)
	# Weste in Volksfarbe, Kette
	_t(st, FigNetz.cyl(0.2, 0.275, 0.4, 6), FigNetz.at(0, 0.84, 0.012), col.lightened(0.05), P.R)
	_t(st, FigNetz.box(0.3, 0.035, 0.05), FigNetz.at(0, 1.03, 0.205, Vector3(0.12, 0, 0)), GOLD, P.R)
	_t(st, FigNetz.ball(0.05, 5, 2), FigNetz.at(0, 0.93, 0.24), GOLD, P.R)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.box(0.04, 0.12, 0.04), FigNetz.at(side * 0.14, 1.0, 0.2, Vector3(0, 0, side * 0.5)), GOLD, P.R)
		var ober: int = P.OL if side > 0.0 else P.OR
		_t(st, FigNetz.cyl(0.12, 0.14, 0.05, 6), FigNetz.at(side * P.SCHULTER, 1.04, 0), col.darkened(0.18), ober)
	# Beutel am Gürtel, links hinten
	_t(st, FigNetz.ball(0.1, 6, 3), FigNetz.at(0.27, 0.6, -0.1), FigNetz.SACK, P.R)
	_t(st, FigNetz.cyl(0.04, 0.05, 0.04, 5), FigNetz.at(0.27, 0.7, -0.1), GOLD.darkened(0.2), P.R)
	# Hut: breite Krempe, hohe runde Kuppe, Band, Feder
	_t(st, FigNetz.cyl(0.43, 0.45, 0.05, 10), FigNetz.at(0, 1.5, 0), col.darkened(0.22), P.K)
	_t(st, FigNetz.cyl(0.19, 0.24, 0.27, 8), FigNetz.at(0, 1.65, 0), col, P.K)
	_t(st, FigNetz.cyl(0.245, 0.245, 0.045, 8), FigNetz.at(0, 1.55, 0), GOLD, P.K)
	_t(st, FigNetz.box(0.04, 0.08, 0.42), FigNetz.at(0.17, 1.72, -0.04, Vector3(0.5, 0.2, -0.5)), WEISS, P.K)
	_t(st, FigNetz.box(0.03, 0.05, 0.24), FigNetz.at(0.2, 1.84, -0.2, Vector3(0.9, 0.2, -0.5)), WEISS.darkened(0.12), P.K)
	# Zierschild: klein, goldener Rand, Münzbuckel
	_rundschild(st, col.lightened(0.05), 0.27, 0.04, GOLD.darkened(0.1), GOLD)
	# Stab mit Münzring und Waage-Querbalken
	var h := _schaft(st, 1.85, 0.022, FigNetz.WOOD)
	var ring := Vector3(0, PI * 0.5, 0)
	_t(st, FigNetz.cyl(0.14, 0.14, 0.035, 10), FigNetz.at(h.x, h.y, 1.3, ring), GOLD, P.HR)
	_t(st, FigNetz.cyl(0.085, 0.085, 0.045, 10), FigNetz.at(h.x, h.y, 1.3, ring), col.darkened(0.15), P.HR)
	_t(st, FigNetz.box(0.3, 0.025, 0.025), FigNetz.at(h.x, h.y, 1.02), GOLD.darkened(0.12), P.HR)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.cyl(0.06, 0.04, 0.025, 6), FigNetz.at(h.x + side * 0.15, h.y - 0.1, 1.02), GOLD, P.HR)
	var mesh := FigNetz._end(st, AABB(Vector3(-2.2, -0.6, -2.2), Vector3(4.4, 3.8, 4.4)))
	_cache[key] = mesh
	return mesh


# --- Waldläufer: Pfadmeister ------------------------------------------------------

## Kapuzenumhang in Moosgrün mit Blattsaum, Geweih auf der Kapuze, Köcher mit Pfeilen, schlanker Speer mit
## Wimpel, blattförmiger Schild mit Zierband in der Volksfarbe.
static func waldlaeufer(col: Color) -> ArrayMesh:
	var key := "w_%s" % col.to_html(false)
	if _cache.has(key):
		return _cache[key]
	var st := FigNetz._begin()
	var tuch := MOOS.darkened(0.12)
	_koerper(st, col, tuch.lightened(0.06))
	_umhang(st, tuch, 0.7, 0.54)
	# Blattsaum am Umhang
	for k in 5:
		var x := -0.2 + 0.1 * float(k)
		_t(st, FigNetz.cyl(0.0, 0.05, 0.12, 4), FigNetz.at(x, 0.6 - absf(x) * 0.1, -0.37, Vector3(PI + 0.18, 0, 0)), LAUB, P.R)
	# Kapuze: umschließt den Kopf, Spitze nach hinten
	_t(st, FigNetz.cyl(0.0, 0.24, 0.5, 5), FigNetz.at(0, 1.5, -0.08, Vector3(-1.1, 0, 0)), tuch, P.K)
	_t(st, FigNetz.box(0.46, 0.16, 0.2), FigNetz.at(0, 1.28, -0.16), tuch, P.K)
	_t(st, FigNetz.cyl(0.225, 0.23, 0.07, 6), FigNetz.at(0, 1.485, 0.0), tuch.darkened(0.15), P.K)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.box(0.05, 0.24, 0.14), FigNetz.at(side * 0.21, 1.34, 0.01), tuch.darkened(0.08), P.K)
	# Geweih: zwei Stangen, je zwei Zacken, in Volksfarbe gestuft (Elfenbein)
	var elfen := Color("#e2d3b0")
	for side in [1.0, -1.0]:
		_t(st, FigNetz.cyl(0.018, 0.028, 0.36, 4), FigNetz.at(side * 0.16, 1.7, -0.03, Vector3(0, 0, -side * 0.45)), elfen, P.K)
		_t(st, FigNetz.cyl(0.012, 0.02, 0.2, 4), FigNetz.at(side * 0.3, 1.86, -0.03, Vector3(0.4, 0, -side * 0.15)), elfen, P.K)
		_t(st, FigNetz.cyl(0.012, 0.02, 0.17, 4), FigNetz.at(side * 0.26, 1.78, 0.08, Vector3(-0.5, 0, -side * 0.7)), elfen, P.K)
	# Köcher mit Pfeilen auf dem Rücken, schräg
	_t(st, FigNetz.cyl(0.07, 0.065, 0.5, 5), FigNetz.at(0.1, 1.0, -0.3, Vector3(0.1, 0, -0.25)), FigNetz.LEATHER, P.R)
	for k in 3:
		_t(st, FigNetz.cyl(0.01, 0.01, 0.2, 3), FigNetz.at(0.07 + 0.03 * float(k), 1.34, -0.31, Vector3(0.1, 0, -0.25)), elfen.darkened(0.2), P.R)
		_t(st, FigNetz.box(0.02, 0.06, 0.02), FigNetz.at(0.06 + 0.03 * float(k), 1.45, -0.31, Vector3(0.1, 0, -0.25)), col, P.R)
	_t(st, FigNetz.box(0.04, 0.5, 0.025), FigNetz.at(0, 0.88, 0.215, Vector3(-0.1, 0, 0.7)), FigNetz.LEATHER.darkened(0.15), P.R)
	# Blattschild: gedrehter Rhombus, Mittelrippe in Volksfarbe
	var sx := P.SCHULTER + 0.095
	_t(st, FigNetz.box(0.04, 0.46, 0.3), FigNetz.at(sx, 0.69, 0, Vector3(0.6, 0, 0)), LAUB.darkened(0.2), P.UL)
	_t(st, FigNetz.box(0.045, 0.4, 0.24), FigNetz.at(sx + 0.008, 0.69, 0, Vector3(0.6, 0, 0)), LAUB, P.UL)
	_t(st, FigNetz.box(0.05, 0.44, 0.04), FigNetz.at(sx + 0.02, 0.69, 0, Vector3(0.6, 0, 0)), col, P.UL)
	# Schlanker Speer mit Blattspitze, Wimpel und Federn
	var h := _schaft(st, 2.05, 0.019, FigNetz.WOOD.lightened(0.05))
	_t(st, FigNetz.cyl(0.0, 0.055, 0.3, 4), _fuss(h, 1.38), elfen.darkened(0.3), P.HR)
	_t(st, FigNetz.box(0.012, 0.16, 0.34), FigNetz.at(h.x, h.y - 0.08, 1.05, Vector3(-0.1, 0, 0)), col, P.HR)
	_t(st, FigNetz.box(0.012, 0.1, 0.2), FigNetz.at(h.x, h.y - 0.07, 0.8, Vector3(-0.1, 0, 0)), col.darkened(0.2), P.HR)
	_t(st, FigNetz.cyl(0.03, 0.03, 0.04, 5), _fuss(h, 1.2), LAUB.darkened(0.2), P.HR)
	var mesh := FigNetz._end(st, AABB(Vector3(-2.2, -0.6, -2.2), Vector3(4.4, 3.8, 4.4)))
	_cache[key] = mesh
	return mesh


# --- Seefahrerbund: Fahrtenführer -------------------------------------------------

## Dreispitz mit Kokarde, langer Seemannsrock mit Messingknöpfen, Epauletten, Seil am Gürtel, eckiger Schild
## mit Wellenband, Anker-Standarte mit Wimpel statt Speer.
static func seefahrerbund(col: Color) -> ArrayMesh:
	var key := "s_%s" % col.to_html(false)
	if _cache.has(key):
		return _cache[key]
	var st := FigNetz._begin()
	var rock := col.darkened(0.18)
	_koerper(st, col, rock)
	_umhang(st, rock, 0.7, 0.52)
	# Rockschöße und Knopfleiste
	_t(st, FigNetz.box(0.34, 0.32, 0.06), FigNetz.at(0, 0.48, 0.08), rock.darkened(0.06), P.R)
	for k in 4:
		_t(st, FigNetz.ball(0.026, 4, 2), FigNetz.at(0.0, 0.62 + 0.13 * float(k), 0.232), GOLD, P.R)
	# Epauletten und Kragen
	for side in [1.0, -1.0]:
		var ober: int = P.OL if side > 0.0 else P.OR
		_t(st, FigNetz.box(0.18, 0.05, 0.2), FigNetz.at(side * P.SCHULTER, 1.045, 0), GOLD, ober)
		_t(st, FigNetz.box(0.18, 0.025, 0.04), FigNetz.at(side * P.SCHULTER, 1.0, 0.12), GOLD.darkened(0.2), ober)
	_t(st, FigNetz.cyl(0.19, 0.25, 0.08, 6), FigNetz.at(0, 1.1, 0), WEISS, P.R)
	# Seil am Gürtel
	_t(st, FigNetz.cyl(0.1, 0.1, 0.1, 6), FigNetz.at(-0.27, 0.58, -0.05), FigNetz.STRAW, P.R)
	_t(st, FigNetz.cyl(0.07, 0.07, 0.11, 6), FigNetz.at(-0.27, 0.58, -0.05), FigNetz.STRAW.darkened(0.3), P.R)
	# Dreispitz: flache Krone, drei hochgeschlagene Krempen, Kokarde
	_t(st, FigNetz.cyl(0.2, 0.23, 0.14, 6), FigNetz.at(0, 1.56, 0), rock.darkened(0.18), P.K)
	_t(st, FigNetz.box(0.5, 0.05, 0.16), FigNetz.at(0, 1.5, 0.26, Vector3(-0.35, 0, 0)), rock.darkened(0.3), P.K)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.box(0.16, 0.05, 0.46), FigNetz.at(side * 0.27, 1.5, -0.02, Vector3(0.0, 0.0, side * 0.3)), rock.darkened(0.3), P.K)
	_t(st, FigNetz.box(0.46, 0.05, 0.14), FigNetz.at(0, 1.52, -0.26, Vector3(0.3, 0, 0)), rock.darkened(0.3), P.K)
	_t(st, FigNetz.box(0.5, 0.025, 0.04), FigNetz.at(0, 1.55, 0.28, Vector3(-0.35, 0, 0)), GOLD, P.K)
	_t(st, FigNetz.cyl(0.05, 0.05, 0.03, 6), FigNetz.at(0, 1.62, 0.2, Vector3(PI * 0.5 - 0.5, 0, 0)), WEISS, P.K)
	_t(st, FigNetz.ball(0.025, 4, 2), FigNetz.at(0, 1.64, 0.22), col, P.K)
	# Eckiger Schild mit Wellenband
	var sx := P.SCHULTER + 0.09
	_t(st, FigNetz.box(0.05, 0.54, 0.4), FigNetz.at(sx, 0.69, 0), rock.darkened(0.3), P.UL)
	_t(st, FigNetz.box(0.05, 0.47, 0.33), FigNetz.at(sx + 0.012, 0.69, 0), col, P.UL)
	for k in 3:
		_t(st, FigNetz.box(0.05, 0.05, 0.1), FigNetz.at(sx + 0.03, 0.62 + 0.07 * float(k), (float(k) - 1.0) * 0.07, Vector3(0.0, 0, 0.5)), WEISS, P.UL)
	_t(st, FigNetz.ball(0.05, 5, 2), FigNetz.at(sx + 0.04, 0.69, 0), GOLD, P.UL)
	# Anker-Standarte: Schaft, Ankerkopf mit Querstock, Wimpel
	var h := _schaft(st, 1.9, 0.022, FigNetz.WOOD.darkened(0.05))
	_t(st, FigNetz.box(0.22, 0.03, 0.035), FigNetz.at(h.x, h.y, 1.3), GOLD.darkened(0.1), P.HR)
	_t(st, FigNetz.cyl(0.026, 0.026, 0.3, 4), FigNetz.at(h.x, h.y, 1.18, Vector3(PI * 0.5, 0, 0)), GOLD.darkened(0.1), P.HR)
	_t(st, FigNetz.ball(0.05, 5, 2), FigNetz.at(h.x, h.y + 0.07, 1.45), GOLD.darkened(0.1), P.HR)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.box(0.03, 0.03, 0.16), FigNetz.at(h.x + side * 0.1, h.y - 0.07, 1.06, Vector3(0, 0, side * 0.7)), GOLD.darkened(0.1), P.HR)
	_t(st, FigNetz.box(0.012, 0.2, 0.34), FigNetz.at(h.x, h.y - 0.1, 0.78, Vector3(0.08, 0, 0)), col, P.HR)
	_t(st, FigNetz.box(0.013, 0.07, 0.34), FigNetz.at(h.x + 0.001, h.y - 0.1, 0.78, Vector3(0.08, 0, 0)), WEISS, P.HR)
	var mesh := FigNetz._end(st, AABB(Vector3(-2.2, -0.6, -2.2), Vector3(4.4, 3.8, 4.4)))
	_cache[key] = mesh
	return mesh
