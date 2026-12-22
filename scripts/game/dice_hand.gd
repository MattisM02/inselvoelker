extends RefCounted
## Würfel in der Hand, gemeinsam für klassisches Spiel, Tutorial und Archipel (Mattis 22.12., K-04):
## A halten schüttelt die Würfel, Loslassen wirft; je länger gehalten, desto kräftiger (nur die Flugbahn,
## das Ergebnis bleibt Zufall). Schütteln des Controllers wirft auch, aber erst bei mehreren kräftigen
## Rucken kurz hintereinander: Hinlegen oder Anstoßen wirft nicht.
## Werte in balance.json unter dice: hold_full, hold_max, shake_g, shake_jerks, shake_window, shake_min, shake_force.

const DiceInput = preload("res://scripts/game/dice_input.gd")
const NONE := -2

## BoardView mit hold_dice(on, power).
var view: Object
var cfg: Dictionary = {}
## Gerät, das die Würfel hält (NONE = niemand), und wie lange schon.
var dev := NONE
var held := 0.0
var _rattle := 0.0
## Schütteln: Gerät mit Bewegungssensor, geglättete Beschleunigung, Zeitpunkte der letzten Rucke.
var shake_dev := NONE
var _avg := Vector3.INF
var _jerk_on := false
var _jerks: Array[float] = []
var _clock := 0.0


func _init(board_view: Object = null, dice_cfg: Dictionary = {}) -> void:
	view = board_view
	cfg = dice_cfg


func holding() -> bool:
	return dev != NONE


## Wurfkraft 0..1 nach der bisherigen Haltedauer.
func force() -> float:
	return DiceInput.hold_force(held, float(cfg.get("hold_full", 1.2)))


## A gedrückt: in die Hand nehmen (nur wenn niemand hält).
func grab(device: int) -> void:
	if dev != NONE:
		return
	dev = device
	held = 0.0
	_rattle = 0.0
	if view != null:
		view.hold_dice(true, 0.0)
	_rattle_sound(0.0)


## Aus der Hand legen, ohne zu werfen.
func drop() -> void:
	if dev == NONE:
		return
	dev = NONE
	held = 0.0
	if view != null and is_instance_valid(view):
		view.hold_dice(false)


## Losgelassen: Kraft des Wurfs (>= 0), wenn es die haltende Taste war; sonst -1.
func release(device: int, cmd: StringName) -> float:
	if cmd != &"accept" or device != dev or dev == NONE:
		return -1.0
	var f := force()
	drop()
	return f


## Zugbeginn: Schütteln für dieses Gerät erkennen (nur mit Bewegungssensor).
func start_shake(device: int) -> void:
	stop_shake()
	if DiceInput.can_shake(device):
		shake_dev = device
		Input.set_joy_motion_sensors_enabled(device, true)


func stop_shake() -> void:
	if shake_dev != NONE:
		Input.set_joy_motion_sensors_enabled(shake_dev, false)
	shake_dev = NONE
	_avg = Vector3.INF
	_jerk_on = false
	_jerks.clear()


func can_shake() -> bool:
	return shake_dev != NONE


## Je Bild, solange gewürfelt werden darf (active) und keine Pause ist. Gibt die Wurfkraft zurück,
## wenn jetzt geworfen werden soll (zu lange gehalten oder geschüttelt), sonst -1.
func tick(delta: float, active: bool) -> float:
	if not active:
		drop()
		return -1.0
	_clock += delta
	if dev != NONE:
		held += delta
		var f := force()
		if view != null:
			view.hold_dice(true, f)
		_rattle += delta
		if _rattle >= lerpf(0.34, 0.2, f):
			_rattle = 0.0
			_rattle_sound(f)
		if held >= float(cfg.get("hold_max", 4.0)):
			drop()
			return f
	if shake_dev != NONE:
		var acc := Input.get_joy_accelerometer(shake_dev)
		var grav := Input.get_joy_gravity(shake_dev).length()
		if _avg == Vector3.INF:
			_avg = acc
		else:
			_avg = _avg.lerp(acc, 1.0 - exp(-delta * 3.0))
			if feed(DiceInput.is_shake(acc, _avg, grav if grav > 0.1 else 9.81, float(cfg.get("shake_g", 2.2)))):
				drop()
				return float(cfg.get("shake_force", 0.7))
	return -1.0


## Ein Bild der Ruckerkennung (jerk = Ruck über der Schwelle). Wurf erst, wenn shake_jerks Rucke
## (jeweils neu angesetzt) in shake_window Sekunden kommen und mindestens shake_min Sekunden auseinander liegen.
func feed(jerk: bool) -> bool:
	var rising := jerk and not _jerk_on
	_jerk_on = jerk
	var window := float(cfg.get("shake_window", 0.8))
	while not _jerks.is_empty() and _clock - _jerks[0] > window:
		_jerks.pop_front()
	if not rising:
		return false
	_jerks.append(_clock)
	if _jerks.size() >= int(cfg.get("shake_jerks", 3)) and _jerks[-1] - _jerks[0] >= float(cfg.get("shake_min", 0.2)):
		_jerks.clear()
		return true
	return false


## Für Tests: Uhr der Ruckerkennung weiterstellen.
func advance(delta: float) -> void:
	_clock += delta


## Klappern über den Audio-Autoload (zur Laufzeit gesucht: Tests laden dieses Skript ohne Autoloads).
static func _rattle_sound(power: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: Node = tree.root.get_node_or_null(^"Audio") if tree != null else null
	if audio != null:
		audio.play_dice_rattle(power)
