extends RefCounted
## Wofür ist dieses Gut? Die eine Stelle im Archipel, die zu jedem Gut alle Verwendungen nennt, immer aus den
## Regeldaten (data/archipel.json) abgeleitet. Zieltafel, Waren-Spalte, Werkbank und Anleitung zeigen nur, was hier steht.
## Neue Kosten in "costs" oder "monuments" erscheinen von selbst; nur eine Regel, die ein Gut anders verbraucht,
## braucht hier eine Zeile.

const AGame = preload("res://scripts/archipel/a_game.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")
const PictureTile = preload("res://scripts/archipel/a_picture_tile.gd")

## Regeln, die 1 Ware ohne Bau verbrauchen: [Gut, Art, Schlüssel in "rules" (einer > 0 = Regel gilt), Symbol].
const SPEND: Array = [
	["ashlar", "extra_build", ["ashlar_builds"], "hammer"],
]


## Alle Verwendungen von good für Spieler p: [{kind, id, need, picture (Bildname) oder symbol, plus, now, up}].
## kind: "monument" (now = schon die nächste Stufe; dazu stage ab 0), "build", "provision"/"sail"/"extra_build",
## "craft" (Rohstoff → Ware) und, nur wenn es sonst keine gibt, "trade".
static func of(g: AGame, p: int, good: int) -> Array:
	var out: Array = []
	var raw := good % AGame.RAW
	# Monument: die nächste Stufe, die dieses Gut braucht.
	for stage in range(int(g.players[p].monument), g.monument_stages(p)):
		var n: int = g.monument_cost(p, stage)[good]
		if n > 0:
			out.append({"kind": "monument", "id": "monument", "need": n, "stage": stage, "now": stage == int(g.players[p].monument),
				"picture": "monument_%d" % (stage + 1)})
			break
	for id in g.cfg.get("costs", {}):
		if str(id).begins_with("_"):
			continue
		var n: int = g.cost_of(id, p)[good]
		# Aufpreise ("…_more": jede weitere Werkstatt, jeder weitere Seeweg) zählen zu ihrem Bau.
		var base := str(id).trim_suffix("_more")
		if n > 0 and not out.any(func(u): return u.kind == "build" and u.id == base):
			out.append({"kind": "build", "id": base, "need": n, "picture": _picture_key(base, raw), "up": base.begins_with("upgrade")})
	for rule in SPEND:
		if AGame.KEYS[good] == rule[0]:
			var plus := 0
			for key in rule[2]:
				plus = maxi(plus, int(g.rules.get(key, 0)))
			if plus > 0:
				out.append({"kind": rule[1], "id": rule[1], "need": 1, "symbol": rule[3], "plus": plus})
	if good < AGame.RAW:
		out.append({"kind": "craft", "id": "craft", "need": int(g.rules.get("workshop_in", 2)), "ware": AGame.RAW + good, "picture": "craft"})
	elif out.is_empty():
		out.append({"kind": "trade", "id": "trade", "need": 1, "picture": "trade"})
	return out


static func _picture_key(id: String, raw: int) -> String:
	if id.begins_with("upgrade"):
		return "prod_%d_%s" % [raw, id.trim_prefix("upgrade")]
	return {"workshop": "work_%d_1" % raw, "sealane": "assign"}.get(id, id)


## Nächste Monument-Stufe von p: {stage, goods: [{good, have, need}], needs: [{key, have, need}], ready}.
## ready: Güter und Bedingungen reichen. {} = Monument fertig.
static func goal(g: AGame, p: int) -> Dictionary:
	var stage := int(g.players[p].monument)
	if stage >= g.monument_stages(p):
		return {}
	var cost := g.monument_cost(p)
	var need: Dictionary = g.monument_stage_cfg(p, stage).get("need", {})
	var goods: Array = []
	for i in AGame.GOODS:
		if cost[i] > 0:
			goods.append({"good": i, "have": int(g.players[p].stock[i]), "need": int(cost[i])})
	var needs: Array = need.keys().map(func(k): return {"key": str(k), "have": g.need_value(p, str(k)), "need": int(need[k])})
	return {"stage": stage, "goods": goods, "needs": needs, "ready": g.can_afford(p, cost) and g.need_ok(p, need)}


