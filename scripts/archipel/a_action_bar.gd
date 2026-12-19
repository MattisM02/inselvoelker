extends Control
## Aktionsleiste im Archipel-Modus: alles, was man im eigenen Zug tun kann, dauerhaft in einer Reihe am unteren
## Bildrand, wie im klassischen Spiel (scripts/ui/action_bar.gd). Das Bild zeigt das echte Modell, das danach auf
## der Karte steht (vorgerendert mit tools/baubilder.gd, je Volk in assets/build).
## Jede Kachel hat ihren festen Platz; nur Inhalt und Hervorhebung ändern sich, nie Lage oder Größe.
## Eingaben kommen vom Bildschirm (handle, hover); gezeichnet wird im Entwurfsmaß 1280 × 720, unten mittig.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const AHud = preload("res://scripts/archipel/a_hud.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const TraderSign = preload("res://scripts/ui/trader_sign.gd")

const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const PICTURE_DIR := "res://assets/build"
const BAR := Rect2(8, 594, 1264, 120)
const TILE_Y := 602.0
const TILE_H := 104.0
const COST_H := 30.0
## Breite der Kachel und Abstand dahinter: Land, Ferne, Monument, Werkbank und Handel, Zug beenden.
const TILES: Dictionary = {
	"prod": [94, 4], "work": [94, 4], "upgrade": [94, 4], "road": [94, 4], "village": [94, 4], "harbor": [94, 12],
	"ships": [94, 4], "post": [94, 12], "monument": [128, 12], "craft": [94, 4], "trade": [94, 12], "end": [98, 0],
}
## Schild über der Leiste: links die Bauaktionen, daneben Name und Grund der gewählten Kachel.
const PLATE := Rect2(390, 560, 500, 30)
## Tastenhinweis zur Anleitung, rechts neben dem Schild.
const HELP := Rect2(1060, 560, 204, 30)
const MISSING := Color("#b8402f")

## Einträge: [{id, text, picture oder icon, cost (10 Zahlen), have, reason, enabled, badge, badge_kind}];
## beim Monument dazu stage (fertige Stufen) und stages (Anzahl).
var items: Array = []
var index := 0
## Bauaktionen als Marken: [frei, insgesamt]; leer = keine.
var pips: Array = []

var _o := Vector2.ZERO
var _deny := 0.0
var _press := 0.0
var _glyph: Control
var _help: Control
var _kind := ""
static var _cache := {}


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	set_process(false)
	resized.connect(queue_redraw)


## Namen aller Bilder eines Volks (für das Fotostudio und die Tests).
static func picture_keys() -> Array:
	var out: Array = []
	for kind in ["prod", "work"]:
		for res in AGame.RAW:
			for level in [1, 2, 3]:
				out.append("%s_%d_%d" % [kind, res, level])
	out.append_array(["road", "village", "harbor", "ship", "assign", "cross", "post", "craft", "trade", "monument_1", "monument_2", "monument_3"])
	return out


static func picture(people: String, key: String) -> Texture2D:
	var path := "%s/%s/%s.webp" % [PICTURE_DIR, people, key]
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


## Lädt alle Bilder eines Volks vorab, damit die Leiste ohne Ruckler erscheint.
static func warm_up(people: String) -> void:
	for key in picture_keys():
		picture(people, key)


## Zeigt die Leiste; gewählt ist der Eintrag start (sonst der erste mögliche). kind: Gerät für das Tastenbild.
func open(list: Array, start: String, marks: Array, kind: String) -> void:
	items = list
	pips = marks
	index = -1
	for i in items.size():
		if str(items[i].id) == start:
			index = i
	for i in items.size():
		if index < 0 and bool(items[i].get("enabled", true)):
			index = i
	index = maxi(index, 0)
	if kind != _kind:
		_kind = kind
		if _glyph != null:
			_glyph.queue_free()
			_help.queue_free()
		_glyph = ButtonGlyph.make(kind, &"accept", 22.0)
		add_child(_glyph)
		_help = KeyHints.make(kind, AHud.help_hint(kind), 24.0, 16)
		_help.alignment = BoxContainer.ALIGNMENT_END
		_help.size = HELP.size
		add_child(_help)
	visible = true
	_place()
	queue_redraw()


