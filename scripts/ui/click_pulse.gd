extends Control
## Klick-Rückmeldung am Mauszeiger: Trifft ein Linksklick etwas Wählbares, wächst dort im selben Bild ein
## kleiner goldener Ring und verblasst (≈ 0,2 s). Liegt über allem, fängt keine Maus, verschiebt nichts.

const UITheme = preload("res://scripts/ui/ui_theme.gd")

const TIME := UITheme.T_STD
const R_FROM := 5.0
const R_TO := 20.0

## Laufende Ringe: [Position, Alter in Sekunden].
var _rings: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func pulse(pos: Vector2) -> void:
	_rings.append([pos, 0.0])
	if _rings.size() > 6:
		_rings.pop_front()
	set_process(true)
	queue_redraw()


func ring_count() -> int:
	return _rings.size()


func _process(delta: float) -> void:
	for r in _rings:
		r[1] += delta
	_rings = _rings.filter(func(r): return r[1] < TIME)
	if _rings.is_empty():
		set_process(false)
	queue_redraw()


func _draw() -> void:
	for r in _rings:
		var t: float = clampf(r[1] / TIME, 0.0, 1.0)
		var e := 1.0 - (1.0 - t) * (1.0 - t)
		var rad := lerpf(R_FROM, R_TO, e)
		var a := 0.75 * (1.0 - t)
		draw_arc(r[0], rad, 0.0, TAU, 32, Color(UITheme.WOOD_DARK, a * 0.5), 4.5, true)
		draw_arc(r[0], rad, 0.0, TAU, 32, Color(UITheme.GOLD, a), 2.5, true)