## Zeichen je Ware für die Spalte der Spielertafel: 0 = nicht gebraucht, 1 = fehlt noch, 2 = reicht.
static func marks(g: AGame, p: int) -> Array:
	var out: Array = [0, 0, 0, 0, 0]
	for e in goal(g, p).get("goods", []):
		if int(e.good) >= AGame.RAW:
			out[int(e.good) - AGame.RAW] = 2 if int(e.have) >= int(e.need) else 1
	return out


# ---------------------------------------------------------------- Zeichnen

## Bild einer Verwendung in rect; light < 1 dunkelt ab.
static func draw_picture(ci: CanvasItem, rect: Rect2, use: Dictionary, people: String, light := 1.0) -> void:
	ci.draw_style_box(_box(UITheme.LEATHER, Color.TRANSPARENT, 0), rect)
	var tex: Texture2D = PictureTile.picture(people, str(use.picture)) if use.has("picture") else null
	if tex != null:
		# Monumente näher heran als auf den großen Kacheln: Das Gebäude steht etwas unter der Bildmitte.
		var area := rect.grow(-1.5)
		var cut := area.size / maxf(area.size.x / tex.get_width(), area.size.y / tex.get_height()) * (0.72 if str(use.picture).begins_with("monument") else 0.92)
		# Stern = Monument wie auf der Spielertafel: klein groß über dem abgedunkelten Bild, sonst oben links.
		var star := str(use.picture).begins_with("monument")
		var tiny := star and rect.size.y < 50.0
		var k := light * (0.45 if tiny else 1.0)
		ci.draw_texture_rect_region(tex, area, Rect2((tex.get_size() - cut) * Vector2(0.5, 0.75), cut), Color(k, k, k))
		if star:
			var s := rect.size.y * 0.86 if tiny else 26.0
			KtArt.draw(ci, KtArt.icon("stern", s, UITheme.GOLD_LIGHT), Rect2(rect.get_center() - Vector2(s, s) * 0.5 if tiny else rect.position + Vector2(2, 2), Vector2(s, s)))
	elif use.has("symbol"):
		var px := minf(rect.size.x, rect.size.y) * 0.8
		SymbolIcon.draw_symbol(ci, str(use.symbol), Rect2(rect.position + Vector2(2, (rect.size.y - px) * 0.5), Vector2(px, px)), Color(light, light, light))
		var fs := int(rect.size.y * 0.46)
		ci.draw_string_outline(UITheme.font_bold(), rect.position + Vector2(0, fs), "+%d" % int(use.plus), HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 3, fs, 4, UITheme.INK_BAND)
		ci.draw_string(UITheme.font_bold(), rect.position + Vector2(0, fs), "+%d" % int(use.plus), HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 3, fs, UITheme.GOLD_LIGHT)
	if bool(use.get("up", false)):
		var c := Vector2(rect.end.x - 8, rect.position.y + 8)
		ci.draw_circle(c, 7.0, Color(UITheme.HOLLOW, 0.85))
		ci.draw_polyline(PackedVector2Array([c + Vector2(-4, 2), c + Vector2(0, -3), c + Vector2(4, 2)]), UITheme.GOLD_LIGHT, 2.0, true)
	# Was die nächste Monument-Stufe braucht, hat die helle Linie des Gewählten; sonst die leise Linie.
	ci.draw_style_box(_box(Color.TRANSPARENT, UITheme.GOLD_LIGHT if bool(use.get("now", false)) else UITheme.GOLD_SHADE, 2), rect)


static func _box(fill: Color, border: Color, width: int) -> StyleBox:
	var box := UITheme.panel_style(fill, border, width, UITheme.R_XS)
	box.shadow_size = 0
	box.draw_center = fill.a > 0.0
	return box