func close() -> void:
	visible = false


func item() -> Dictionary:
	return items[index] if index < items.size() else {}


func current() -> String:
	return str(item().get("id", "")) if visible else ""


func select(id: String) -> void:
	for i in items.size():
		if str(items[i].id) == id and i != index:
			index = i
			queue_redraw()


## Links/Rechts (wie klassisch auch Hoch/Runter) geht durch alle Kacheln und läuft um.
func handle(cmd: StringName) -> void:
	if items.is_empty():
		return
	index = wrapi(index + (1 if cmd == &"right" or cmd == &"down" else -1), 0, items.size())
	Audio.play("ui_move")
	queue_redraw()


## Auswahl geht nicht: Rand leuchtet kurz rot, nichts bewegt sich.
func deny() -> void:
	Audio.play("not_allowed")
	_deny = 1.0
	set_process(true)
	queue_redraw()


func press() -> void:
	_press = 1.0
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_deny = maxf(0.0, _deny - delta * 2.5)
	_press = maxf(0.0, _press - delta * 5.0)
	if _deny <= 0.0 and _press <= 0.0:
		set_process(false)
	queue_redraw()


## Wählt die Kachel unter dem Zeiger; true, wenn eine getroffen ist.
func hover(pos: Vector2) -> bool:
	if not visible:
		return false
	_place()
	for i in items.size():
		if tile_rect(i).has_point(pos - global_position - _o):
			if i != index:
				index = i
				queue_redraw()
			return true
	return false


## Liegt der Zeiger auf der Leiste? Dann soll ein Klick nichts auf der Karte dahinter treffen.
func covers(pos: Vector2) -> bool:
	_place()
	return visible and BAR.has_point(pos - global_position - _o)


func _place() -> void:
	_o = Vector2((size.x - 1280.0) * 0.5, size.y - 720.0)


## Fester Platz einer Kachel im Entwurfsmaß; die ganze Reihe steht mittig in der Leiste.
func tile_rect(i: int) -> Rect2:
	var total := 0.0
	var x := 0.0
	var w := 0.0
	for k in items.size():
		var t: Array = TILES.get(str(items[k].id), [112, 8])
		if k < i:
			x += t[0] + t[1]
		elif k == i:
			w = t[0]
		total += t[0] + (t[1] if k < items.size() - 1 else 0)
	return Rect2(BAR.position.x + (BAR.size.x - total) * 0.5 + x, TILE_Y, w, TILE_H)


# ---------------------------------------------------------------- Zeichnen

func _fit(font: Font, text: String, font_size: int, width: float) -> int:
	var fs := UITheme.fs(font_size)
	while fs > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	return fs


func _draw() -> void:
	if not visible:
		return
	_place()
	_help.position = _o + HELP.position
	var box := Rect2(_o + BAR.position, BAR.size)
	draw_style_box(UITheme.wood_panel(UITheme.BRASS), box)
	for i in items.size():
		if i != index:
			_draw_tile(i)
	if index < items.size():
		_draw_tile(index)
	_draw_plate()


