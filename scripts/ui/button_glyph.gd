extends Control
## Tastenbild nach Lage (Designkonzept v2): eine Raute aus vier Tasten, die gemeinte ist gefüllt.
## Bestätigen = unten, Zurück = rechts, X = links, Y = oben. So stimmt das Bild für jedes Gamepad
## (auch quer gehaltene Joy-Cons). Start zeigt die Beschriftung des Geräts (+, −, Menü, Options),
## Tastatur eine Tastenkappe mit Beschriftung. Keine Herstellerlogos.

const ControllerType = preload("res://scripts/ui/controller_type.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

var kind := "generic":
	set(v):
		kind = v
		_refit()
var cmd: StringName = &"accept":
	set(v):
		cmd = v
		_refit()
## Kantenlänge des Symbols (Pixel).
var glyph_size := 30.0:
	set(v):
		glyph_size = v
		_refit()
var fill := UITheme.GOLD_LIGHT
## Tastenkappe (Pergament) mit dunklerer Unterkante und Linie; nicht gemeinte Tasten der Raute.
const CAP := Color("#eadbb6")
const CAP_EDGE := Color("#a8946a")
const CAP_LINE := Color("#6f5c3a")
const DOT_OFF := Color("#7d7259")
static var _caps := {}


static func _cap_box(col: Color, px: float) -> StyleBoxFlat:
	var key := "%s|%d" % [col.to_html(), int(px)]
	if not _caps.has(key):
		var box := StyleBoxFlat.new()
		box.bg_color = col
		box.border_color = CAP_LINE
		box.set_border_width_all(1)
		box.set_corner_radius_all(maxi(3, int(px * 0.17)))
		box.anti_aliasing = true
		_caps[key] = box
	return _caps[key]


static func make(device_kind: String, command: StringName, px := 30.0) -> Control:
	var g = load("res://scripts/ui/button_glyph.gd").new()
	# Touch: kein Tastenbild (leer, nimmt keinen Platz); die Hinweiszeile zeigt dann Knöpfe mit Text.
	g.kind = ControllerType.eff(device_kind)
	g.cmd = command
	g.glyph_size = px
	return g


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Richtungen (bewegen, hoch/runter, links/rechts): kleines Steuerkreuz statt Wörtern, für jedes Gerät.
const DPAD := {&"move": [0, 1, 2, 3], &"updown": [0, 2], &"leftright": [1, 3],
	&"up": [0], &"right": [1], &"down": [2], &"left": [3]}
## Einzelne Richtungen: auf der Tastatur die Pfeiltaste (Kappe), auf Gamepads das Steuerkreuz.
const SINGLE_DIRS: Array[StringName] = [&"up", &"right", &"down", &"left"]


func _uses_cap() -> bool:
	if DPAD.has(cmd):
		return kind == "keyboard" and cmd in SINGLE_DIRS
	return kind == "keyboard" or cmd == &"start" or ControllerType.position(kind, cmd) < 0


func _label() -> String:
	# Nur Tastatur-Hinweise (z. B. Code-Eingabe): feste Tasten statt Befehlen.
	if cmd == &"backspace":
		return ControllerType.keycode_label(KEY_BACKSPACE)
	if cmd == &"paste":
		return ControllerType.combo("V")
	if cmd == &"enter":
		return ControllerType.keycode_label(KEY_ENTER)
	if cmd == &"copy":
		return ControllerType.combo("C") if kind == "keyboard" else ControllerType.button_text(kind, &"lt")
	if cmd == &"explain":
		return ControllerType.explain_label(kind)
	if cmd == &"volk":
		return ControllerType.volk_label(kind)
	if kind == "keyboard":
		if cmd == &"zoom" or cmd == &"move":
			return ControllerType.button_text(kind, cmd)
		return ControllerType.key_label(cmd)
	if cmd == &"start":
		return ControllerType.start_label(kind)
	if cmd in [&"zoom", &"lt", &"rt", &"lb", &"rb"]:
		return ControllerType.button_text(kind, cmd)
	return str(cmd).to_upper()


func _refit() -> void:
	if kind == "touch":
		custom_minimum_size = Vector2.ZERO
		queue_redraw()
		return
	var w := glyph_size
	if _uses_cap():
		var f := UITheme.font_bold()
		var fs := int(glyph_size * 0.55)
		w = maxf(glyph_size, f.get_string_size(tr(_label()), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + glyph_size * 0.55)
	custom_minimum_size = Vector2(w, glyph_size)
	queue_redraw()


func _draw() -> void:
	if kind == "touch":
		return
	var s := Vector2(custom_minimum_size.x, glyph_size)
	var ink := UITheme.INK
	if _uses_cap():
		# Tastenkappe aus Pergament: feine Tuschelinie, unten eine dunklere Kante (Kartentisch, DESIGN.md).
		var r := Rect2(Vector2(1, 1), s - Vector2(2, 2))
		draw_style_box(_cap_box(CAP_EDGE, glyph_size), r)
		draw_style_box(_cap_box(CAP, glyph_size), Rect2(r.position, r.size - Vector2(0, 2)))
		var f := UITheme.font_bold()
		var fs := int(glyph_size * 0.55)
		var txt := tr(_label())
		var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# Großbuchstabenhöhe ca. 0,68 der Schriftgröße; Mitte der Kappe liegt wegen der dicken Unterkante etwas höher.
		var base := r.position.y + (r.size.y - 2.0) * 0.5 + fs * 0.34
		draw_string(f, Vector2(r.position.x + (r.size.x - tw) * 0.5, base), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		return
	if DPAD.has(cmd):
		_draw_dpad(s, ink)
		return
	var c := s * 0.5
	var d := glyph_size * 0.31
	var rad := glyph_size * 0.17
	var want: int = ControllerType.position(kind, cmd)
	var offsets := [Vector2(0, -d), Vector2(d, 0), Vector2(0, d), Vector2(-d, 0)]
	for i in 4:
		var p: Vector2 = c + offsets[i]
		if i == want:
			draw_circle(p, rad + 1.6, UITheme.INK_BAND, true, -1.0, true)
			draw_circle(p, rad, fill, true, -1.0, true)
		else:
			draw_circle(p, rad * 0.78 + 1.2, Color(UITheme.INK_BAND, 0.85), true, -1.0, true)
			draw_circle(p, rad * 0.78, DOT_OFF, true, -1.0, true)


## Deckkraft der nicht gemeinten Arme: bei 0,55 waren „links/rechts“ und „hoch/runter“ im 22er-Bild kaum zu
## unterscheiden (Helligkeit 0,16 gegen 0,44); so liegt sie bei rund 0,08.
const DPAD_OFF := 0.3


## Steuerkreuz: vier Arme, die gemeinten gefüllt (gold), die anderen blass.
func _draw_dpad(s: Vector2, ink: Color) -> void:
	var c := s * 0.5
	var arm := glyph_size * 0.3
	var th := glyph_size * 0.3
	var dirs := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	draw_rect(Rect2(c - Vector2(th, th) * 0.5 - Vector2(2, 2), Vector2(th, th) + Vector2(4, 4)), ink)
	for i in 4:
		var d: Vector2 = dirs[i]
		var center: Vector2 = c + d * (th * 0.5 + arm * 0.5)
		var sz := Vector2(arm, th) if d.y == 0 else Vector2(th, arm)
		draw_rect(Rect2(center - sz * 0.5 - Vector2(2, 2), sz + Vector2(4, 4)), ink)
	draw_rect(Rect2(c - Vector2(th, th) * 0.5, Vector2(th, th)), Color("#6b5f47"))
	for i in 4:
		var d: Vector2 = dirs[i]
		var center: Vector2 = c + d * (th * 0.5 + arm * 0.5)
		var sz := Vector2(arm, th) if d.y == 0 else Vector2(th, arm)
		draw_rect(Rect2(center - sz * 0.5, sz), fill if (DPAD[cmd] as Array).has(i) else Color("#6b5f47"))
