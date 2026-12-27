extends Node3D
## Aufbau-Inhalt, Wetter: Low-Poly-Wolken, die mit dem Wind ziehen.
## Ein Material, Vertexfarben, vier Wolkenformen, je Wolke ein MeshInstance3D (höchstens ANZAHL).
## Die Wolken haften an der Welt: Sie liegen in einem Raster, das sich alle 2 · `radius` wiederholt und nur der
## Wind verschiebt. Zu sehen ist der Ausschnitt im Kreis um `mitte`; am Rand tauchen sie klein auf und ab, statt
## zu springen. `mitte` darf der Kamera folgen – Wolken und ihre Schatten am Boden wandern dabei nicht mit.
##
##     wolken.setze_dichte(0.6)                       # 0 keine … 1 alle
##     wolken.setze_wind(1.0, Vector2(0.94, 0.34))    # Tempo und Zugrichtung (x, z)

const Farben = preload("res://scripts/aufbau/inhalt/wetter/we_farben.gd")
const SHADER := preload("res://scripts/aufbau/inhalt/wetter/we_wolke.gdshader")

const ANZAHL := 26
const FORMEN := 4
const SCHATTEN_WOLKEN := 9
## Höchstens so viele Flächen je Wolkenform.
const BUDGET := 400

## Mittelpunkt des sichtbaren Ausschnitts (wetter.gd führt ihn mit der Kamera). Er wählt nur aus, welche
## Wolken zu sehen sind; ihren Ort in der Welt ändert er nicht.
var mitte := Vector3.ZERO
var radius := 130.0
## Klar über der höchsten Kamera (d_kamera: DIST_MAX 175 · sin 70° ≈ 165), damit Wolken bei jedem Zoom über dem Blick bleiben.
var hoehe := 200.0
## Wolken werfen ziehende Schatten aufs Land (nur die ersten SCHATTEN_WOLKEN).
var schatten := true:
	set(v):
		schatten = v
		for i in _wolken.size():
			_wolken[i].cast_shadow = _wurf(i)

var dichte := 0.2
var wind := 1.0
var richtung := Vector2(0.94, 0.34)
var material: ShaderMaterial

var _wolken: Array[MeshInstance3D] = []
## Je Wolke: Lage im Feld (-1..1, zwei Achsen), Höhe, Größe, Sichtbarkeit 0..1, Drehung.
var _lage: Array = []
## Je Wolke: Startort im Welt-Raster (x, z), in Einheiten von `radius`.
var _ort: PackedVector2Array = []
## So weit hat der Wind das ganze Raster verschoben (x und z, je 0 .. 2 · radius).
var _zug_x := 0.0
var _zug_z := 0.0

static var _formen: Array = []


static func form(i: int) -> ArrayMesh:
	if _formen.is_empty():
		for k in FORMEN:
			_formen.append(_baue_form(k))
	return _formen[posmod(i, FORMEN)]


## Eine Wolke: flache Reihe aus kantigen Ballen, unten gerade abgeschnitten, oben hell, unten schattig.
static func _baue_form(k: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9173 + k * 577
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var ballen := 3 + k % 3
	var x := -float(ballen - 1) * 2.4
	for b in ballen:
		var r := rng.randf_range(2.6, 4.4) * (1.25 if b == ballen / 2 else 1.0)
		var kugel := SphereMesh.new()
		kugel.radius = r
		kugel.height = r * 2.0
		kugel.radial_segments = 7
		kugel.rings = 3
		var arrays := kugel.get_mesh_arrays()
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var ort := Vector3(x, r * 0.28, rng.randf_range(-1.6, 1.6))
		var dreh := Basis(Vector3.UP, rng.randf() * TAU)
		for i in range(0, idx.size(), 3):
			var p: Array[Vector3] = []
			for j in 3:
				var v: Vector3 = dreh * verts[idx[i + j]]
				v.y *= 0.62
				v += ort
				v.y = maxf(v.y, 0.0)
				p.append(v)
			# Flächen, die der gerade Boden zu einem Strich drückt, fallen weg.
			if (p[1] - p[0]).cross(p[2] - p[0]).length() < 0.02:
				continue
			var mitte_y := (p[0].y + p[1].y + p[2].y) / 3.0
			var c := Farben.WOLKE_SCHATTEN.lerp(Farben.WOLKE_HELL, clampf(mitte_y / (r * 0.7), 0.0, 1.0))
			for j in 3:
				st.set_color(c)
				st.add_vertex(p[j])
		x += r * 1.15
	st.generate_normals()
	return st.commit()


func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = SHADER
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for i in ANZAHL:
		var w := MeshInstance3D.new()
		w.name = StringName("Wolke%d" % i)
		w.mesh = form(i)
		w.material_override = material
		w.cast_shadow = _wurf(i)
		w.visible = false
		add_child(w)
		_wolken.append(w)
		_lage.append([rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-6.0, 9.0),
			rng.randf_range(1.5, 2.9), 0.0, rng.randf_range(-0.5, 0.5)])
		_ort.append((richtung * float(_lage[i][0]) + Vector2(-richtung.y, richtung.x) * float(_lage[i][1])))
	set_as_top_level(true)
	_stelle(0.0, true)


