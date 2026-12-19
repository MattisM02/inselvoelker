extends Node
## Töne der Schiffe (tools/make_ship_sfx.py): leise Fahrtschleife aus Bugwasser und Knarren, dazu Segel beim Ablegen und
## Holz am Steg beim Anlegen. Lautstärke nach Tempo und Nähe der Kamera, Stereo nach Lage im Bild. Bus „Umgebung“.
## Damit es nie nervt: höchstens zwei Schleifen und ein Einzelton zugleich, dazwischen immer eine Pause.

const Settings = preload("res://scripts/core/settings.gd")
const DIR := "res://assets/sfx/"
const LOOPS := 2
## Kamera-Abstand: bis NEAR volle Lautstärke, ab FAR unhörbar.
const NEAR := 4.0
const FAR := 17.0
## Kleinster Abstand zwischen zwei Einzeltönen in Sekunden; sparsam (klassisches Meer, Händler) das Vierfache.
const GAP := 2.5
## Darunter lohnt kein Ton (Anteil der Lautstärke).
const FLOOR := 0.03
## Jedes wievielte Ablegen die kleine Glocke hören lässt.
const BELL_EVERY := 6

## Still, solange Pause oder ein Menü offen ist.
var quiet := false
var sparse := false
## Wie oft jeder Ton ausgelöst wurde (Tests).
var played := {}
var _loops: Array[AudioStreamPlayer2D] = []
var _keys: Array = []  # Schiff je Schleife
var _level: Array[float] = []
var _one: AudioStreamPlayer2D
var _bell: AudioStreamPlayer2D
var _wait := 0.0
var _left := 0
var _cam: Camera3D


func _init() -> void:
	for i in LOOPS:
		var p := _player()
		p.stream = load(DIR + "ship_sail.ogg")
		p.stream.loop = true
		p.pitch_scale = 0.94 + 0.11 * i
		_loops.append(p)
		_keys.append(null)
		_level.append(0.0)
	_one = _player()
	_bell = _player()
	_bell.stream = load(DIR + "ship_bell.ogg")


func _player() -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()
	p.bus = Settings.BUS_AMBIENT
	p.max_distance = 100000.0  # die Lautstärke rechnet near()
	p.volume_db = -80.0
	add_child(p)
	return p


## Anteil der Lautstärke an der Stelle at: 1 = ganz nah, 0 = weit weg oder außerhalb des Bilds.
func near(at: Vector3) -> float:
	if _cam == null or not _cam.is_inside_tree() or _cam.is_position_behind(at):
		return 0.0
	var size := _cam.get_viewport().get_visible_rect().size
	var px := _cam.unproject_position(at)
	var beyond := maxf(maxf(-px.x, px.x - size.x) / size.x, maxf(-px.y, px.y - size.y) / size.y)
	return pow(1.0 - smoothstep(NEAR, FAR, _cam.global_position.distance_to(at)), 2.0) * (1.0 - smoothstep(0.0, 0.25, beyond))


## Je Bild: sources = [[Schlüssel, Ort, Tempo 0..1], ...] aller sichtbaren Schiffe.
func advance(delta: float, camera: Camera3D, sources: Array) -> void:
	_cam = camera
	_wait = maxf(0.0, _wait - delta)
	var loud := []
	for s in sources:
		var v := 0.0 if quiet else near(s[1]) * smoothstep(0.05, 1.0, s[2]) * (0.6 if sparse else 1.0)
		if v > FLOOR:
			loud.append([v, s[0], s[1]])
	loud.sort_custom(func(a, b): return a[0] > b[0])
	for i in LOOPS:
		var goal := 0.0
		var mine := loud.filter(func(l): return l[1] == _keys[i])
		if not mine.is_empty() and loud.find(mine[0]) < LOOPS + 1:
			goal = mine[0][0]
			_put(_loops[i], mine[0][2])
		# Erst ausblenden, dann das Schiff wechseln: kein Sprung.
		_level[i] = move_toward(_level[i], goal, delta * (3.0 if quiet else 0.8))
		if _level[i] <= 0.0:
			_loops[i].stop()
			_keys[i] = null
			for l in loud:
				if not _keys.has(l[1]):
					_keys[i] = l[1]
					break
		else:
			_loops[i].volume_db = linear_to_db(_level[i])
			if not _loops[i].playing and _can_play():
				_loops[i].play(randf() * 7.0)
	if quiet:
		for p in [_one, _bell]:
			if p.playing:
				p.volume_db -= delta * 120.0
				if p.volume_db < -60.0:
					p.stop()


## Einzelton: kind = "off" (Ablegen) oder "land" (Anlegen) an der Stelle at; seldom = noch sparsamer (Händler).
func hit(kind: String, at: Vector3, seldom := false) -> void:
	var v := near(at)
	if quiet or _wait > 0.0 or v < FLOOR:
		return
	_wait = GAP * (4.0 if sparse or seldom else 1.0)
	_sound(_one, at, v)
	_one.stream = load(DIR + "ship_%s_%d.ogg" % [kind, randi() % 3 + 1])
	_note("ship_" + kind)
	if _can_play():
		_one.play()
	if kind == "off":
		_left += 1
		if _left % BELL_EVERY == 0:
			_sound(_bell, at, v)
			_note("ship_bell")
			if _can_play():
				_bell.play()


func _sound(p: AudioStreamPlayer2D, at: Vector3, v: float) -> void:
	p.volume_db = linear_to_db(v) + randf_range(-2.0, 0.0)
	p.pitch_scale = randf_range(0.93, 1.07)
	_put(p, at)


func _note(sound: String) -> void:
	played[sound] = int(played.get(sound, 0)) + 1


func _put(p: AudioStreamPlayer2D, at: Vector3) -> void:
	if not _cam.is_position_behind(at):
		p.global_position = _cam.unproject_position(at)


func _can_play() -> bool:
	return is_inside_tree() and DisplayServer.get_name() != "headless"


func _exit_tree() -> void:
	for p in _loops + [_one, _bell]:
		p.stop()
