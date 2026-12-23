extends PanelContainer
## Holzknopf für Menüs (Designkonzept v2, Abschnitt 6 „Knopf“) – Basisknopf des UI-Kits. Kein Godot-Fokus:
## der Besitzer setzt focused und ruft press() auf.
## Feste Knöpfe (Regel von Mattis, docs/stil.md): Lage und Größe ändern sich nie – weder durch Fokus/Hover
## noch durch Druck oder Text. Fokus: Goldrand mit Schein und Zeiger links (gezeichnet, ohne Layout);
## Druck: kurz dunkler, Schrift 2 px tiefer (nur innerhalb der Fläche). Text wird verkleinert/gekürzt.

const UITheme = preload("res://scripts/ui/ui_theme.gd")

const PRESS_TIME := 0.06
const RELEASE_TIME := UITheme.T_FAST
const PRESS_SHADE := UITheme.PRESS_SHADE
const FONT_SIZE := UITheme.FS_LEAD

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
	_normal = UITheme.button_box("normal", UITheme.R_L)
	_focus = UITheme.button_box("focus", UITheme.R_L)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", UITheme.font_bold())
	add_child(_label)
	UITheme.fit_text(_label, FONT_SIZE, UITheme.FS_BODY)
	_apply_focus(false)


func setup(item_id: String, text: String) -> void:
	id = item_id
	UITheme.set_fit_text(_label, text)


func text() -> String:
	return _label.text


func _apply_focus(animate: bool) -> void:
	add_theme_stylebox_override("panel", _focus if focused else _normal)
	_label.add_theme_color_override("font_color", UITheme.FOCUS_TEXT if focused else UITheme.PARCHMENT)
	queue_redraw()


## Kurze Druck-Animation (Bestätigen). Sofort sichtbar: schon im selben Bild dunkel und die Schrift 2 px tiefer,
## dann hellt der Knopf auf. Schnelle Klicks hintereinander starten von der Ruhelage (die Schrift wandert nie weg).
func press() -> void:
	_kill()
	if not is_inside_tree():
		return
	var rest := _label.position.y
	_press_rest = rest
	modulate = PRESS_SHADE
	_label.position.y = rest + 2.0
	# Aufhellen erst ab dem nächsten Bild: Ein langes Bild (Ruckler) würde den Druck sonst schon vor dem
	# Zeichnen wieder auflösen, und er wäre nie zu sehen.
	var gen := _press_gen
	await get_tree().process_frame
	if gen != _press_gen or not is_inside_tree():
		return
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(PRESS_TIME)
	_tween.tween_property(self, "modulate", Color.WHITE, RELEASE_TIME)
	_tween.parallel().tween_property(_label, "position:y", rest, RELEASE_TIME)
	_tween.tween_callback(func(): _press_rest = NAN)


## Ruhelage der Schrift während einer Druck-Animation (NAN = keine läuft).
var _press_rest := NAN
## Zählt Drücke; ein noch wartender Druck startet sein Aufhellen nicht, wenn inzwischen neu gedrückt wurde.
var _press_gen := 0


func _kill() -> void:
	_press_gen += 1
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if not is_nan(_press_rest):
		_label.position.y = _press_rest
		_press_rest = NAN
	modulate = Color.WHITE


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
