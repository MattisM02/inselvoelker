extends RefCounted
## Bildkachel der Archipel-Leiste (a_action_bar.gd): oben das Bild des echten Modells (vorgerendert mit
## tools/baubilder.gd, je Volk in assets/baubilder), unten die Kosten als Symbole mit Zahl. Gewählt = Goldrand,
## gesperrt = dunkles Bild; was fehlt, steht auf rotem Grund. „Zug beenden“ ist die Messing-Kachel mit Sanduhr.
## Nichts ändert Lage oder Größe. Das klassische Spiel zeigt bewusst andere Kacheln (scripts/ui/action_bar.gd).
## Einträge: {id, text, picture (Texture2D), cost, have, enabled, badge, badge_kind ("trader"),
## primary (mit icon), stage/stages (Monument), up (Ausbau-Pfeil)}.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const TraderSign = preload("res://scripts/ui/trader_sign.gd")

## Maße bei 720 Zeilen: Höhe aller Kacheln und Breite der normalen und der Messing-Kachel.
const H := 96.0
const W := 90.0
const W_PRIMARY := 98.0
const COST_H := 30.0
const MISSING := UITheme.RED
const PICTURE_DIR := "res://assets/baubilder"

static var _cache := {}


## Bild key des Volks people (null, wenn es fehlt).
static func picture(people: String, key: String) -> Texture2D:
	var path := "%s/%s/%s.webp" % [PICTURE_DIR, people, key]
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


static func has_cost(it: Dictionary) -> bool:
	return (it.get("cost", []) as Array).any(func(n): return int(n) > 0)


## Kosten einer Kachel: [{res, need, missing}] (missing = Fehlmenge, 0 = reicht oder Bestand unbekannt).
static func cost_marks(it: Dictionary) -> Array:
	var cost: Array = it.get("cost", [])
	var have: Array = it.get("have", [])
	var out: Array = []
	for g in cost.size():
		if int(cost[g]) > 0:
			out.append({"res": g, "need": int(cost[g]), "missing": maxi(0, int(cost[g]) - int(have[g])) if have.size() > g else 0})
	return out


static func fit(font: Font, text: String, font_size: int, width: float) -> int:
	var fs := UITheme.fs(font_size)
	while fs > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	return fs


## Zeichnet die Kachel it in rect. sel: gewählt; deny: kurzes rotes Aufleuchten; press: Druck wie auf jedem Knopf, im selben Bild
## dunkler (PRESS_SHADE), dann wieder hell (beide 1 → 0);
## icons: Callable(gut) -> Texture2D für die Kostenreihe.
static func draw(ci: CanvasItem, rect: Rect2, it: Dictionary, sel: bool, icons: Callable, deny := 0.0, press := 0.0) -> void:
	var on := bool(it.get("enabled", true))
	if sel:
		ci.draw_style_box(UITheme.panel_style(Color(UITheme.GOLD, 0.4), Color.TRANSPARENT, 0, UITheme.R_L), rect.grow(4))
	if bool(it.get("primary", false)):
		draw_primary(ci, it, rect, sel)
	else:
		ci.draw_style_box(UITheme.panel_style(UITheme.WOOD_LIGHT if sel else UITheme.WOOD_DARK, Color.TRANSPARENT, 0, UITheme.R_S), rect)
		var light := (1.0 if on else 0.5) * (lerpf(1.0, UITheme.PRESS_SHADE.v, press) if sel else 1.0)
		var costs := has_cost(it)
		var band := cost_height(it)
		var area := Rect2(rect.position + Vector2(3, 3), rect.size - Vector2(6, (band if costs else 3.0) + 3.0))
		var tex: Texture2D = it.get("picture")
		if tex != null:
			draw_picture(ci, tex, area, light)
		if costs:
			draw_cost(ci, it, Rect2(rect.position.x, rect.end.y - band, rect.size.x, band), icons)
		if it.has("stages"):
			draw_stages(ci, it, area)
		elif bool(it.get("up", false)):
			draw_up(ci, area.position + Vector2(area.size.x - 14, 14), on)
		var border := UITheme.GOLD if sel else UITheme.PANEL_BORDER
		if sel and deny > 0.0:
			border = border.lerp(MISSING.lightened(0.15), deny)
		var frame := UITheme.panel_style(Color.TRANSPARENT, border, UITheme.BORDER_SET if sel else UITheme.BORDER, UITheme.R_S)
		frame.draw_center = false
		frame.shadow_size = 0
		ci.draw_style_box(frame, rect)
	draw_badge(ci, it, rect)


## Zug beenden: Messing mit Sanduhr und Text.
static func draw_primary(ci: CanvasItem, it: Dictionary, rect: Rect2, sel: bool) -> void:
	ci.draw_style_box(UITheme.primary_box("focus" if sel else "normal"), rect)
	var mid := rect.size.y * 0.5
	SymbolIcon.draw_symbol(ci, str(it.get("icon", "sanduhr")), Rect2(rect.position + Vector2(rect.size.x * 0.5 - 18, mid - 44), Vector2(36, 36)))
	var font := UITheme.font_bold()
	var words := ci.tr(str(it.get("text", ""))).split(" ")
	var lines: Array = [words[0], " ".join(words.slice(1))] if words.size() > 1 else [words[0]]
	var fs := mini(fit(font, lines[0], 17, rect.size.x - 12), fit(font, lines[-1], 17, rect.size.x - 12))
	for k in lines.size():
		ci.draw_string(font, rect.position + Vector2(0, mid + 12 + k * 22), lines[k], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs, UITheme.INK)


