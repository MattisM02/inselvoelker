extends Control
## Ertrag im Protokoll als Bildzeile statt als Satz: Kopfwort („Ertrag“), dann je Spieler sein Wappen und
## „Menge + Symbol“ je Gut. Bricht zwischen den Gütern um und kürzt nie mit „…“; es fällt auch nie ein Spieler weg.
## Passt es nicht in max_lines Zeilen (sehr selten), wird die ganze Bildzeile kleiner gezeichnet (shrink).

const UITheme = preload("res://scripts/ui/ui_theme.gd")

## So groß wie das Wappen: Die Bilder haben Rand, bei 17 blieb vom Rohstoff nur etwa 10 Pixel (Lehm kaum erkennbar).
const ICON := 20.0
const ROW_H := 21.0
## Wappen vor den Gütern eines Spielers: etwas größer als die Symbole, damit man den Spieler vom Sofa aus erkennt.
const CREST := 20.0

var head := ""
## [{crest: Texture2D, items: [[Menge, Texture2D], …]}, …]
var groups: Array = []
var font_size := UITheme.FS_SMALL
var lines := 1
## Verkleinerung, wenn sonst nicht alles ins Band passt (1 = volle Größe).
var shrink := 1.0
var _cells: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Legt alles in die Breite width und liefert die Zeilenzahl (höchstens max_lines).
func arrange(width: float, max_lines := 4) -> int:
	shrink = 1.0
	_place(groups, width)
	# Zu viel für das Band: alles kleiner, bis es in dieselbe Höhe passt (kleinere Zeilen, also auch mehr davon).
	while lines * ROW_H * shrink > max_lines * ROW_H + 0.5 and shrink > 0.3:
		shrink -= 0.05
		_place(groups, width / shrink)
	# Ausgewogen (Kritik 23.12. F9): Bei mehreren Zeilen die schmalste Breite mit gleich vielen Zeilen nehmen,
	# damit kein einzelnes Wappen mit Symbol allein in der letzten Zeile steht.
	if lines > 1 and shrink == 1.0:
		var n := lines
		var lo := width * 0.3
		var hi := width
		for i in 12:
			var mid := (lo + hi) * 0.5
			_place(groups, mid)
			if lines > n:
				lo = mid
			else:
				hi = mid
		_place(groups, hi)
		if lines > n:
			_place(groups, width)
	var rows := mini(max_lines, ceili(lines * shrink - 0.01))
	lines = rows
	custom_minimum_size = Vector2(width, ROW_H * rows)
	queue_redraw()
	return rows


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
		var gw := CREST + 3.0
		for it in g.items:
			gw += bold.get_string_size(str(int(it[0])), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 2.0 + ICON + 5.0
		if x > 0.0 and x + gw - 5.0 > width and gw - 5.0 <= width:
			line += 1
			x = 0.0
		for k in g.items.size():
			var num := str(int(g.items[k][0]))
			var nw := bold.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var lead := CREST + 3.0 if k == 0 else 0.0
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
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(shrink, shrink))
	for c in _cells:
		var y: float = int(c.line) * ROW_H
		if c.has("text"):
			draw_string(UITheme.font_body(), Vector2(c.x, y + 16.0), c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UITheme.PARCHMENT)
		elif c.has("crest"):
			if c.crest != null:
				draw_texture_rect(c.crest, Rect2(c.x, y + 0.5, CREST, CREST), false)
		else:
			draw_string(UITheme.font_bold(), Vector2(c.x, y + 16.0), c.num, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UITheme.PARCHMENT)
			if c.icon != null:
				draw_texture_rect(c.icon, Rect2(c.x + float(c.nw) + 2.0, y + 0.5, ICON, ICON), false)
