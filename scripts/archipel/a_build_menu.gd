extends Control
## Baumenü im Archipel-Modus: Bildkarten im festen Raster statt einer Textliste. Das Bild zeigt das echte
## Modell, das danach auf der Karte steht (vorgerendert mit tools/baubilder.gd, je Volk in assets/build).
## Jede Karte hat ihren festen Platz; nur Inhalt und Hervorhebung ändern sich, nie Lage oder Größe.
## Eingaben kommen vom Bildschirm (handle, hover); gezeichnet wird im Entwurfsmaß 1280 × 720, rechts angelegt.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const AHud = preload("res://scripts/archipel/a_hud.gd")

const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const PICTURE_DIR := "res://assets/build"
const PANEL := Rect2(686, 50, 582, 618)
const GRID := Vector2(701, 96)
const CARD := Vector2(180, 136)
const GAP := 6.0
const COLS := 3
const PIC_INSET := 3.0
const MISSING := Color("#b8402f")

## Einträge: [{id, text, picture, cost (10 Zahlen), have, reason, enabled, right}]; beim Monument dazu stage und stages.
var items: Array = []
var index := 0
var title := ""
## Bauaktionen als Marken im Kopf: [frei, insgesamt]; leer = keine.
var pips: Array = []
var reduce_motion := false

var _o := Vector2.ZERO
var _deny := 0.0
var _col := 0
static var _cache := {}


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	set_process(false)


## Namen aller Bilder eines Volks (für das Fotostudio und die Tests).
static func picture_keys() -> Array:
	var out: Array = []
	for kind in ["prod", "work"]:
		for res in AGame.RAW:
			for level in [1, 2, 3]:
				out.append("%s_%d_%d" % [kind, res, level])
	out.append_array(["road", "village", "harbor", "ship", "assign", "cross", "post", "monument_1", "monument_2", "monument_3"])
	return out


static func picture(people: String, key: String) -> Texture2D:
	var path := "%s/%s/%s.webp" % [PICTURE_DIR, people, key]
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


## Lädt alle Bilder eines Volks vorab, damit das Menü ohne Ruckler aufgeht.
static func warm_up(people: String) -> void:
	for key in picture_keys():
		picture(people, key)


func open(heading: String, list: Array, start := 0, marks: Array = []) -> void:
	title = heading
	items = list
	index = clampi(start, 0, maxi(0, items.size() - 1))
	_col = _cell(index).x
	pips = marks
	_deny = 0.0
	if not visible and not reduce_motion and is_inside_tree():
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.12)
	visible = true
	queue_redraw()


func close() -> void:
	visible = false
	set_process(false)
	items = []


func item() -> Dictionary:
	return items[index] if index < items.size() else {}


# ---------------------------------------------------------------- Raster

func _is_monument(i: int) -> bool:
	return items[i].has("stages")


## Spalte und Zeile einer Karte; das Monument belegt die zwei Plätze rechts neben der letzten Karte.
func _cell(i: int) -> Vector2i:
	return Vector2i(i % COLS, i / COLS)


func _rect(i: int) -> Rect2:
	var c := _cell(i)
	var w := CARD.x * 2 + GAP if _is_monument(i) else CARD.x
	return Rect2(GRID + Vector2(c.x * (CARD.x + GAP), c.y * (CARD.y + GAP)), Vector2(w, CARD.y))


## Karte am Platz (Spalte, Zeile) oder -1.
func _at(col: int, row: int) -> int:
	for i in items.size():
		var c := _cell(i)
		if c.y == row and (c.x == col or (_is_monument(i) and c.x + 1 == col)):
			return i
	return -1


## Links/Rechts geht in Leserichtung durch alle Karten, Hoch/Runter bleibt in der Spalte; beides läuft um.
func handle(cmd: StringName) -> void:
	if items.is_empty():
		return
	var old := index
	match cmd:
		&"left", &"right":
			index = wrapi(index + (1 if cmd == &"right" else -1), 0, items.size())
			_col = _cell(index).x
		&"up", &"down":
			var rows: int = _cell(items.size() - 1).y + 1
			var row: int = _cell(index).y
			for k in rows:
				row = wrapi(row + (1 if cmd == &"down" else -1), 0, rows)
				var hit := _at(_col, row)
				if hit >= 0:
					index = hit
					break
	if index != old:
		Audio.play("ui_move")
	queue_redraw()


