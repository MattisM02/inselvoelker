extends Node
## Kameraflug in die Partie: Die Kamera kommt aus der Menüansicht (flach, schräg) und fliegt in die
## Spielansicht, dabei fallen Felder samt Requisiten, dann Zahlenchips und Figuren von der Mitte nach außen
## auf ihren Platz. stop() setzt sofort alles an den endgültigen Ort (Überspringen, Ende).
##
## Das Brett ist zu MultiMeshes zusammengefasst (board_view._batch); bewegt werden deren Instanzen, es
## entstehen also keine zusätzlichen Draw Calls.

## Alles liegt, die Kamera ist angekommen.
signal done

const Tempo = preload("res://scripts/core/tempo.gd")
const CAMERA_SECONDS := 1.8
## Blick am Anfang: Neigung und Drehung (Grad), Abstand als Vielfaches der Spielansicht.
const START_TILT := 38.0
const START_YAW := -50.0
const START_DIST := 0.85
## Felder: erster Start, Versatz vom ersten bis zum letzten Feld, Falldauer, Fallhöhe.
const TILE_AT := 0.15
const TILE_SPREAD := 0.8
const FALL := 0.4
const BOUNCE := 0.16
const HEIGHT := 5.0
const CHIP_DELAY := 0.3
const PIECE_AT := 1.1
const PIECE_SPREAD := 0.3
## Wartende Teile liegen tief unter dem Meer.
const HIDDEN_Y := -30.0
## Weiter von jeder Feldmitte entfernt: gehört zum Meer (Häfen, Küste) und bleibt liegen. Requisiten stehen
## höchstens 0,75 von der Feldmitte.
const LAND_R := 0.8
## Längster Zeitschritt: Ladehänger im ersten Bild schlucken die Animation nicht.
const MAX_STEP := 1.0 / 30.0
## So viele Bilder steht der Flug am Anfang still: In ihnen zeichnet warmup.gd alle Figuren einmal und
## die Shader werden übersetzt (ein Bild von rund 80 ms). Fiele das mitten in die Bewegung, ruckelte sie.
const HOLD_FRAMES := 4

var _view
var _t := 0.0
var _hold := HOLD_FRAMES
var _running := false
## Bewegte Teile: [Knoten oder MultiMesh, Instanz (-1 = Knoten), Ruhelage, Startzeit, liegt schon].
var _parts: Array = []
var _hidden: Array = []
var _sounds: Array = []


func start(view) -> void:
	_view = view
	var rank := _tile_delays()
	for c in view._static.get_children():
		var n := String(c.name).to_lower()
		if n.begins_with("smokebatch"):
			_hide(c)
		elif c is MultiMeshInstance3D:
			_add_multimesh(c.multimesh, rank, TILE_AT, TILE_SPREAD, LAND_R, CHIP_DELAY)
		elif n.begins_with("hex"):
			_add_part(c, -1, c.transform, TILE_AT + TILE_SPREAD * _rank_at(rank, c.position, INF))
		elif n.begins_with("chip"):
			_add_part(c, -1, c.transform, TILE_AT + CHIP_DELAY + TILE_SPREAD * _rank_at(rank, c.position, INF))
	for c in view._pieces_batch.get_children():
		if c is MultiMeshInstance3D:
			_add_multimesh(c.multimesh, rank, PIECE_AT, PIECE_SPREAD, INF)
	for c in view._pieces.get_children():
		_add_part(c, -1, c.transform, PIECE_AT + PIECE_SPREAD * _rank_at(rank, c.position, INF))
	_hide(view._dice)
	for i in view._sign_nodes:
		_hide(view._sign_nodes[i])
	for k in 5:
		_sounds.append(TILE_AT + FALL + TILE_SPREAD * k / 4.0)
	_running = true
	_place()


func _process(delta: float) -> void:
	if not _running:
		return
	if _hold > 0:
		_hold -= 1
		return
	_t += minf(delta, MAX_STEP) * Tempo.rate()
	_place()
	while not _sounds.is_empty() and _t >= _sounds[0]:
		_sounds.pop_front()
		Audio.play("dice_settle", -14.0, randf_range(0.75, 0.95))
	if _t >= length():
		stop()
		done.emit()


