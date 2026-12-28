extends MeshInstance3D
## Nebelbank des Archipel-Modus: ein flaches Gitter über der ganzen Karte, dessen Deckung in einer kleinen
## Textur steht. Aufgedeckte Felder bleiben samt Häusern und Häfen am Rand frei, unter den Würfeln weicht
## der Nebel zurück, beim Aufdecken löst er sich weich auf (FADE). Unter dem Nebel liegt nur Meer
## (a_view_model.gd): dünne Stellen verraten nichts.

const SHADER := preload("res://assets/shaders/fog_bank.gdshader")
const STEP := 0.25  # Weltlänge eines Texels
const GITTER := 0.3  # Weltlänge einer Gitterzelle: so groß sind die Facetten der Wolken
const MARGIN := 2.5
const FADE := 0.8
const FADE_REDUCED := 0.15
const FOG_Y := 0.16  # knapp über dem Wasser; Oberkante höchstens FOG_Y + 0.5 (hoch im Shader)
## Je Feld Radius (voll, Ende): verdeckt deckt, aufgedecktes Land bzw. Meer hält frei.
const HIDE := Vector2(0.2, 2.0)
const CLEAR_LAND := Vector2(1.3, 2.2)
const CLEAR_SEA := Vector2(0.5, 1.75)
const DICE_SOFT := 1.3

var reduced := false
var _board
var _mat: ShaderMaterial
var _origin := Vector2.ZERO
var _w := 0
var _h := 0
var _old := PackedFloat32Array()
var _new := PackedFloat32Array()
var _blend := 1.0
var _key := -1
var _stamps := {}
var _clock := 0.0
var _dice := Vector4(0, 0, 1, 0)


func setup(board) -> void:
	_board = board
	var box := Rect2(board.hexes[0].pos, Vector2.ZERO)
	for h in board.hexes:
		box = box.expand(h.pos)
	box = box.grow(MARGIN)
	_origin = box.position
	_w = ceili(box.size.x / STEP)
	_h = ceili(box.size.y / STEP)
	var plane := PlaneMesh.new()
	plane.size = Vector2(_w, _h) * STEP
	plane.subdivide_width = ceili(plane.size.x / GITTER) - 1
	plane.subdivide_depth = ceili(plane.size.y / GITTER) - 1
	plane.center_offset = Vector3(_origin.x + plane.size.x * 0.5, FOG_Y, _origin.y + plane.size.y * 0.5)
	mesh = plane
	extra_cull_margin = 1.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.render_priority = -1
	_mat.set_shader_parameter("area", Vector4(_origin.x, _origin.y, plane.size.x, plane.size.y))
	_mat.set_shader_parameter("dice_soft", DICE_SOFT)
	_mat.set_shader_parameter("gitter", GITTER)
	material_override = _mat


## Gleicht die Deckung mit den aufgedeckten Feldern ab (shown: Feldnummer -> true).
func sync(shown: Dictionary) -> void:
	if shown.size() == _key:
		return
	var first := _key < 0
	_key = shown.size()
	# Nebel über verdecktem Land und dem Wasser direkt daneben; die offene See bleibt frei.
	var hidden := {}
	for hi in _board.hexes.size():
		if _board.hexes[hi].land and not shown.has(hi):
			for h2 in _board.hexes_within(hi, 1):
				if not shown.has(h2):
					hidden[h2] = true
	var next := PackedFloat32Array()
	next.resize(_w * _h)
	for hi in hidden:
		_stamp(next, int(hi), 0)
	for hi in shown:
		_stamp(next, int(hi), 1 if _board.hexes[hi].land else 2)
	if first:
		_old = next
		_blend = 1.0
	else:
		# Läuft noch ein Auflösen, geht es vom gerade sichtbaren Stand aus weiter; sonst vom letzten Ziel.
		if _blend >= 1.0:
			_old = _new
		else:
			for i in _old.size():
				_old[i] = lerpf(_old[i], _new[i], _blend)
		_blend = 0.0
	_new = next
	var px := PackedByteArray()
	px.resize(_w * _h * 2)
	for i in _w * _h:
		px[i * 2] = int(_old[i] * 255.0)
		px[i * 2 + 1] = int(_new[i] * 255.0)
	_mat.set_shader_parameter("cover", ImageTexture.create_from_image(Image.create_from_data(_w, _h, false, Image.FORMAT_RG8, px)))
	_mat.set_shader_parameter("blend", _blend)
	visible = _blend < 1.0 or not hidden.is_empty()


## Stempelt ein Feld in die Deckung: kind 0 verdeckt (HIDE), 1 und 2 räumen Land bzw. Meer frei. Welche Zellen ein
## Feld trifft und wie stark, hängt nur von seiner Lage ab und wird je Feld einmal ausgerechnet (_stamps): sync()
## läuft bei jedem aufgedeckten Feld über alle Felder.
func _stamp(a: PackedFloat32Array, hi: int, kind: int) -> void:
	var key := hi * 3 + kind
	if not _stamps.has(key):
		var r: Vector2 = [HIDE, CLEAR_LAND, CLEAR_SEA][kind]
		var c: Vector2 = (_board.hexes[hi].pos - _origin) / STEP - Vector2(0.5, 0.5)
		var n := r.y / STEP
		var cells := PackedInt32Array()
		var weights := PackedFloat64Array()
		for y in range(maxi(0, ceili(c.y - n)), mini(_h - 1, floori(c.y + n)) + 1):
			for x in range(maxi(0, ceili(c.x - n)), mini(_w - 1, floori(c.x + n)) + 1):
				cells.append(y * _w + x)
				weights.append(smoothstep(r.x, r.y, Vector2(x, y).distance_to(c) * STEP))
		_stamps[key] = [cells, weights]
	var cells2: PackedInt32Array = _stamps[key][0]
	var weights2: PackedFloat64Array = _stamps[key][1]
	if kind == 0:
		for j in cells2.size():
			var i := cells2[j]
			a[i] = minf(1.0, a[i] + (1.0 - weights2[j]) * 0.85)
	else:
		for j in cells2.size():
			a[cells2[j]] *= weights2[j]


## Würfelplatz (board_view.gd, dice_spot): x, z, Radius und 1, solange dort Würfel landen oder liegen.
func advance(delta: float, spot: Vector4) -> void:
	if not reduced:
		_clock += delta
	if _blend < 1.0:
		_blend = minf(1.0, _blend + delta / (FADE_REDUCED if reduced else FADE))
		_mat.set_shader_parameter("blend", _blend)
		if _blend >= 1.0:
			visible = _new.count(0.0) < _new.size()
	var w := move_toward(_dice.w, spot.w, 1.0 if reduced else delta / 0.4)
	_dice = Vector4(spot.x, spot.y, spot.z, w) if spot.w > 0.0 else Vector4(_dice.x, _dice.y, _dice.z, w)
	_mat.set_shader_parameter("dice", _dice)
	_mat.set_shader_parameter("clock", _clock)


## Deckung 0..1 an einem Punkt der Karte, samt Würfelplatz (für Tests).
func density(p: Vector2) -> float:
	var c := Vector2i(((p - _origin) / STEP).floor())
	if c.x < 0 or c.y < 0 or c.x >= _w or c.y >= _h:
		return 0.0
	var i := c.y * _w + c.x
	var hole := _dice.w * (1.0 - smoothstep(_dice.z, _dice.z + DICE_SOFT, p.distance_to(Vector2(_dice.x, _dice.y))))
	return lerpf(_old[i], _new[i], _blend) * (1.0 - hole)
