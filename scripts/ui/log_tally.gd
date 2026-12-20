extends Control
## Ertrag im Protokoll als Bildzeile statt als Satz: Kopfwort („Ertrag“), dann je Spieler sein Wappen und
## „Menge + Symbol“ je Gut. Bricht zwischen den Gütern um und kürzt nie mit „…“. Passt es nicht in max_lines
## Zeilen (sehr selten), fallen die vordersten Spieler weg; der Verlauf zeigt weiter den ganzen Satz.

const UITheme = preload("res://scripts/ui/ui_theme.gd")

const ICON := 17.0
const ROW_H := 21.0

var head := ""
## [{crest: Texture2D, items: [[Menge, Texture2D], …]}, …]
var groups: Array = []
var font_size := 16
var lines := 1
var _cells: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Legt alles in die Breite width und liefert die Zeilenzahl (höchstens max_lines).
func arrange(width: float, max_lines := 4) -> int:
	var shown := groups.duplicate()
	while true:
		_place(shown, width)
		if lines <= max_lines or shown.size() <= 1:
			break
		shown.pop_front()
	lines = mini(lines, max_lines)
	custom_minimum_size = Vector2(width, ROW_H * lines)
	queue_redraw()
	return lines


func _place(shown: Array, width: float) -> void:
	_cells.clear()
	var bold := UITheme.font_bold()
	var x := 0.0
	var line := 0
	if head != "":
		_cells.append({"text": head, "x": 0.0, "line": 0})
		x = UITheme.font_body().get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 8.0
	for g in shown:
		# Die Güter eines Spielers bleiben beisammen, wenn sie zusammen in eine Zeile passen.
		var gw := ICON + 3.0
		for it in g.items:
			gw += bold.get_string_size(str(int(it[0])), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 2.0 + ICON + 5.0
		if x > 0.0 and x + gw - 5.0 > width and gw - 5.0 <= width:
			line += 1
			x = 0.0
		for k in g.items.size():
			var num := str(int(g.items[k][0]))
			var nw := bold.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var lead := ICON + 3.0 if k == 0 else 0.0
			if x > 0.0 and x + lead + nw + 2.0 + ICON > width:
				line += 1
				x = 0.0
			if k == 0:
				_cells.append({"crest": g.crest, "x": x, "line": line})
				x += lead
			_cells.append({"num": num, "icon": g.items[k][1], "x": x, "nw": nw, "line": line})
			x += nw + 2.0 + ICON + 5.0
		x += 6.0
	lines = line + 1


func _draw() -> void:
	for c in _cells:
		var y: float = int(c.line) * ROW_H
		if int(c.line) >= lines:
			continue
		if c.has("text"):
			draw_string(UITheme.font_body(), Vector2(c.x, y + 16.0), c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UITheme.PARCHMENT)
		elif c.has("crest"):
			if c.crest != null:
				draw_texture_rect(c.crest, Rect2(c.x, y + 2.0, ICON, ICON), false)
		else:
			draw_string(UITheme.font_bold(), Vector2(c.x, y + 16.0), c.num, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UITheme.PARCHMENT)
			if c.icon != null:
				draw_texture_rect(c.icon, Rect2(c.x + float(c.nw) + 2.0, y + 2.0, ICON, ICON), false)
