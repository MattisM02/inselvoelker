extends Control
## Zieltafel: die nächste Stufe des eigenen Monuments, immer sichtbar an festem Platz unter dem Protokoll.
## Links das Bild der Stufe, rechts je Ware „hab ich / brauche ich“ mit dem Rohstoff, aus dem sie entsteht, dazu die
## Zusatzbedingung als Bild. Reicht alles, leuchtet die Tafel golden. Nur Anzeige, keine Eingabe.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")
const KtBox = preload("res://scripts/ui/kt_box.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const PictureTile = preload("res://scripts/archipel/a_picture_tile.gd")
const Purpose = preload("res://scripts/archipel/a_purpose.gd")

const SIZE := Vector2(256, 116)
const PICTURE := Rect2(8, 8, 74, 100)
const CELLS := Rect2(88, 8, 162, 100)
const COLUMNS := 3
## Bilder der Zusatzbedingungen; %d = Stärke-Rohstoff der Heimatinsel. "hex": sechseckig (Felder), "symbol": Zeichen.
const NEED_PICTURES := {
	"level3": {"picture": "prod_%d_3"}, "fields": {"picture": "prod_%d_1", "hex": true}, "main_village": {"picture": "village"},
	"harbor_islands": {"picture": "harbor"}, "routes": {"symbol": "seeweg"},
}

## (Gut) -> Texture2D
var icons := Callable()
var _goal := {}
var _people := ""
var _strength := 0


func _init() -> void:
	name = "MonumentGoal"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = SIZE
	size = SIZE
	visible = false


## Zeigt das Ziel von Spieler p; p < 0 blendet die Tafel aus.
func show_goal(g: AGame, p: int) -> void:
	_goal = Purpose.goal(g, p) if p >= 0 else {}
	visible = not _goal.is_empty()
	if visible:
		_people = str(g.players[p].people)
		_strength = maxi(0, int(g.board.islands[g.players[p].home].strength))
	queue_redraw()


func ready_to_build() -> bool:
	return visible and bool(_goal.ready)


func _draw() -> void:
	if _goal.is_empty():
		return
	var rect := Rect2(Vector2.ZERO, SIZE)
	# Tafel wie im Kit; ist die Stufe baubar, trägt sie die helle Linie und den Schein des Gewählten.
	draw_style_box(UITheme.kt("aktiv") if _goal.ready else UITheme.kt("still"), rect)
	if bool(_goal.ready):
		var glow: KtBox = UITheme.kt("aktiv").duplicate()
		glow.draw_center = false
		glow.glow = true
		draw_style_box(glow, rect)
	Purpose.draw_picture(self, PICTURE, {"picture": "monument_%d" % (int(_goal.stage) + 1), "now": true}, _people)
	PictureTile.draw_stages(self, {"stage": _goal.stage, "stages": 3}, PICTURE)
	var cells: Array = _goal.goods + _goal.needs
	var rows := ceili(cells.size() / float(COLUMNS))
	var cell := Vector2(CELLS.size.x / (2 if cells.size() <= 2 else COLUMNS), CELLS.size.y / rows)
	for i in cells.size():
		var in_row := mini(COLUMNS, cells.size() - (i / COLUMNS) * COLUMNS)
		var x := CELLS.position.x + (CELLS.size.x - in_row * cell.x) * 0.5 + (i % COLUMNS) * cell.x
		_draw_cell(Rect2(Vector2(x, CELLS.position.y + (i / COLUMNS) * cell.y), cell), cells[i], rows == 1)


func _draw_cell(r: Rect2, e: Dictionary, big: bool) -> void:
	var done := int(e.have) >= int(e.need)
	var px := (36.0 if r.size.x > 70.0 else 30.0) if big else 27.0
	var top := r.position.y + (14.0 if big else 0.0)
	var fs := UITheme.FS_BODY if big else UITheme.FS_SMALL
	var x := r.position.x + (r.size.x - px) * 0.5
	if e.has("good"):
		var good := int(e.good)
		if not done and good >= AGame.RAW:
			# Woraus sie entsteht: der Rohstoff klein davor, mit Pfeil.
			var small := minf(24.0, r.size.x - px - 3.0)
			var arrow := 8.0 if r.size.x > 70.0 else 0.0
			x = r.position.x + (r.size.x - px + small + arrow) * 0.5
			draw_texture_rect(icons.call(good - AGame.RAW), Rect2(x - arrow - small - 1.0, top + px - small, small, small), false)
			if arrow > 0.0:
				var tip := Vector2(x - 1.0, top + px - small * 0.5)
				draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-7, -6), tip + Vector2(-7, 6)]), UITheme.GOLD_LIGHT)
		draw_texture_rect(icons.call(good), Rect2(x, top, px, px), false)
	else:
		_draw_need(Rect2(r.position.x + (r.size.x - px * 1.2) * 0.5, top, px * 1.2, px), NEED_PICTURES.get(str(e.key), {}))
	var text := "%d/%d" % [int(e.have), int(e.need)]
	var font := UITheme.font_bold()
	var size_px := PictureTile.fit(font, text, fs, r.size.x - 2.0)
	draw_string(font, Vector2(r.position.x, top + px + size_px * 0.5 + (12.0 if big else 8.0)), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size_px,
		UITheme.OK if done else UITheme.PARCHMENT)
	if done:
		KtArt.draw(self, KtArt.icon("haken", 18.0, UITheme.MOSS_LINE), Rect2(minf(x + px - 8.0, r.end.x - 18.0), top - 4, 18, 18))


func _draw_need(r: Rect2, look: Dictionary) -> void:
	if look.has("symbol"):
		SymbolIcon.draw_symbol(self, str(look.symbol), Rect2(r.get_center() - Vector2(r.size.y, r.size.y) * 0.5, Vector2(r.size.y, r.size.y)))
		return
	var key := str(look.get("picture", "village"))
	key = key % _strength if key.contains("%d") else key
	var tex := PictureTile.picture(_people, key)
	if not bool(look.get("hex", false)) or tex == null:
		Purpose.draw_picture(self, r, {"picture": key}, _people)
		return
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for k in 6:
		var d := Vector2.from_angle(PI / 6.0 + k * PI / 3.0)
		pts.append(r.get_center() + d * r.size.y * 0.54)
		uvs.append(Vector2(0.5, 0.5) + d * 0.46)
	draw_colored_polygon(pts, Color.WHITE, uvs, tex)
	pts.append(pts[0])
	draw_polyline(pts, UITheme.GOLD_SHADE, 1.3, true)
