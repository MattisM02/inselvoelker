extends RefCounted
## Cursor-Navigation auf dem Brett (Ecken, Kanten, Felder): Richtung aus Stick (frei in 360°), Steuerkreuz
## und Tastatur (auch diagonal mit zwei Tasten), dazu Weiterschalten durch alle Ziele (siehe
## BoardView.cycle_selection). Spiel und Tutorial nutzen dieselbe Logik.
##
## Diagonalen ohne Verzögerung: Der erste Richtungsdruck springt sofort. Kommt innerhalb von UPGRADE_S ein
## zweiter dazu (zweite Taste, zweite Stickachse), wird derselbe Sprung vom vorherigen Platz aus mit der
## kombinierten Richtung neu berechnet: zwei Tasten ergeben genau einen Diagonalsprung.

const DIRS := {&"up": Vector2.UP, &"down": Vector2.DOWN, &"left": Vector2.LEFT, &"right": Vector2.RIGHT}
const UPGRADE_S := 0.12

var _prev := -1
var _last_ms := -100000
var _last_vec := Vector2.ZERO
var _last_dev := -99


static func is_dir(cmd: StringName) -> bool:
	return DIRS.has(cmd)


## Neuer Platz nach einem Richtungsbefehl. vec: Richtung (InputRouter.nav_vector); now_ms für Tests.
func step(view, kind: String, ids: Array, sel: int, device: int, vec: Vector2, now_ms := -1) -> int:
	if vec.length() < 0.01:
		return sel
	var now := now_ms if now_ms >= 0 else Time.get_ticks_msec()
	var base := sel
	if device == _last_dev and now - _last_ms < int(UPGRADE_S * 1000.0) and _prev >= 0 and ids.has(_prev):
		if vec.normalized().is_equal_approx(_last_vec):
			return sel  # dieselbe Richtung gleich nochmal (zweite Achse/Tastenwiederholung): kein Doppelsprung
		base = _prev
	else:
		_prev = sel
	_last_ms = now
	_last_vec = vec.normalized()
	_last_dev = device
	return view.step_selection(kind, ids, base, vec)


func reset() -> void:
	_prev = -1
	_last_ms = -100000
	_last_vec = Vector2.ZERO
	_last_dev = -99