func _draw_tile(i: int) -> void:
	var it: Dictionary = items[i]
	var r := tile_rect(i)
	var sel := i == index
	var on := bool(it.get("enabled", true))
	var rect := Rect2(_o + r.position, r.size)
	if sel:
		draw_style_box(UITheme.panel_style(Color(UITheme.GOLD, 0.4), Color.TRANSPARENT, 0, 12), rect.grow(4))
	if it.has("icon"):
		_draw_primary(it, rect, sel)
	else:
		draw_style_box(UITheme.panel_style(UITheme.WOOD_LIGHT if sel else UITheme.WOOD_DARK, Color.TRANSPARENT, 0, 8), rect)
		var light := (1.0 if on else 0.5) * (1.0 + 0.25 * _press if sel else 1.0)
		var cost: Array = it.get("cost", [])
		var has_cost := cost.any(func(n): return int(n) > 0)
		var area := Rect2(rect.position + Vector2(3, 3), rect.size - Vector2(6, (COST_H if has_cost else 3.0) + 3.0))
		_draw_picture(it.get("picture"), area, light)
		if has_cost:
			_draw_cost(it, Rect2(rect.position.x, rect.end.y - COST_H, rect.size.x, COST_H))
		if it.has("stages"):
			_draw_stages(it, area)
		elif str(it.id) == "upgrade":
			_draw_up(area.position + Vector2(area.size.x - 14, 14), on)
		var border := UITheme.GOLD if sel else UITheme.PANEL_BORDER
		if sel and _deny > 0.0:
			border = border.lerp(MISSING.lightened(0.15), _deny)
		var frame := UITheme.panel_style(Color.TRANSPARENT, border, 4 if sel else 2, 8)
		frame.draw_center = false
		frame.shadow_size = 0
		draw_style_box(frame, rect)
	_draw_badge(it, rect)
	if sel and _glyph != null:
		# Tastenbild wie klassisch oben links auf der gewählten Kachel.
		_glyph.visible = on
		_glyph.position = rect.position + Vector2(-8, -10)


## Zug beenden: Messing mit Sanduhr und Text, wie im klassischen Spiel.
func _draw_primary(it: Dictionary, rect: Rect2, sel: bool) -> void:
	draw_style_box(UITheme.primary_box("focus" if sel else "normal"), rect)
	SymbolIcon.draw_symbol(self, str(it.icon), Rect2(rect.position + Vector2(rect.size.x * 0.5 - 18, 8), Vector2(36, 36)))
	var font := UITheme.font_bold()
	var words := tr(str(it.text)).split(" ")
	var lines: Array = [words[0], " ".join(words.slice(1))] if words.size() > 1 else [words[0]]
	var fs := mini(_fit(font, lines[0], 17, rect.size.x - 12), _fit(font, lines[-1], 17, rect.size.x - 12))
	for k in lines.size():
		draw_string(font, rect.position + Vector2(0, 64 + k * 22), lines[k], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs, UITheme.INK)


## Bild füllt die Fläche (mittig beschnitten).
func _draw_picture(tex: Texture2D, area: Rect2, light: float) -> void:
	if tex == null:
		return
	var s := tex.get_size()
	var k := maxf(area.size.x / s.x, area.size.y / s.y)
	var cut := area.size / k
	draw_texture_rect_region(tex, area, Rect2((s - cut) * 0.5, cut), Color(light, light, light))


## Kosten als Symbole mit Zahl; was fehlt, steht auf rotem Grund.
func _draw_cost(it: Dictionary, area: Rect2) -> void:
	var cost: Array = it.cost
	var have: Array = it.get("have", [])
	var kinds: Array = range(cost.size()).filter(func(g): return int(cost[g]) > 0)
	var font := UITheme.font_bold()
	var step := minf(36.0, (area.size.x - 5.0) / kinds.size())
	var px := minf(20.0, step - 8.0)
	var fs := mini(UITheme.fs(15), int(step * 0.62))
	var x := area.position.x + (area.size.x - step * kinds.size()) * 0.5
	for g in kinds:
		if have.size() > g and int(have[g]) < int(cost[g]):
			draw_style_box(UITheme.panel_style(MISSING, Color.TRANSPARENT, 0, 5), Rect2(x + 0.5, area.position.y + 3, step - 1.0, 22))
		var num := str(int(cost[g]))
		var w := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var left := x + (step - px - w) * 0.5
		AHud.draw_good(self, Rect2(left, area.position.y + 14 - px * 0.5, px, px), g)
		draw_string(font, Vector2(left + px, area.position.y + 14 + fs * 0.34), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.PARCHMENT)
		x += step