## Auswahl geht nicht: Rand leuchtet kurz rot, nichts bewegt sich.
func deny() -> void:
	Audio.play("not_allowed")
	_deny = 1.0
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_deny = maxf(0.0, _deny - delta * 2.5)
	if _deny <= 0.0:
		set_process(false)
	queue_redraw()


## Wählt die Karte unter dem Zeiger; true, wenn eine getroffen ist.
func hover(pos: Vector2) -> bool:
	if not visible:
		return false
	_place()
	for i in items.size():
		if _rect(i).has_point(pos - global_position - _o):
			if i != index:
				index = i
				_col = _cell(i).x
				queue_redraw()
			return true
	return false


## Liegt der Zeiger auf der Tafel? Dann soll ein Klick nicht das Brett dahinter ziehen.
func covers(pos: Vector2) -> bool:
	_place()
	return visible and _panel_rect().has_point(pos - global_position - _o)


func _place() -> void:
	_o = Vector2(size.x - 1280.0, (size.y - 720.0) * 0.5)


func _panel_rect() -> Rect2:
	var rows: int = _cell(maxi(0, items.size() - 1)).y + 1
	return Rect2(PANEL.position, Vector2(PANEL.size.x, GRID.y - PANEL.position.y + rows * (CARD.y + GAP) + 4.0))


# ---------------------------------------------------------------- Zeichnen

func _fit(font: Font, text: String, font_size: int, width: float) -> int:
	var fs := UITheme.fs(font_size)
	while fs > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	return fs


func _txt(pos: Vector2, text: String, width: float, font_size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := UITheme.font_bold()
	draw_string(font, _o + pos, text, align, width, _fit(font, text, font_size, width), col)


func _draw() -> void:
	if not visible:
		return
	_place()
	var panel := _panel_rect()
	var box := Rect2(_o + panel.position, panel.size)
	draw_style_box(UITheme.wood_panel(UITheme.GOLD), box)
	UITheme.draw_corner_studs(self, box)
	var head := tr(title)
	draw_string(UITheme.font_title(), _o + Vector2(GRID.x + 4, 85), head, HORIZONTAL_ALIGNMENT_LEFT, 300, _fit(UITheme.font_title(), head, 28, 290.0), UITheme.GOLD)
	if pips.size() == 2:
		var right := GRID.x + 3 * CARD.x + 2 * GAP - 8.0
		for i in int(pips[1]):
			var c := _o + Vector2(right - 8.0 - (int(pips[1]) - 1 - i) * 24.0, 75)
			if i < int(pips[0]):
				draw_circle(c, 8.5, UITheme.GOLD)
			else:
				draw_arc(c, 7.5, 0, TAU, 24, Color(UITheme.PARCHMENT_DIM, 0.6), 2.0, true)
		_txt(Vector2(right - 24.0 * int(pips[1]) - 206.0, 81), tr("Bauaktionen"), 200, 18, UITheme.PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in items.size():
		_draw_card(i)


func _draw_card(i: int) -> void:
	var it: Dictionary = items[i]
	var r := _rect(i)
	var sel := i == index
	var on := bool(it.get("enabled", true))
	var rect := Rect2(_o + r.position, r.size)
	if sel:
		# Schein um die gewählte Karte.
		draw_style_box(UITheme.panel_style(Color(UITheme.GOLD, 0.35), Color.TRANSPARENT, 0, 13), rect.grow(5))
	draw_style_box(UITheme.panel_style(UITheme.WOOD_DARK, Color.TRANSPARENT, 0, 9), rect)
	var inner := rect.grow(-PIC_INSET)
	if _is_monument(i):
		_draw_stages(it, inner)
	else:
		_draw_picture(it.picture, inner, 1.0 if on else 0.5)
	_shade(inner)
	var dim := UITheme.PARCHMENT if on else UITheme.PARCHMENT_DIM
	_txt(r.position + Vector2(11, CARD.y - 32), tr(str(it.text)), r.size.x - 22, 18, UITheme.GOLD if sel and on else dim)
	_draw_cost(it, r)
	var reason := tr(str(it.get("reason", "")))
	if reason != "":
		_draw_reason(reason, r, _is_monument(i))
	var border := UITheme.GOLD if sel else UITheme.PANEL_BORDER
	if sel and _deny > 0.0:
		border = border.lerp(MISSING.lightened(0.15), _deny)
	var frame := UITheme.panel_style(Color.TRANSPARENT, border, 4 if sel else 2, 9)
	frame.draw_center = false
	frame.shadow_size = 0
	draw_style_box(frame, rect)


## Bild füllt die Fläche (mittig beschnitten).
func _draw_picture(tex: Texture2D, area: Rect2, light: float) -> void:
	if tex == null:
		return
	var s := tex.get_size()
	var k := maxf(area.size.x / s.x, area.size.y / s.y)
	var cut := area.size / k
	draw_texture_rect_region(tex, area, Rect2((s - cut) * 0.5, cut), Color(light, light, light))


## Das Monument als Dreierbild: fertige Stufen mit Haken, die nächste golden gerahmt, spätere dunkel.
func _draw_stages(it: Dictionary, area: Rect2) -> void:
	var n: int = it.stages.size()
	var w := area.size.x / n
	for k in n:
		var part := Rect2(area.position + Vector2(k * w, 0), Vector2(w, area.size.y))
		var next: bool = k == int(it.stage)
		var light := 1.0 if next or k < int(it.stage) else 0.4
		_draw_picture(it.stages[k], part, light)
		if k > 0:
			draw_rect(Rect2(part.position - Vector2(1, 0), Vector2(2, part.size.y)), UITheme.WOOD_DARK)
		var c := part.position + Vector2(17, 17)
		draw_circle(c, 11.0, UITheme.GOLD if next or k < int(it.stage) else Color(UITheme.WOOD_DARK, 0.85))
		if k < int(it.stage):
			draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1.5, 4), c + Vector2(5.5, -4.5)]), UITheme.INK, 3.0, true)
		else:
			draw_string(UITheme.font_bold(), c + Vector2(-10, 5.5), str(k + 1), HORIZONTAL_ALIGNMENT_CENTER, 20, 16, UITheme.INK if next else UITheme.PARCHMENT_DIM)


