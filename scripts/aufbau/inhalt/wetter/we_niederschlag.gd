extends MeshInstance3D
## Aufbau-Inhalt, Wetter: fallender Regen oder Schnee (we_niederschlag.gdshader).
## Ein Mesh, ein Material, kein Partikelsystem. `mitte` ist der Punkt am Boden, um den es fällt
## (wetter.gd führt ihn mit der Kamera); der Kasten darüber ist `kasten` groß.
##
##     var regen = Niederschlag.neu("regen")
##     add_child(regen)
##     regen.setze_menge(0.8)
##     regen.setze_wind(1.5, Vector2(0.94, 0.34))    # schräger Fall

const Farben = preload("res://scripts/aufbau/inhalt/wetter/we_farben.gd")
const SHADER := preload("res://scripts/aufbau/inhalt/wetter/we_niederschlag.gdshader")

const TEILE := 3600
## Fallgeschwindigkeit in m/s, Drift je Windstärke in m/s, Strichlänge, Breite, Taumeln, Deckkraft.
const ARTEN := {
	"regen": {"fall": 21.0, "drift": 4.2, "laenge": 0.95, "breite": 0.028, "taumeln": 0.0, "flocke": 0.0, "deck": 0.5},
	"schnee": {"fall": 1.9, "drift": 1.5, "laenge": 0.1, "breite": 0.075, "taumeln": 0.45, "flocke": 1.0, "deck": 0.92},
}

var art := "regen"
var menge := 0.0
var mitte := Vector3.ZERO
var kasten := Vector3(90.0, 44.0, 90.0)
var wind := 0.0
var richtung := Vector2(0.94, 0.34)
var material: ShaderMaterial

var _versatz := Vector3.ZERO

static var _mesh: ArrayMesh


static func neu(art_: String) -> MeshInstance3D:
	var n = load("res://scripts/aufbau/inhalt/wetter/we_niederschlag.gd").new()
	n.art = art_ if ARTEN.has(art_) else "regen"
	n.name = StringName(n.art.capitalize())
	n._richte_ein()
	return n


## Das gemeinsame Mesh: TEILE Vierecke mit festem Zufallsplatz im Einheitswürfel.
static func teile_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261224
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in TEILE:
		var p := Vector3(rng.randf(), rng.randf(), rng.randf())
		# Die Nummer steuert die Menge: gleichmäßig verteilt, damit halbe Menge überall halb so dicht ist.
		var nummer := Vector2((float(i) + 0.5) / float(TEILE), rng.randf())
		for ecke in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			verts.append(p)
			uvs.append(ecke)
			uv2s.append(nummer)
		var b := i * 4
		idx.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = idx
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# Der Shader versetzt alles: nie wegschneiden.
	_mesh.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	return _mesh


func _richte_ein() -> void:
	var w: Dictionary = ARTEN[art]
	mesh = teile_mesh()
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("laenge", w["laenge"])
	material.set_shader_parameter("breite", w["breite"])
	material.set_shader_parameter("taumeln", w["taumeln"])
	material.set_shader_parameter("flocke", w["flocke"])
	material.render_priority = 2
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	set_as_top_level(true)
	setze_farbe(Farben.REGEN if art == "regen" else Farben.SCHNEE)
	setze_menge(0.0)


func _process(delta: float) -> void:
	if menge <= 0.0:
		return
	var w: Dictionary = ARTEN[art]
	var drift := richtung * wind * float(w["drift"])
	var v := Vector3(drift.x, -float(w["fall"]), drift.y)
	_versatz += v * delta
	material.set_shader_parameter("versatz", _versatz)
	material.set_shader_parameter("fallrichtung", v.normalized())
	material.set_shader_parameter("kasten", kasten)
	material.set_shader_parameter("mitte", mitte + Vector3(0.0, kasten.y * 0.5 - 2.0, 0.0))


# --- Ansteuern ----------------------------------------------------------------------------------

## 0 nichts … 1 dicht.
func setze_menge(m: float) -> void:
	menge = clampf(m, 0.0, 1.0)
	visible = menge > 0.0
	if material != null:
		material.set_shader_parameter("menge", menge)
	if menge <= 0.0:
		_versatz = Vector3.ZERO


## Wind neigt den Fall. staerke 0 = senkrecht, 1 = leichter Wind, 3 = Sturm.
func setze_wind(staerke: float, richtung_ := Vector2.ZERO) -> void:
	wind = maxf(staerke, 0.0)
	if richtung_.length() > 0.001:
		richtung = richtung_.normalized()


## Farbe der Tropfen oder Flocken; die Deckkraft der Art bleibt.
func setze_farbe(c: Color) -> void:
	c.a = float(ARTEN[art]["deck"])
	material.set_shader_parameter("farbe", c)


## Neigung des Falls gegen die Senkrechte in Grad (für Tests und Vorschau).
func neigung() -> float:
	var w: Dictionary = ARTEN[art]
	return rad_to_deg(atan2(wind * float(w["drift"]), float(w["fall"])))