## Gesamtdauer in Sekunden.
static func length() -> float:
	return maxf(CAMERA_SECONDS, maxf(TILE_AT + CHIP_DELAY + TILE_SPREAD, PIECE_AT + PIECE_SPREAD) + FALL + BOUNCE)


func is_running() -> bool:
	return _running


func stop() -> void:
	if not _running:
		return
	_running = false
	for p in _parts:
		if not p[4]:
			_set_part(p, 0.0)
	for n in _hidden:
		if is_instance_valid(n):
			n.visible = true
	_view.cam_override = {}


func _hide(n: Node3D) -> void:
	if n != null and n.visible:
		n.visible = false
		_hidden.append(n)


## Je Landfeld [Mitte, Rang 0..1]: spiralförmig von der Inselmitte nach außen.
func _tile_delays() -> Array:
	var land: Array = []
	for h in _view._board.hexes:
		if h.land:
			land.append(Vector2(h.pos))
	land.sort_custom(func(a: Vector2, b: Vector2):
		if absf(a.length() - b.length()) > 0.1:
			return a.length() < b.length()
		return a.angle() < b.angle())
	var out: Array = []
	for i in land.size():
		out.append([land[i], float(i) / maxf(1.0, land.size() - 1)])
	return out


## Nächstes Landfeld [Mitte, Rang]; leer, wenn keins näher als limit ist.
func _tile_at(rank: Array, pos: Vector3, limit: float) -> Array:
	var best := limit
	var out := []
	for r in rank:
		var d: float = r[0].distance_to(Vector2(pos.x, pos.z))
		if d < best:
			best = d
			out = r
	return out


func _rank_at(rank: Array, pos: Vector3, limit: float) -> float:
	return _tile_at(rank, pos, limit)[1]


## chip_delay: zusätzliche Wartezeit für alles auf der Chip-Terrasse (Zahlenchip, Punkte, Symbol).
func _add_multimesh(mm: MultiMesh, rank: Array, at: float, spread: float, limit: float, chip_delay := 0.0) -> void:
	for k in mm.instance_count:
		var xf := mm.get_instance_transform(k)
		var tile := _tile_at(rank, xf.origin, limit)
		if tile.is_empty():
			continue
		var d := Vector2(xf.origin.x, xf.origin.z) - Vector2(tile[0])
		# Die Feldplatte selbst sitzt genau in der Feldmitte, alles andere dort gehört zum Chip.
		var on_chip: bool = d.length() > 0.01 and d.distance_to(_view.TERRACE_C) < _view.TERRACE_R
		_add_part(mm, k, xf, at + spread * tile[1] + (chip_delay if on_chip else 0.0))


func _add_part(target, k: int, xf: Transform3D, at: float) -> void:
	var p := [target, k, xf, at, false]
	_parts.append(p)
	_set_part(p, HIDDEN_Y)


func _set_part(p: Array, dy: float) -> void:
	if not is_instance_valid(p[0]):
		return
	var xf: Transform3D = p[2]
	xf.origin.y += dy
	if p[1] < 0:
		p[0].transform = xf
	else:
		p[0].set_instance_transform(p[1], xf)


## Stand zur Zeit _t: fallende Teile und Kamera.
func _place() -> void:
	for p in _parts:
		if p[4] or _t < p[3]:
			continue
		var u: float = _t - p[3]
		if u >= FALL + BOUNCE:
			p[4] = true
			_set_part(p, 0.0)
		elif u >= FALL:
			_set_part(p, 0.07 * sin(PI * (u - FALL) / BOUNCE))
		else:
			_set_part(p, HEIGHT * (1.0 - pow(u / FALL, 2.0)))
	var goal: Dictionary = _view.camera_goal()
	if goal.is_empty():
		return
	var k := clampf(_t / CAMERA_SECONDS, 0.0, 1.0)
	k = k * k * k * (k * (k * 6.0 - 15.0) + 10.0)
	var off: Vector3 = goal.position - goal.target
	var tilt := lerpf(deg_to_rad(START_TILT), asin(off.y / off.length()), k)
	var yaw := lerp_angle(deg_to_rad(START_YAW), atan2(off.x, off.z), k)
	var dist := off.length() * lerpf(START_DIST, 1.0, k)
	var dir := Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt))
	_view.cam_override = {"position": goal.target + dir * dist, "target": goal.target}
