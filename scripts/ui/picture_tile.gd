extends RefCounted
## Bildkachel der Aktionsleisten, gemeinsamer Baustein beider Spiele (klassisch: action_bar.gd, Archipel:
## scripts/archipel/a_action_bar.gd): oben das Bild des echten Modells (vorgerendert mit tools/baubilder.gd, je Volk
## in assets/baubilder), unten die Kosten als Symbole mit Zahl. Gewählt = Goldrand, gesperrt = dunkles Bild; was
## fehlt, steht auf rotem Grund. „Zug beenden“ ist die Messing-Kachel mit Sanduhr. Nichts ändert Lage oder Größe.
## Einträge: {id, text, picture (Texture2D) oder picture_key + picture_people (Bild aus assets/baubilder) oder
## icon (Symbolname) oder people (Wappen), cost, have, enabled,
## badge, badge_kind ("trader"), block (Kurzgrund als Band), primary, stage/stages (Monument), up (Ausbau-Pfeil)}.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const TraderSign = preload("res://scripts/ui/trader_sign.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const Res = preload("res://scripts/core/res.gd")

## Maße bei 720 Zeilen: Höhe aller Kacheln, Breite der normalen, der Messing-Kachel und der schmalen (nur Symbol).
const H := 96.0
const W := 90.0
const W_PRIMARY := 98.0
const W_COMPACT := 52.0
const COST_H := 30.0
const MISSING := Color("#b8402f")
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


## Zeichnet die Kachel it in rect. sel: gewählt; deny/press: kurzes rotes bzw. helles Aufleuchten (1 → 0);
## icons: Callable(gut) -> Texture2D für die Kostenreihe (leer = Rohstoffe 0–4).
static func draw(ci: CanvasItem, rect: Rect2, it: Dictionary, sel: bool, icons := Callable(), deny := 0.0, press := 0.0) -> void:
	var on := bool(it.get("enabled", true))
	if sel:
		ci.draw_style_box(UITheme.panel_style(Color(UITheme.GOLD, 0.4), Color.TRANSPARENT, 0, 12), rect.grow(4))
	if bool(it.get("primary", false)):
		draw_primary(ci, it, rect, sel)
	else:
		ci.draw_style_box(UITheme.panel_style(UITheme.WOOD_LIGHT if sel else UITheme.WOOD_DARK, Color.TRANSPARENT, 0, 8), rect)
		var light := (1.0 if on else 0.5) * (1.0 + 0.25 * press if sel else 1.0)
		var costs := has_cost(it)
		var area := Rect2(rect.position + Vector2(3, 3), rect.size - Vector2(6, (COST_H if costs else 3.0) + 3.0))
		var tex: Texture2D = it.get("picture")
		if tex == null and it.has("picture_key"):
			tex = picture(str(it.get("picture_people", "")), str(it.picture_key))
		if tex != null:
			draw_picture(ci, tex, area, light)
		else:
			_draw_sign(ci, it, area, light)
		if costs:
			draw_cost(ci, it, Rect2(rect.position.x, rect.end.y - COST_H, rect.size.x, COST_H), icons)
		if it.has("stages"):
			draw_stages(ci, it, area)
		elif bool(it.get("up", false)):
			draw_up(ci, area.position + Vector2(area.size.x - 14, 14), on)
		var block := str(it.get("block", ""))
		if block != "" and not on:
			_draw_block(ci, block, Rect2(rect.position.x + 3, rect.end.y - (COST_H if costs else 6.0) - 22.0, rect.size.x - 6, 20))
		var border := UITheme.GOLD if sel else UITheme.PANEL_BORDER
		if sel and deny > 0.0:
			border = border.lerp(MISSING.lightened(0.15), deny)
		var frame := UITheme.panel_style(Color.TRANSPARENT, border, 4 if sel else 2, 8)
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


## Kachel ohne Bild: Wappen des Volks (Fähigkeit) oder gezeichnetes Symbol, mittig auf dem Holz.
static func _draw_sign(ci: CanvasItem, it: Dictionary, area: Rect2, light: float) -> void:
	var px := minf(area.size.x, area.size.y) * 0.72
	var r := Rect2(area.get_center() - Vector2(px, px) * 0.5, Vector2(px, px))
	var mod := Color(light, light, light)
	var crest: Texture2D = Crest.texture(str(it.get("people", ""))) if str(it.get("people", "")) != "" else null
	if crest != null:
		ci.draw_texture_rect(crest, r, false, mod)
	elif str(it.get("icon", "")) != "":
		SymbolIcon.draw_symbol(ci, str(it.icon), r, mod)


## Kosten als Symbole mit Zahl; was fehlt, steht auf rotem Grund.
static func draw_cost(ci: CanvasItem, it: Dictionary, area: Rect2, icons := Callable()) -> void:
	var marks := cost_marks(it)
	var font := UITheme.font_bold()
	var step := minf(36.0, (area.size.x - 5.0) / marks.size())
	var px := minf(20.0, step - 8.0)
	var fs := mini(UITheme.fs(15), int(step * 0.62))
	var x := area.position.x + (area.size.x - step * marks.size()) * 0.5
	for m in marks:
		if int(m.missing) > 0:
			ci.draw_style_box(UITheme.panel_style(MISSING, Color.TRANSPARENT, 0, 5), Rect2(x + 0.5, area.position.y + 3, step - 1.0, 22))
		var num := str(int(m.need))
		var w := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var left := x + (step - px - w) * 0.5
		var tex: Texture2D = icons.call(int(m.res)) if icons.is_valid() else Res.icon(int(m.res))
		ci.draw_texture_rect(tex, Rect2(left, area.position.y + 14 - px * 0.5, px, px), false)
		ci.draw_string(font, Vector2(left + px, area.position.y + 14 + fs * 0.34), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.PARCHMENT)
		x += step


## Drei Türmchen wie auf der Spielertafel: golden = fertig, hell umrandet = die nächste Stufe.
static func draw_stages(ci: CanvasItem, it: Dictionary, area: Rect2) -> void:
	var n := int(it.stages)
	var left := area.end.x - n * 13.0 - 6.0
	ci.draw_style_box(UITheme.panel_style(Color(UITheme.WOOD_DARK, 0.8), Color.TRANSPARENT, 0, 5), Rect2(left - 2, area.position.y + 3, n * 13 + 5, 24))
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
	ci.draw_style_box(UITheme.plaque_box(TraderSign.ORANGE if trader else UITheme.GOLD, TraderSign.CREAM if trader else UITheme.WOOD_DARK, 12), r)
	ci.draw_string(font, r.position + Vector2(0, 17.5), text, HORIZONTAL_ALIGNMENT_CENTER, w, 16, UITheme.INK)


## Kurzgrund als Band über der Kostenreihe (gesperrt, obwohl die Rohstoffe reichen, z. B. „kein Platz“).
static func _draw_block(ci: CanvasItem, text: String, r: Rect2) -> void:
	ci.draw_style_box(UITheme.plaque_box(UITheme.WARN.darkened(0.35), UITheme.WARN, 5), r)
	var font := UITheme.font_bold()
	var shown := ci.tr(text)
	var fs := fit(font, shown, 13, r.size.x - 6)
	ci.draw_string(font, r.position + Vector2(0, r.size.y * 0.5 + fs * 0.36), shown, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, UITheme.PARCHMENT)
