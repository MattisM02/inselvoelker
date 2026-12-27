extends Control
## Online-Chat im Dorf (Kern 6): Anzeige und Eingabe zu net_chat.gd, im Stil des Kartentischs.
## - Fester Knopf neben der Pause (Sprechblase, „T“; Platz: d_hud.gd chat_button): Klick oder Tippen öffnet die Eingabe; Taste T ebenso.
## - Links unter dem Vorrat die letzten Zeilen (Name in der Farbe des Volks, dann der Text); jede blendet nach
##   SHOW_S Sekunden aus, bei offener Eingabe stehen die letzten LINES_OPEN.
## - Beim Tippen fängt die Tafel alle Tasten ab (vor dem InputRouter: Szene vor Autoload), damit WASD, Leertaste und
##   Enter nicht das Dorf steuern. Enter schickt, Esc schließt, Rücktaste löscht. Am Finger: Bildschirmtastatur.
## Offline gibt es keinen Chat (d_screen.gd legt die Tafel nur online an).

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")
const NetChat = preload("res://scripts/net/net_chat.gd")
const DHud = preload("res://scripts/dorf/d_hud.gd")

const LINE_H := 20.0
## Rand zwischen Text und Tafel: innerhalb der inneren Linie, auch an den eingezogenen Ecken.
const PAD := Vector2(17, 11)
const LINES_SHOWN := 5
const LINES_OPEN := 8
## Breitester Name vor einer Zeile; längere werden kleiner und dann gekürzt. Schrift der Zeilen.
const NAME_W := 120.0
const FS := 14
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
## Leiste des Dorfs: kennt den Platz für Knopf und Zeilen (chat_button, chat_area).
var hud: DHud
## Was zuletzt gezeichnet wurde (Textprüfung wie d_hud.gd _log).
var drawn: Array = []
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
	return chat != null and hud != null and is_visible_in_tree() and (not active.is_valid() or bool(active.call()))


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
		if hud.chat_button().has_point(event.position):
			toggle(not open)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		var h := hud.chat_button().has_point(event.position)
		if h != hover:
			hover = h
			queue_redraw()
		return
	if event is InputEventScreenTouch and event.pressed and hud.chat_button().has_point(event.position):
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
	if chat == null or hud == null:
		return
	var button := hud.chat_button()
	var area := hud.chat_area()
	# Knopf: Sprechblase, darin das „T“ der Taste (am Finger drei Punkte).
	UITheme.kt("tafel", "focus" if hover or open else "").draw(get_canvas_item(), button)
	var c := button.get_center() + Vector2(0, -2)
	var col := UITheme.GOLD_LIGHT if hover or open else UITheme.OLD_GOLD
	var bubble := PackedVector2Array()
	for k in 16:
		bubble.append(c + Vector2(cos(TAU * k / 16.0) * 13.0, sin(TAU * k / 16.0) * 9.0))
	draw_colored_polygon(bubble, col)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 6), c + Vector2(-11, 14), c + Vector2(-1, 8)]), col)
	drawn = [{"k": "box", "r": button, "s": "", "cut": false}]
	if InputRouter.touch_mode:
		for dx in [-6.0, 0.0, 6.0]:
			draw_circle(c + Vector2(dx, 0), 1.8, UITheme.TUSCHE)
	else:
		draw_string(UITheme.font_bold(), c + Vector2(-13, 5), "T", HORIZONTAL_ALIGNMENT_CENTER, 26, 14, UITheme.TUSCHE)
	var fb := UITheme.font_bold()
	var fr := UITheme.font_body()
	# Von der neuesten Zeile aufwärts so viele, wie Platz haben (jede bricht um, keine wird gekürzt).
	var most := mini(LINES_OPEN if open else LINES_SHOWN, int((area.size.y - PAD.y * 2.0) / LINE_H) - (1 if open else 0))
	var blocks: Array = []
	var rows := 0
	var shown := _visible_lines()
	for i in range(shown.size() - 1, -1, -1):
		var ln: Dictionary = shown[i][0]
		var who := str(name_of.call(int(ln.p))) if name_of.is_valid() else str(int(ln.p) + 1)
		if who == "":
			who = tr("Platz %d") % (int(ln.p) + 1)
		var head: Array = UITheme.fit_draw(fb, who, NAME_W, FS)
		var hw := fb.get_string_size(str(head[0]) + ":", HORIZONTAL_ALIGNMENT_LEFT, -1, head[1]).x
		var parts := wrapped(fr, str(ln.m), area.size.x - PAD.x * 2.0 - 6.0 - hw, FS)
		if rows + parts.size() > most:
			# Die neueste Zeile steht immer da, notfalls nur ihr Anfang.
			if not blocks.is_empty() or most <= 0:
				break
			parts = parts.slice(0, most)
		rows += parts.size()
		blocks.push_front({"p": int(ln.p), "a": float(shown[i][1]), "head": str(head[0]) + ":", "fs": int(head[1]), "hw": hw, "parts": parts})
	var total := rows + (1 if open else 0)
	if total == 0:
		return
	var box := Rect2(area.position, Vector2(area.size.x, total * LINE_H + PAD.y * 2.0))
	UITheme.kt("tafel").draw(get_canvas_item(), box)
	drawn.append({"k": "box", "r": box, "s": "", "cut": false, "inset": 5.33, "corner": 13.3})
	var y := area.position.y + PAD.y + LINE_H - 5.0
	for b in blocks:
		var people := str(people_of.call(b.p)) if people_of.is_valid() else ""
		var nc := Color(str(KtArt.PEOPLE_LIGHT.get(people, "#ecd08f")))
		nc.a = b.a
		_say(fb, Vector2(area.position.x + PAD.x, y), b.head, b.fs, nc)
		var tc := UITheme.PARCHMENT
		tc.a = b.a
		for part in b.parts:
			_say(fr, Vector2(area.position.x + PAD.x + 6.0 + b.hw, y), part, FS, tc)
			y += LINE_H
	if open:
		# Eingabezeile: helles Feld mit dem Entwurf und einem Strich als Schreibmarke. Ein langer Entwurf zeigt sein Ende.
		var field := Rect2(area.position.x + PAD.x - 5.0, y - LINE_H + 5.0, area.size.x - PAD.x * 2.0 + 10.0, LINE_H)
		draw_rect(field, Color(UITheme.PARCHMENT, 0.16))
		drawn.append({"k": "box", "r": field.grow(2.0), "s": "", "cut": false})
		var room := field.size.x - 14.0
		var text := draft
		while text != "" and fr.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x > room:
			text = text.substr(1)
		if draft == "":
			var hint: Array = UITheme.fit_draw(fr, tr("Nachricht … (Enter schickt)"), room, FS)
			_say(fr, Vector2(field.position.x + 6, y), hint[0], hint[1], UITheme.ASH_TEXT)
		else:
			_say(fr, Vector2(field.position.x + 6, y), text, FS, UITheme.GOLD_LIGHT)
		var cx := field.position.x + 6 + fr.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x
		if int(Time.get_ticks_msec() / 500) % 2 == 0:
			draw_line(Vector2(cx, field.position.y + 3), Vector2(cx, field.end.y - 3), UITheme.GOLD_LIGHT, 1.5)


func _say(font: Font, pos: Vector2, s: String, px: int, col: Color) -> void:
	drawn.append({"k": "text", "r": DHud.ink(pos, font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, px, s), "s": s, "cut": false})
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## Text auf Zeilen der Breite width verteilt: an Wortgrenzen, ein zu langes Wort mittendrin.
static func wrapped(font: Font, s: String, width: float, px: int) -> PackedStringArray:
	var out: PackedStringArray = []
	var row := ""
	for word in s.split(" ", false):
		var next := word if row == "" else row + " " + word
		if font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= width:
			row = next
			continue
		if row != "":
			out.append(row)
		row = word
		while font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width and row.length() > 1:
			var n := row.length() - 1
			while n > 1 and font.get_string_size(row.left(n), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
				n -= 1
			out.append(row.left(n))
			row = row.substr(n)
	if row != "" or out.is_empty():
		out.append(row)
	return out