## Bild füllt die Fläche (mittig beschnitten).
static func draw_picture(ci: CanvasItem, tex: Texture2D, area: Rect2, light: float) -> void:
	var s := tex.get_size()
	var k := maxf(area.size.x / s.x, area.size.y / s.y)
	var cut := area.size / k
	ci.draw_texture_rect_region(tex, area, Rect2((s - cut) * 0.5, cut), Color(light, light, light))


## Höhe des Kostenstreifens: eine Reihe für bis zu drei Kosten, zwei Reihen ab vier. In einer Reihe wären vier
## Kosten auf 90 px nur 13 px groß, unter der kleinsten Schrift (UITheme.MIN_FONT); so bleiben alle wie auf den
## Nachbarkacheln. Die Kachel selbst bleibt gleich groß, nur das Bild wird flacher.
static func cost_height(it: Dictionary) -> float:
	return COST_H2 if cost_marks(it).size() > COST_ROW else COST_H


const COST_ROW := 3
const COST_H2 := 48.0
## Abstand zweier Kostenreihen.
const COST_LINE := 23.0


## Kosten als Symbole mit Zahl; was fehlt, steht auf rotem Grund.
static func draw_cost(ci: CanvasItem, it: Dictionary, area: Rect2, icons: Callable) -> void:
	var marks := cost_marks(it)
	var rows := 2 if marks.size() > COST_ROW else 1
	var per_row := ceili(marks.size() / float(rows))
	var font := UITheme.font_bold()
	var step := minf(36.0, (area.size.x - 5.0) / per_row)
	var px := minf(20.0, step - 8.0)
	var fs := mini(UITheme.fs(UITheme.FS_SMALL), int(step * 0.62))
	for k in marks.size():
		var m: Dictionary = marks[k]
		var row := k / per_row
		var in_row := mini(per_row, marks.size() - row * per_row)
		var x := area.position.x + (area.size.x - step * in_row) * 0.5 + (k % per_row) * step
		var mid := area.position.y + (14.0 if rows == 1 else 12.0 + row * COST_LINE)
		if int(m.missing) > 0:
			ci.draw_style_box(UITheme.panel_style(MISSING, Color.TRANSPARENT, 0, UITheme.R_XS), Rect2(x + 0.5, mid - 11, step - 1.0, 22))
		var num := str(int(m.need))
		var w := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var left := x + (step - px - w) * 0.5
		var tex: Texture2D = icons.call(int(m.res))
		ci.draw_texture_rect(tex, Rect2(left, mid - px * 0.5, px, px), false)
		ci.draw_string(font, Vector2(left + px, mid + fs * 0.34), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.PARCHMENT)


## Drei Türmchen wie auf der Spielertafel: golden = fertig, hell umrandet = die nächste Stufe.
static func draw_stages(ci: CanvasItem, it: Dictionary, area: Rect2) -> void:
	var n := int(it.stages)
	var left := area.end.x - n * 13.0 - 6.0
	ci.draw_style_box(UITheme.panel_style(Color(UITheme.WOOD_DARK, 0.8), Color.TRANSPARENT, 0, UITheme.R_XS), Rect2(left - 2, area.position.y + 3, n * 13 + 5, 24))
	for k in n:
		var h := 8.0 + k * 5.0
		var r := Rect2(left + 1 + k * 13, area.position.y + 24 - h, 10, h)
		ci.draw_rect(r, UITheme.GOLD if k < int(it.stage) else UITheme.WOOD)
		ci.draw_rect(r, UITheme.PARCHMENT if k == int(it.stage) else UITheme.BRASS_DARK, false, 1.5)


## Doppelter Pfeil nach oben: hier wird etwas Vorhandenes größer.
static func draw_up(ci: CanvasItem, c: Vector2, on: bool) -> void:
	ci.draw_circle(c, 11.0, Color(UITheme.WOOD_DARK, 0.85))
	var col := UITheme.GOLD if on else UITheme.PARCHMENT_DIM.darkened(0.3)
	for dy in [-2.5, 3.5]:
		ci.draw_polyline(PackedVector2Array([c + Vector2(-5, dy + 2), c + Vector2(0, dy - 3), c + Vector2(5, dy + 2)]), col, 2.5, true)


## Plakette oben rechts (z. B. freie Schiffe, Abklingzeit, Kurs des Händlers).
static func draw_badge(ci: CanvasItem, it: Dictionary, rect: Rect2) -> void:
	var text := str(it.get("badge", ""))
	if text == "":
		return
	var font := UITheme.font_bold()
	var trader := str(it.get("badge_kind", "")) == "trader"
	var w := maxf(24.0, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 12.0)
	var r := Rect2(rect.end.x - w + 4, rect.position.y - 8, w, 24)
	ci.draw_style_box(UITheme.plaque_box(TraderSign.ORANGE if trader else UITheme.GOLD, TraderSign.CREAM if trader else UITheme.WOOD_DARK, UITheme.R_L), r)
	ci.draw_string(font, r.position + Vector2(0, 17.5), text, HORIZONTAL_ALIGNMENT_CENTER, w, 16, UITheme.INK)
