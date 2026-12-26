extends Control
## Online-Chat im Dorf (Kern 6): Anzeige und Eingabe zu net_chat.gd, im Stil des Kartentischs.
## - Fester Knopf rechts neben der Pause (Sprechblase, „T“): Klick oder Tippen öffnet die Eingabe; Taste T ebenso.
## - Links unter dem Vorrat die letzten Zeilen (Name in der Farbe des Volks, dann der Text); jede blendet nach
##   SHOW_S Sekunden aus, bei offener Eingabe stehen die letzten LINES_OPEN.
## - Beim Tippen fängt die Tafel alle Tasten ab (vor dem InputRouter: Szene vor Autoload), damit WASD, Leertaste und
##   Enter nicht das Dorf steuern. Enter schickt, Esc schließt, Rücktaste löscht. Am Finger: Bildschirmtastatur.
## Offline gibt es keinen Chat (d_screen.gd legt die Tafel nur online an).

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")
const NetChat = preload("res://scripts/net/net_chat.gd")

const BUTTON := Rect2(848, 12, 50, 46)
const LOG_POS := Vector2(14, 122)
const LOG_W := 380.0
const LINE_H := 20.0
const LINES_SHOWN := 5
const LINES_OPEN := 8
const SHOW_S := 20.0
const FADE_S := 2.0

var chat: NetChat
## (Platz) -> Name, (Platz) -> Volk (für die Farbe).
var name_of := Callable()
var people_of := Callable()
## () -> darf der Chat gerade Eingaben nehmen (nicht pausiert, kein Menü)?
var active := Callable()
var open := false
var draft := ""
var hover := false
var _redraw_t := 0.0


func _init(net_chat: NetChat = null) -> void:
	chat = net_chat
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if chat != null:
		chat.received.connect(func(_p, _t): queue_redraw())


func _process(delta: float) -> void:
	# Ausblenden: höchstens viermal je Sekunde neu zeichnen, und nur solange Zeilen sichtbar sind.
	_redraw_t += delta
	if _redraw_t >= 0.25 and (open or not _visible_lines().is_empty()):
		_redraw_t = 0.0
		queue_redraw()


func _can() -> bool:
	return chat != null and is_visible_in_tree() and (not active.is_valid() or bool(active.call()))


func toggle(on: bool) -> void:
	if open == on:
		return
	open = on
	if not on:
		draft = ""
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) and InputRouter.touch_mode:
		if on:
			DisplayServer.virtual_keyboard_show("", Rect2(), DisplayServer.KEYBOARD_TYPE_DEFAULT, NetChat.MAX_LEN)
		else:
			DisplayServer.virtual_keyboard_hide()
	queue_redraw()


## Eingabe abschicken: true, wenn die Zeile hinausging (dann schließt die Eingabe).
func submit() -> bool:
	var ok := chat.say(draft)
	if ok or NetChat.clean(draft) == "":
		toggle(false)
	queue_redraw()
	return ok


func _input(event: InputEvent) -> void:
	if not _can():
		if open:
			toggle(false)
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if BUTTON.has_point(event.position):
			toggle(not open)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		var h := BUTTON.has_point(event.position)
		if h != hover:
			hover = h
			queue_redraw()
		return
	if event is InputEventScreenTouch and event.pressed and BUTTON.has_point(event.position):
		toggle(not open)
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey:
		return
	var k := event as InputEventKey
	if not open:
		if k.pressed and not k.echo and k.keycode == KEY_T and not (k.ctrl_pressed or k.alt_pressed or k.meta_pressed):
			toggle(true)
			get_viewport().set_input_as_handled()
		return
	# Offen: jede Taste gehört dem Chat.
	get_viewport().set_input_as_handled()
	if not k.pressed:
		return
	match k.keycode:
		KEY_ESCAPE:
			toggle(false)
		KEY_ENTER, KEY_KP_ENTER:
			submit()
		KEY_BACKSPACE:
			draft = draft.substr(0, maxi(0, draft.length() - 1))
			queue_redraw()
		_:
			if k.unicode >= 32 and draft.length() < NetChat.MAX_LEN:
				draft += char(k.unicode)
				queue_redraw()