## Drei Türmchen wie auf der Spielertafel: golden = fertig, hell umrandet = die nächste Stufe.
func _draw_stages(it: Dictionary, area: Rect2) -> void:
	var n := int(it.stages)
	var left := area.end.x - n * 13.0 - 6.0
	draw_style_box(UITheme.panel_style(Color(UITheme.WOOD_DARK, 0.8), Color.TRANSPARENT, 0, 5), Rect2(left - 2, area.position.y + 3, n * 13 + 5, 24))
	for k in n:
		var h := 8.0 + k * 5.0
		var r := Rect2(left + 1 + k * 13, area.position.y + 24 - h, 10, h)
		draw_rect(r, UITheme.GOLD if k < int(it.stage) else UITheme.WOOD)
		draw_rect(r, UITheme.PARCHMENT if k == int(it.stage) else UITheme.BRASS_DARK, false, 1.5)


## Doppelter Pfeil nach oben: hier wird etwas Vorhandenes größer.
func _draw_up(c: Vector2, on: bool) -> void:
	draw_circle(c, 11.0, Color(UITheme.WOOD_DARK, 0.85))
	var col := UITheme.GOLD if on else UITheme.PARCHMENT_DIM.darkened(0.3)
	for dy in [-2.5, 3.5]:
		draw_polyline(PackedVector2Array([c + Vector2(-5, dy + 2), c + Vector2(0, dy - 3), c + Vector2(5, dy + 2)]), col, 2.5, true)


func _draw_badge(it: Dictionary, rect: Rect2) -> void:
	var text := str(it.get("badge", ""))
	if text == "":
		return
	var font := UITheme.font_bold()
	var trader := str(it.get("badge_kind", "")) == "trader"
	var w := maxf(24.0, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 12.0)
	var r := Rect2(rect.end.x - w + 4, rect.position.y - 8, w, 24)
	draw_style_box(UITheme.plaque_box(TraderSign.ORANGE if trader else UITheme.GOLD, TraderSign.CREAM if trader else UITheme.WOOD_DARK, 12), r)
	draw_string(font, r.position + Vector2(0, 17.5), text, HORIZONTAL_ALIGNMENT_CENTER, w, 16, UITheme.INK)


## Schild an festem Platz: Bauaktionen als Marken, dann Name und kurzer Grund der gewählten Kachel.
func _draw_plate() -> void:
	var it := item()
	if it.is_empty():
		return
	var box := UITheme.plaque_box()
	if _deny > 0.0:
		box = box.duplicate()
		box.border_color = box.border_color.lerp(MISSING.lightened(0.15), _deny)
	draw_style_box(box, Rect2(_o + PLATE.position, PLATE.size))
	var x := PLATE.position.x + 12.0
	if pips.size() == 2:
		for i in int(pips[1]):
			var c := _o + Vector2(x + 8 + i * 21.0, PLATE.get_center().y)
			if i < int(pips[0]):
				draw_circle(c, 7.0, UITheme.GOLD)
			else:
				draw_arc(c, 6.0, 0, TAU, 24, Color(UITheme.PARCHMENT_DIM, 0.6), 2.0, true)
	# Der Text steht mittig im ganzen Schild; links und rechts bleibt gleich viel Platz für die Marken.
	var font := UITheme.font_bold()
	var text := tr(str(it.text))
	var reason := tr(str(it.get("reason", "")))
	var full := text if reason == "" else "%s  ·  %s" % [text, reason]
	var fs := _fit(font, full, 18, PLATE.size.x - 164.0)
	var w := font.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := _o + Vector2(PLATE.get_center().x - w * 0.5, PLATE.get_center().y + fs * 0.34)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.GOLD if bool(it.get("enabled", true)) else UITheme.PARCHMENT_DIM)
	if reason != "":
		draw_string(font, at + Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, 0), full.trim_prefix(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.PARCHMENT)
