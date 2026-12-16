extends PanelContainer
## Holzknopf für Menüs (Designkonzept v2, Abschnitt 6 „Knopf“). Kein Godot-Fokus: der Besitzer setzt
## focused und ruft press() auf. Fokus: Goldrand, Skala 1,06 in 90 ms, Zeiger links.
## Druck: Skala 0,96 und 2 px tiefer in 60 ms, federt in 120 ms zurück.

const UITheme = preload("res://scripts/ui/ui_theme.gd")

const FOCUS_SCALE := 1.06
const FOCUS_TIME := 0.09
const PRESS_SCALE := 0.96
const PRESS_TIME := 0.06
const RELEASE_TIME := 0.12

var id := ""
var focused := false:
	set(v):
		if v == focused:
			return
		focused = v
		_apply_focus(true)
var _label: Label
var _tween: Tween
var _normal: StyleBox
var _focus: StyleBox


func _init() -> void:
	custom_minimum_size = Vector2(300, 56)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# UI-Kit: Holz mit Messingkante, Fokus mit Goldrand und warmem Schein (ui_theme.button_box).
	_normal = UITheme.button_box("normal", 12)
	_focus = UITheme.button_box("focus", 12)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", UITheme.font_bold())
	_label.add_theme_font_size_override("font_size", 26)
	add_child(_label)
	resized.connect(func(): pivot_offset = size * 0.5)
	_apply_focus(false)


func setup(item_id: String, text: String) -> void:
	id = item_id
	_label.text = text


func text() -> String:
	return _label.text


func _apply_focus(animate: bool) -> void:
	add_theme_stylebox_override("panel", _focus if focused else _normal)
	_label.add_theme_color_override("font_color", UITheme.GOLD.lerp(UITheme.PARCHMENT, 0.35) if focused else UITheme.PARCHMENT)
	var target := Vector2.ONE * (FOCUS_SCALE if focused else 1.0)
	_kill()
	if animate and is_inside_tree():
		_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "scale", target, FOCUS_TIME)
	else:
		scale = target
	queue_redraw()


## Kurze Druck-Animation (Bestätigen).
func press() -> void:
	_kill()
	if not is_inside_tree():
		return
	var base := Vector2.ONE * (FOCUS_SCALE if focused else 1.0)
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE * PRESS_SCALE, PRESS_TIME)
	_tween.parallel().tween_property(_label, "position:y", _label.position.y + 2.0, PRESS_TIME)
	_tween.tween_property(self, "scale", base, RELEASE_TIME).set_trans(Tween.TRANS_BACK)
	_tween.parallel().tween_property(_label, "position:y", _label.position.y, RELEASE_TIME)


func _kill() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()


func _draw() -> void:
	UITheme.draw_corner_studs(self, Rect2(Vector2.ZERO, size), 8.0, 2.6)
	if not focused:
		return
	# Zeiger: kleine goldene Raute links vor dem Knopf.
	var c := Vector2(-16, size.y * 0.5)
	var r := 8.0
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	draw_colored_polygon(pts, UITheme.GOLD)
	pts.append(pts[0])
	draw_polyline(pts, UITheme.INK, 2.0, true)