## Zeilen, die gerade zu sehen sind, mit ihrer Deckkraft: [[Zeile, Alpha], …], älteste zuerst.
func _visible_lines() -> Array:
	if chat == null:
		return []
	var now := float(chat.clock.call())
	var out: Array = []
	var from := maxi(0, chat.lines.size() - (LINES_OPEN if open else LINES_SHOWN))
	for i in range(from, chat.lines.size()):
		var ln: Dictionary = chat.lines[i]
		var age := (now - float(ln.ms)) / 1000.0
		var a := 1.0 if open else clampf((SHOW_S - age) / FADE_S, 0.0, 1.0)
		if a > 0.0:
			out.append([ln, a])
	return out


func _draw() -> void:
	if chat == null:
		return
	# Knopf: Sprechblase, klein das „T“ der Taste.
	UITheme.kt("tafel", "focus" if hover or open else "").draw(get_canvas_item(), BUTTON)
	var c := BUTTON.get_center() + Vector2(0, -2)
	var col := UITheme.GOLD_LIGHT if hover or open else UITheme.OLD_GOLD
	var bubble := PackedVector2Array()
	for k in 16:
		bubble.append(c + Vector2(cos(TAU * k / 16.0) * 13.0, sin(TAU * k / 16.0) * 9.0))
	draw_colored_polygon(bubble, col)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 6), c + Vector2(-11, 14), c + Vector2(-1, 8)]), col)
	for dx in [-6.0, 0.0, 6.0]:
		draw_circle(c + Vector2(dx, 0), 1.8, UITheme.TUSCHE)
	if not InputRouter.touch_mode:
		draw_string(UITheme.font_bold(), BUTTON.position + Vector2(BUTTON.size.x - 13, BUTTON.size.y - 5), "T", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.ASH_TEXT)
	var shown := _visible_lines()
	var rows := shown.size() + (1 if open else 0)
	if rows == 0:
		return
	var box := Rect2(LOG_POS, Vector2(LOG_W, rows * LINE_H + 16.0))
	UITheme.kt("tafel").draw(get_canvas_item(), box)
	var fb := UITheme.font_bold()
	var fr := UITheme.font_body()
	var y := LOG_POS.y + 8.0 + LINE_H - 5.0
	for pair in shown:
		var ln: Dictionary = pair[0]
		var a: float = pair[1]
		var who := str(name_of.call(int(ln.p))) if name_of.is_valid() else str(int(ln.p) + 1)
		if who == "":
			who = tr("Platz %d") % (int(ln.p) + 1)
		var people := str(people_of.call(int(ln.p))) if people_of.is_valid() else ""
		var nc := Color(str(KtArt.PEOPLE_LIGHT.get(people, "#ecd08f")))
		nc.a = a
		var head := who + ":"
		draw_string(fb, Vector2(LOG_POS.x + 12, y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, nc)
		var hw := fb.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var tc := UITheme.PARCHMENT
		tc.a = a
		draw_string(fr, Vector2(LOG_POS.x + 18 + hw, y), str(ln.m), HORIZONTAL_ALIGNMENT_LEFT, LOG_W - 30.0 - hw, 14, tc)
		y += LINE_H
	if open:
		# Eingabezeile: helles Feld mit dem Entwurf und einem Strich als Schreibmarke.
		var field := Rect2(LOG_POS.x + 8, y - LINE_H + 5.0, LOG_W - 16, LINE_H)
		draw_rect(field, Color(UITheme.PARCHMENT, 0.16))
		var shown_text := draft if draft != "" else tr("Nachricht … (Enter schickt)")
		var dc := UITheme.GOLD_LIGHT if draft != "" else UITheme.ASH_TEXT
		draw_string(fr, Vector2(field.position.x + 6, y), shown_text, HORIZONTAL_ALIGNMENT_LEFT, field.size.x - 14, 14, dc)
		var cx := field.position.x + 6 + (fr.get_string_size(draft, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x if draft != "" else 0.0)
		if int(Time.get_ticks_msec() / 500) % 2 == 0:
			draw_line(Vector2(minf(cx, field.end.x - 4), field.position.y + 3), Vector2(minf(cx, field.end.x - 4), field.end.y - 3), UITheme.GOLD_LIGHT, 1.5)
