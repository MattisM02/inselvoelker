extends PanelContainer
## Knopf für Menüs und Tafeln (DESIGN.md „Knopf“) – Basisknopf des UI-Kits in vier Rollen (role) und fünf
## Zuständen. Kein Godot-Fokus: der Besitzer setzt focused (gewählt), hovered (Maus darüber), disabled (gesperrt)
## und ruft press() auf.
## Feste Knöpfe (Regel von Mattis, docs/stil.md): Lage und Größe ändern sich nie – weder durch Fokus/Hover
## noch durch Druck oder Text; auch die Schrift steht still. Gewählt: zweite Außenlinie in Goldlicht, Rauten links
## und rechts, weicher Schein (außerhalb der Fläche gezeichnet, ohne Layout). Gedrückt: Fläche dunkler, Schatten
## von oben nach innen. Gesperrt: Asche und ein Schloss vor dem Text. Text wird verkleinert/gekürzt.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")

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
## Rolle: "neutral", "haupt" (die eine Hauptaktion), "ja" (Bestätigen), "nein" (Abbrechen, Gefahr).
var role := "neutral":
	set(v):
		role = v
		_apply_focus(false)
var hovered := false:
	set(v):
		if v == hovered:
			return
		hovered = v
		_apply_focus(false)
var disabled := false:
	set(v):
		if v == disabled:
			return
		disabled = v
		_apply_focus(false)
## Größte Schriftgröße des Texts (wird bei langem Text verkleinert). Klein 19 (Höhe 40), normal 22 (48), groß 26 (56+).
var font_size := FONT_SIZE:
	set(v):
		font_size = v
		if _label != null:
			UITheme.fit_text(_label, UITheme.fs(v), UITheme.fs(UITheme.FS_SMALL))
var _label: Label
var _tween: Tween
var _down := false


func _init() -> void:
	custom_minimum_size = Vector2(300, 56)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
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


## Zustand für ui_theme.button_box: gesperrt vor gedrückt vor gewählt vor Maus darüber.
func state() -> String:
	if disabled:
		return "disabled"
	if _down:
		return "pressed"
	if focused:
		return "focus"
	return "hover" if hovered else "normal"


func _apply_focus(_animate: bool) -> void:
	if _label == null:
		return
	var st := state()
	var box: StyleBox = UITheme.button_box(st, UITheme.R_M, role)
	if disabled:
		# Platz für das Schloss: Der Text rückt nach rechts, der Knopf bleibt gleich groß.
		box = box.duplicate()
		box.content_margin_left += _lock_px() + 4.0
	add_theme_stylebox_override("panel", box)
	_label.add_theme_color_override("font_color", UITheme.button_text(st, role))
	_label.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.18) if role == "haupt" and not disabled else Color(0.06, 0.04, 0.02, 0.4))
	queue_redraw()


## Kurze Druck-Animation (Bestätigen). Sofort sichtbar: schon im selben Bild dunkel mit Schatten von oben,
## dann hellt der Knopf auf. Die Schrift bleibt stehen.
func press() -> void:
	_kill()
	if not is_inside_tree():
		return
	modulate = PRESS_SHADE
	_down = true
	_apply_focus(false)
	# Aufhellen erst ab dem nächsten Bild: Ein langes Bild (Ruckler) würde den Druck sonst schon vor dem
	# Zeichnen wieder auflösen, und er wäre nie zu sehen.
	var gen := _press_gen
	await get_tree().process_frame
	if gen != _press_gen or not is_inside_tree():
		return
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(PRESS_TIME)
	_tween.tween_callback(_release)
	_tween.tween_property(self, "modulate", Color.WHITE, RELEASE_TIME)


func _release() -> void:
	_down = false
	_apply_focus(false)


## Zählt Drücke; ein noch wartender Druck startet sein Aufhellen nicht, wenn inzwischen neu gedrückt wurde.
var _press_gen := 0


func _kill() -> void:
	_press_gen += 1
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _down:
		_down = false
		_apply_focus(false)
	modulate = Color.WHITE


## Seitenwechsel (Mattis 23.12.2026: „Wenn man im Menü zurückgeht, sieht der Knopf noch ausgewählt aus“):
## Das Hauptmenü nimmt seine Knöpfe direkt nach dem Druck aus dem Baum, das Aufhellen lief dann nie, der
## Knopf blieb dunkel gedrückt. Beim Verlassen gilt wieder Grundzustand; gewählt ist nur, was focused hat.
func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		_kill()
		hovered = false


func _lock_px() -> float:
	return clampf(custom_minimum_size.y * 0.42, 14.0, 22.0)


## Gesperrt ist nie nur Farbe: ein Schloss vor dem Text.
func _draw() -> void:
	if not disabled:
		return
	var font := _label.get_theme_font("font")
	var fs := _label.get_theme_font_size("font_size")
	var tw := font.get_string_size(_label.atr(_label.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var px := _lock_px()
	var x := maxf(6.0, _label.position.x + (_label.size.x - minf(tw, _label.size.x)) * 0.5 - px - 4.0)
	draw_texture_rect(KtArt.icon("schloss", px, UITheme.ASH_TEXT, UITheme.ASH), Rect2(x, (size.y - px) * 0.5, px, px), false)