## Weicher dunkler Verlauf unten: Name und Kosten bleiben auf jedem Bild lesbar.
func _shade(area: Rect2) -> void:
	var dark := Color(UITheme.WOOD_DARK, 0.94)
	var clear := Color(UITheme.WOOD_DARK, 0.0)
	var y0 := area.end.y - 58.0
	var y1 := area.end.y - 38.0
	draw_polygon(PackedVector2Array([Vector2(area.position.x, y0), Vector2(area.end.x, y0), Vector2(area.end.x, y1), Vector2(area.position.x, y1)]),
		PackedColorArray([clear, clear, dark, dark]))
	draw_rect(Rect2(area.position.x, y1, area.size.x, area.end.y - y1), dark)


func _draw_cost(it: Dictionary, r: Rect2) -> void:
	var cost: Array = it.get("cost", [])
	var have: Array = it.get("have", [])
	var x := r.position.x + 9.0
	var y := r.position.y + CARD.y - 16.0
	for g in cost.size():
		if int(cost[g]) <= 0:
			continue
		var lack: bool = have.size() > g and int(have[g]) < int(cost[g])
		if lack:
			draw_style_box(UITheme.panel_style(MISSING, Color.TRANSPARENT, 0, 6), Rect2(_o + Vector2(x - 2, y - 12), Vector2(47, 24)))
		AHud.draw_good(self, Rect2(_o + Vector2(x, y - 11), Vector2(22, 22)), g)
		_txt(Vector2(x + 25, y + 6), str(int(cost[g])), 20, 18, UITheme.PARCHMENT)
		x += 52.0
	var right := tr(str(it.get("right", "")))
	if right != "":
		_txt(Vector2(r.position.x + 11, y + 6), right, r.size.x - 22, 16, UITheme.PARCHMENT_DIM)


## Kurzer Grund als Band oben auf dem abgedunkelten Bild; beim Monument unten rechts, damit die Stufen frei bleiben.
func _draw_reason(text: String, r: Rect2, low := false) -> void:
	var font := UITheme.font_bold()
	var fs := _fit(font, text, 16, 200.0 if low else r.size.x - 34.0)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 20.0
	var at := Vector2(r.size.x - w - 9.0, CARD.y - 36.0) if low else Vector2((r.size.x - w) * 0.5, 8)
	var band := Rect2(_o + r.position + at, Vector2(w, 27))
	draw_style_box(UITheme.panel_style(Color(UITheme.WOOD_DARK, 0.9), Color(UITheme.PANEL_BORDER, 0.8), 1, 8), band)
	draw_string(font, band.position + Vector2(0, 13.5 + fs * 0.34), text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, UITheme.PARCHMENT)