## Nur die ersten Wolken (Schönwetter) werfen Schatten. Die übrigen kommen erst bei bedecktem Himmel
## dazu; dann dämpft der Himmel das Licht, und ein Land ganz im Wolkenschatten wäre zu dunkel.
func _wurf(i: int) -> GeometryInstance3D.ShadowCastingSetting:
	if schatten and i < SCHATTEN_WOLKEN:
		return GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_stelle(delta, false)


# --- Ansteuern ----------------------------------------------------------------------------------

## 0 wolkenlos … 1 dichte Decke. sofort: ohne Ein- und Ausblenden.
func setze_dichte(d: float, sofort := false) -> void:
	dichte = clampf(d, 0.0, 1.0)
	if sofort:
		_stelle(0.0, true)


## Zugtempo (0 = stehen, 1 = leichter Wind) und Richtung (x, z).
func setze_wind(staerke: float, richtung_ := Vector2.ZERO) -> void:
	wind = maxf(staerke, 0.0)
	if richtung_.length() > 0.001:
		richtung = richtung_.normalized()


## Färbt die Wolken: Tönung (Tageslicht, Regen), Himmelslicht für die Unterseiten, Blitz.
func setze_licht(toenung: Color, himmelslicht: Color, blitz := 0.0) -> void:
	material.set_shader_parameter("toenung", toenung)
	material.set_shader_parameter("himmelslicht", himmelslicht)
	material.set_shader_parameter("blitz", blitz)


## Wie viele Wolken gerade zu sehen sind.
func sichtbare() -> int:
	var n := 0
	for w in _wolken:
		if w.visible:
			n += 1
	return n


## Wo Wolke i gerade in der Welt liegt (x, z), ohne Rücksicht auf `mitte`. Alle 2 · radius wiederholt sie sich.
func welt_ort(i: int) -> Vector2:
	return _ort[i] * radius + Vector2(_zug_x, _zug_z)


func _stelle(delta: float, sofort: bool) -> void:
	var feld := radius * 2.0
	var schritt := delta * (1.2 + wind * 3.2)
	_zug_x = fposmod(_zug_x + richtung.x * schritt, feld)
	_zug_z = fposmod(_zug_z + richtung.y * schritt, feld)
	for i in ANZAHL:
		var l: Array = _lage[i]
		var ziel := 1.0 if (float(i) + 0.5) / float(ANZAHL) < dichte else 0.0
		l[4] = ziel if sofort else move_toward(l[4], ziel, delta * 0.35)
		var w := _wolken[i]
		if l[4] <= 0.001:
			w.visible = false
			continue
		# Ort im Welt-Raster; davon die Kopie, die `mitte` am nächsten liegt. Bewegt sich `mitte`, bleibt die
		# Wolke stehen, bis sie am Rand (dort unsichtbar klein) auf die nächste Kopie wechselt.
		var u := fposmod(_ort[i].x * radius + _zug_x - mitte.x + radius, feld) - radius
		var v := fposmod(_ort[i].y * radius + _zug_z - mitte.z + radius, feld) - radius
		var rand := smoothstep(radius, radius * 0.72, Vector2(u, v).length())
		var g: float = float(l[3]) * rand * ease(float(l[4]), 0.5) * lerpf(0.85, 1.25, dichte)
		if g <= 0.02:
			w.visible = false
			continue
		w.visible = true
		w.transform = Transform3D(Basis(Vector3.UP, float(l[5]) + atan2(-richtung.y, richtung.x)).scaled(Vector3(g, g * 0.9, g)),
			Vector3(mitte.x + u, mitte.y + hoehe + float(l[2]), mitte.z + v))
