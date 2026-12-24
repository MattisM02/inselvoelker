extends RefCounted
## Aufbau-Inhalt, Wetter: Nässe, Schneeschicht und Jahreszeit über fremden Meshes.
## Legt we_decke.gdshader als `material_overlay` auf alles Sichtbare unter einem Knoten, ohne dessen
## Material anzufassen. Voraussetzung: Vertexfarben (sRGB) wie in den Bibliotheken biome und gebaeude.
## Ist nichts zu zeigen (trocken, schneefrei, Sommer), wird die Decke abgenommen und kostet nichts.
##
##     var decke = Decke.new()
##     decke.belege(gelaende, true)       # true: Mesh wiegt im Wind (Material bi_wind)
##     decke.belege(haeuser)
##     decke.setze_schnee(0.7)
##
## Nicht für Baustellen mit `material_schnitt`: Die Decke kennt den Schnitt nicht.

const Farben = preload("res://scripts/aufbau/inhalt/wetter/we_farben.gd")
const SHADER := preload("res://scripts/aufbau/inhalt/wetter/we_decke.gdshader")

var nass := 0.0
var schnee := 0.0
var saison := 0.0
var saison_ton := Color("#d98a34")

## [fest, wiegend]
var materialien: Array[ShaderMaterial] = []
## Belegte Knoten: {Instanz-ID: [schwache Referenz, wiegt]}.
var _belegt := {}
var _liegt := false


func _init() -> void:
	for wiegt in 2:
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("wiegen", float(wiegt))
		m.set_shader_parameter("schnee_farbe", Farben.SCHNEEDECKE)
		materialien.append(m)
	_setze()


# --- Belegen ------------------------------------------------------------------------------------

## Belegt alle Meshes unter `wurzel` (auch MultiMesh). wiegt: das Mesh trägt das Wind-Material der
## Biom-Bibliothek. Später hinzugefügte Kinder neu belegen. Liefert die Zahl der belegten Meshes.
func belege(wurzel: Node, wiegt := false) -> int:
	var n := 0
	if _passt(wurzel):
		_belegt[wurzel.get_instance_id()] = [weakref(wurzel), wiegt]
		if _liegt:
			(wurzel as GeometryInstance3D).material_overlay = materialien[1 if wiegt else 0]
		n += 1
	for kind in wurzel.get_children():
		n += belege(kind, wiegt)
	return n


## Nimmt die Decke von allem unter `wurzel` wieder ab.
func loese(wurzel: Node) -> void:
	if _belegt.erase(wurzel.get_instance_id()) and wurzel is GeometryInstance3D:
		(wurzel as GeometryInstance3D).material_overlay = null
	for kind in wurzel.get_children():
		loese(kind)


func belegte() -> int:
	return _belegt.size()


## Ob die Decke gerade auf den Meshes liegt (sonst ist nichts zu zeigen).
func liegt() -> bool:
	return _liegt


static func _passt(n: Node) -> bool:
	if not (n is MeshInstance3D or n is MultiMeshInstance3D):
		return false
	# Eigene Wetter-Teile (Regen, Wolken, Fenster, Flammen) bleiben frei.
	return not n.has_meta(&"wetter_frei")


# --- Ansteuern ----------------------------------------------------------------------------------

## 0 trocken … 1 nass.
func setze_nass(n: float) -> void:
	nass = clampf(n, 0.0, 1.0)
	_setze()


## 0 schneefrei … 1 alles bis auf steile Wände weiß.
func setze_schnee(s: float) -> void:
	schnee = clampf(s, 0.0, 1.0)
	_setze()


## Umfärbung alles Grünen: Stärke 0..1 und Ton (Frühling hell, Herbst rostig, Winter fahl).
func setze_saison(staerke: float, ton: Color) -> void:
	saison = clampf(staerke, 0.0, 1.0)
	saison_ton = ton
	_setze()


## Farbe des Himmels für den nassen Schimmer.
func setze_himmel(c: Color) -> void:
	for m in materialien:
		m.set_shader_parameter("himmel", c)


## Wind wie im Material der Biom-Bibliothek, damit die Decke mitwiegt.
func setze_wind(staerke: float, richtung: Vector2) -> void:
	materialien[1].set_shader_parameter("wind", staerke)
	if richtung.length() > 0.001:
		materialien[1].set_shader_parameter("wind_richtung", richtung.normalized())


func _setze() -> void:
	for m in materialien:
		m.set_shader_parameter("nass", nass)
		m.set_shader_parameter("schnee", schnee)
		m.set_shader_parameter("saison", saison)
		m.set_shader_parameter("saison_ton", saison_ton)
	var soll := nass > 0.004 or schnee > 0.004 or saison > 0.004
	if soll == _liegt:
		return
	_liegt = soll
	for id in _belegt.keys():
		var eintrag: Array = _belegt[id]
		var knoten = (eintrag[0] as WeakRef).get_ref()
		if knoten == null:
			_belegt.erase(id)
			continue
		(knoten as GeometryInstance3D).material_overlay = materialien[1 if eintrag[1] else 0] if _liegt else null
