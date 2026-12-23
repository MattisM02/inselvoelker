extends Control
## Volkskarte (Mattis 22.12.2026): Vor- und Nachteile des eigenen Volks auf einen Blick, Bilder statt Sätze.
## Kopf mit Porträt, Name, Form und Wappen, darunter der eine Satz zur Spielweise. Vorteile als Symbol mit grünem
## Plus, Nachteile mit rotem Minus, je Punkt ein großer Wert und ein paar Wörter. Unten eine Kachel: klassisch die
## Fähigkeit (Wirkung, Abklingzeit als Sanduhr, Stufen sobald es sie gibt), im Archipel das eigene Monument.
## Alle Werte kommen aus den Daten (balance.json bzw. archipel.json); ob etwas Vor- oder Nachteil ist, ergibt der
## Vergleich mit den Grundregeln. Dieselbe Karte steht in der Lobby (Völker-Infos), im klassischen Spiel und im
## Archipel (Taste K, rechter Stickdruck, Maus über dem eigenen Porträt).
##
## Nutzung:  var card := VolkCard.new();  card.content = VolkCard.classic(people, balance, id)  (oder archipel(…))
## Die Größe ergibt sich aus dem Inhalt und der Schriftgröße (UITheme.text_scale): card.size nach dem Setzen.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const VolkSymbol = preload("res://scripts/ui/volk_symbol.gd")
const AbilityMark = preload("res://scripts/ui/ability_mark.gd")
const Res = preload("res://scripts/core/res.gd")
const ResCoin = preload("res://scripts/ui/res_coin.gd")
const AHud = preload("res://scripts/archipel/a_hud.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const PictureTile = preload("res://scripts/archipel/a_picture_tile.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")

const WIDTH := 500.0
const PAD := 18.0
const ROW := 50.0
const GAP := 8.0
const TILE := 96.0
const STAGES := 40.0
const PLUS := UITheme.GREEN
const MINUS := UITheme.RED
const ROMAN: Array = ["I", "II", "III", "IV", "V"]
## Gebäude der klassischen Baukosten -> Bildsymbol.
const BUILD_ICON := {"road": "strasse", "settlement": "siedlung", "city": "stadt", "dev": "karte_kaufen"}
const BUILD_TEXT := {"road": "Straße kostet", "settlement": "Siedlung kostet", "city": "Stadt kostet", "dev": "Karte kostet"}

## {id, name, color, symbol, style, rows: [{good (true/false), icon, icon2, value, res (Rohstoff hinter dem Wert,
## -1), was (alter Wert, "" = keiner), text}], tile: {kind ("ability"/"monument"), name, text, cooldown, charge,
## levels (Anzahl Stufen, 0 = keine), level (aktuelle Stufe ab 1, 0 = keine)}}
var content: Dictionary = {}:
	set(v):
		content = v
		_refresh()

var _face: Control
var _mark: Control


func _init() -> void:
	name = "VolkCard"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


# ---------------------------------------------------------------- Inhalt aus den Daten

static var _balance := {}
static var _archipel := {}


## balance.json (einmal gelesen): Namen, Farben und Formen der Völker, Grundregeln des klassischen Spiels.
static func balance() -> Dictionary:
	if _balance.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
		_balance = d if d is Dictionary else {}
	return _balance


## archipel.json (einmal gelesen): eigene Volkswerte, Grundregeln und Monumente des Archipels.
static func archipel_cfg() -> Dictionary:
	if _archipel.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/archipel.json"))
		_archipel = d if d is Dictionary else {}
	return _archipel


## Klassisches Spiel: people ist das Volk mit den Anpassungen für Brett und Spielerzahl (Game.people_for),
## balance die ganze balance.json (Grundregeln zum Vergleich). charge/level: Stand im Spiel (-1 = Lobby).
static func classic(people: Dictionary, balance: Dictionary, id: String, charge := -1, level := 0) -> Dictionary:
	var rows: Array = []
	var mods: Dictionary = people.get("modifiers", {})
	var base_rate := int(balance.get("trade", {}).get("bank_rate", 4))
	var base_discard := int(balance.get("discard_more_than", 7))
	for key in mods:
		var v = mods[key]
		if v == null:
			continue
		match str(key):
			"bank_rate":
				if int(v) != base_rate:
					rows.append(_row(int(v) < base_rate, "handel", "%d:1" % int(v), "Bankhandel", "%d:1" % base_rate))
			"discard_more_than":
				if int(v) != base_discard:
					rows.append(_row(int(v) > base_discard, "karten", "%d" % (int(v) + 1), "Abwurfgrenze bei der 7", "%d" % (base_discard + 1)))
			"costs":
				for what in v:
					var now: Dictionary = v[what]
					var was: Dictionary = balance.get("costs", {}).get(what, {})
					for r in Res.COUNT:
						var k := Res.KEYS[r]
						var a := int(now.get(k, 0))
						var b := int(was.get(k, 0))
						if a != b:
							var row := _row(a < b, BUILD_ICON.get(what, "hammer"), "%d" % a, BUILD_TEXT.get(what, "Kostet"), "%d" % b)
							row.res = r
							rows.append(row)
			"storm_yield_per_building":
				if int(v) > 0:
					rows.append(_row(true, "sturm", "+%d" % int(v), "Sturmfeld liefert je Gebäude"))
			"harbor_via_road":
				if bool(v):
					var row := _row(true, "schiff", "", "Hafen gilt schon mit Straße")
					row.icon2 = "strasse"
					rows.append(row)
			"inland_settlement_extra":
				if v is Dictionary:
					for r in Res.COUNT:
						var n := int(v.get(Res.KEYS[r], 0))
						if n > 0:
							var row := _row(false, "siedlung", "+%d" % n, "Siedlung abseits der Küste")
							row.res = r
							rows.append(row)
	rows.sort_custom(func(a, b): return a.good and not b.good)
	var ab: Dictionary = people.get("ability", {})
	var levels = ab.get("levels", ab.get("stages", balance.get("ability_levels", []) if not ab.is_empty() else []))
	var tile := {"kind": "ability", "name": str(ab.get("name", "")), "text": str(ab.get("text", "")),
		"cooldown": int(ab.get("cooldown", 0)), "charge": charge,
		"levels": levels.size() if levels is Array else int(levels), "level": level}
	return _content(people, id, str(people.get("playstyle", "")), rows, tile)


## Archipel: own ist das Volk aus archipel.json (peoples.<id>), rules die Grundregeln dort, monument dessen
## Eintrag (monuments.<id>), people das Volk aus balance.json (Name, Farbe, Form). stage: Stand im Spiel.
static func archipel(people: Dictionary, own: Dictionary, rules: Dictionary, monument: Dictionary, id: String, stage := 0) -> Dictionary:
	var rows: Array = []
	for key in own:
		var v = own[key]
		match str(key):
			"bank_rate":
				var b := int(rules.get("bank_rate", 4))
				if int(v) != b:
					rows.append(_row(int(v) < b, "pic:trade", "%d:1" % int(v), "Bankhandel", "%d:1" % b))
			"post_yield":
				var b := int(rules.get("post_yield", 1))
				if int(v) != b:
					rows.append(_row(int(v) > b, "pic:post", "+%d" % int(v), "Handelsposten bringt", "+%d" % b))
			"upgrade_discount":
				if v is Dictionary:
					for g in AGame.GOODS:
						var n := int(v.get(AGame.KEYS[g], 0))
						if n != 0:
							var row := _row(n > 0, "pic:prod_4_2", "−%d" % n if n > 0 else "+%d" % -n, "Ausbauen kostet")
							row.good_icon = g
							rows.append(row)
			"terrain_bonus":
				if v is Dictionary:
					for g in AGame.RAW:
						var n := int(v.get(AGame.KEYS[g], 0))
						if n != 0:
							var row := _row(n > 0, "pic:prod_%d_1" % g, "+%d" % n if n > 0 else "−%d" % -n, "mehr je eigenem Feld")
							row.good_icon = g
							rows.append(row)
			"sealane_discount":
				if v is Dictionary:
					for g in AGame.GOODS:
						var n := int(v.get(AGame.KEYS[g], 0))
						if n != 0:
							var row := _row(n > 0, "pic:assign", "−%d" % n if n > 0 else "+%d" % -n, "Seeweg kostet")
							row.good_icon = g
							rows.append(row)
			"storm_proof":
				if bool(v):
					var row := _row(true, "sturm", "", "Sturm schadet nicht")
					row.icon2 = "schild"
					rows.append(row)
			"prod_per_hex":
				var b := int(rules.get("prod_per_hex", 2))
				if int(v) != b:
					rows.append(_row(int(v) > b, "pic:prod_0_1", "%d" % int(v), "Betriebe je Feld", "%d" % b))
			"start_harbor":
				if bool(v):
					rows.append(_row(true, "pic:harbor", "", "Hafen zum Start"))
			"range":
				var b := int(rules.get("range", 4))
				if int(v) != b:
					rows.append(_row(int(v) > b, "seeweg", "%d" % int(v), "Felder weit fahren", "%d" % b))
			"cargo":
				var b := int(rules.get("cargo", 4))
				if int(v) != b:
					rows.append(_row(int(v) > b, "schiff", "%d" % int(v), "Rohstoffe Laderaum", "%d" % b))
	rows.sort_custom(func(a, b): return a.good and not b.good)
	var n: int = monument.get("stages", []).size()
	var tile := {"kind": "monument", "name": str(monument.get("name", "Monument")),
		"text": "Wer zuerst alle %d Stufen vollendet, gewinnt." % n, "cooldown": 0, "charge": -1, "levels": n, "level": stage}
	return _content(people, id, str(own.get("playstyle", people.get("playstyle", ""))), rows, tile)


static func _row(good: bool, icon: String, value: String, text: String, was := "") -> Dictionary:
	return {"good": good, "icon": icon, "icon2": "", "value": value, "res": -1, "good_icon": -1, "was": was, "text": text}


static func _content(people: Dictionary, id: String, style: String, rows: Array, tile: Dictionary) -> Dictionary:
	return {"id": id, "name": str(people.get("name", id)), "color": Color(str(people.get("color", "#cccccc"))),
		"symbol": str(people.get("symbol", "circle")), "style": style, "rows": rows, "tile": tile}


# ---------------------------------------------------------------- Größe und Kinder

## Breite der Karte (0 = Standard, wächst mit der Schrift). Schmal (Lobby): kleineres Porträt, ohne Wappen,
## Texte brechen um; die Höhe ergibt sich immer aus dem Inhalt.
var card_width := 0.0:
	set(v):
		card_width = v
		_refresh()

## Maße der aktuellen Auslegung (in _refresh berechnet).
var _l := {}
## Die Größe ergibt sich aus dem Inhalt (size); bewusst keine Mindestgröße: Godot hielte sie bis zum nächsten
## Bild fest, und die Karte ließe sich nicht sofort schmaler machen. Eltern sind einfache Controls, keine Container.


func _refresh() -> void:
	if _face == null:
		_face = Medallion.make("", UITheme.BRASS, 96.0)
		_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_face)
	if is_instance_valid(_mark):
		_mark.queue_free()
		_mark = null
	if content.is_empty():
		size = Vector2.ZERO
		_face.visible = false
		queue_redraw()
		return
	_face.visible = true
	var k := _k()
	var w := card_width if card_width > 0.0 else WIDTH * lerpf(1.0, k, 0.85)
	var pad := PAD if w >= 380.0 else 10.0
	var inner := w - 2 * pad
	var face := clampf(w * 0.19, 56.0, 96.0 * k)
	var crest := Crest.texture(str(content.id)) if w >= 420.0 * k else null
	var crest_w := 80.0 * k if crest != null else 0.0
	var left := pad + face + 12.0
	var head_room := w - pad - crest_w - (8.0 if crest != null else 0.0) - left
	var body := UITheme.font_body()
	var style_h := body.get_multiline_string_size(tr(content.style), HORIZONTAL_ALIGNMENT_LEFT, head_room, UITheme.fs(UITheme.FS_SMALL)).y
	var head := maxf(face, 40.0 * k + 12.0 * k + style_h)
	# Schmal (Lobby): Wörter stehen unter Bild und Wert, die Wirkung der Kachel unter ihrem Namen.
	var narrow := w < 380.0 * k
	var rows: Array = []
	for r in content.rows:
		var room := inner - 20.0 if narrow else inner - _row_lead(r) - 10.0
		var th := body.get_multiline_string_size(tr(r.text), HORIZONTAL_ALIGNMENT_LEFT, room, UITheme.fs(UITheme.FS_SMALL)).y
		rows.append(ROW * 0.85 * k + th + 4.0 if narrow else maxf(ROW * k, th + 12.0))
	var t: Dictionary = content.tile
	var pic := (48.0 if narrow else 64.0) * k
	var cd_w := _cooldown_w() if t.kind == "ability" and int(t.cooldown) > 0 else 0.0
	var tile_room := inner - 20.0 if narrow else inner - 20.0 - pic - 12.0 - (cd_w + 12.0 if cd_w > 0.0 else 0.0)
	var tile_text := tr(t.text) if t.kind == "ability" else tr("Wer zuerst alle %d Stufen vollendet, gewinnt.") % int(t.levels)
	var tth := body.get_multiline_string_size(tile_text, HORIZONTAL_ALIGNMENT_LEFT, tile_room, UITheme.fs(UITheme.FS_SMALL)).y
	var tile_top := pic + 16.0 + 28.0 * k + tth + 8.0 if narrow else maxf(TILE * k, 40.0 * k + tth + 10.0)
	var tile_h := tile_top + (STAGES * k + 4.0 if int(t.levels) > 0 else 0.0)
	var h := pad + head + GAP * 2
	for rh in rows:
		h += rh + 4.0
	if _has_both():
		h += 10.0
	h += GAP + tile_h + pad
	_l = {"w": w, "pad": pad, "face": face, "crest": crest, "crest_w": crest_w, "left": left, "head_room": head_room,
		"head": head, "rows": rows, "tile_room": tile_room, "tile_text": tile_text, "tile_top": tile_top, "tile_h": tile_h,
		"cd_w": cd_w, "narrow": narrow, "pic": pic}
	size = Vector2(ceilf(w), ceilf(h))
	_face.custom_minimum_size = Vector2(face, face)
	_face.size = _face.custom_minimum_size
	_face.position = Vector2(pad, pad + (head - face) * 0.5).round()
	_face.people_id = str(content.id)
	_face.color = content.color
	if t.kind == "ability":
		var charged := int(t.cooldown) if int(t.charge) < 0 else int(t.charge)
		_mark = AbilityMark.make(str(content.id), content.color, charged, int(t.cooldown), pic)
		_mark.position = (_tile_rect().position + Vector2(10.0, 8.0 if narrow else (tile_top - pic) * 0.5)).round()
		add_child(_mark)
	queue_redraw()


## Breite vor dem Text einer Zeile: Vorzeichen, Bild(er), Wert, Rohstoff, alter Wert (null = ohne Wert).
func _row_lead(r) -> float:
	var k := _k()
	var x := 10.0 + 26.0 * k + 12.0 + 38.0 * k + 4.0 + 6.0
	if r == null:
		return x + 8.0
	if str(r.icon2) != "":
		x += 38.0 * k * 0.8 + 4.0
	var bold := UITheme.font_bold()
	if str(r.value) != "":
		x += bold.get_string_size(r.value, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.fs(UITheme.FS_SUBHEAD)).x + 4.0
	if int(r.res) >= 0 or int(r.good_icon) >= 0:
		x += 26.0 * k + 4.0
	if str(r.was) != "":
		x += bold.get_string_size(r.was, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.fs(UITheme.FS_SMALL)).x + 8.0
	return x + 8.0


func _cooldown_w() -> float:
	var k := _k()
	var num := "%d" % int(content.tile.cooldown)
	var nw := UITheme.font_bold().get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.fs(UITheme.FS_LEAD)).x
	var lw := UITheme.font_body().get_string_size(tr("Züge"), HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.fs(UITheme.FS_SMALL)).x
	return maxf(34.0 * k + nw + 4.0, lw)


func _has_both() -> bool:
	var rows: Array = content.rows
	return rows.any(func(r): return r.good) and rows.any(func(r): return not r.good)


func _tile_rect() -> Rect2:
	var pad: float = _l.pad
	return Rect2(pad, size.y - pad - _l.tile_h, size.x - 2 * pad, _l.tile_h)


func _k() -> float:
	return UITheme.text_scale


# ---------------------------------------------------------------- Zeichnen

func _draw() -> void:
	if content.is_empty() or _l.is_empty():
		return
	var k := _k()
	var col: Color = content.color
	var pad: float = _l.pad
	draw_style_box(UITheme.wood_panel(col.lerp(UITheme.BRASS, 0.45)), Rect2(Vector2.ZERO, size))
	var w := size.x - 2 * pad
	# Kopf: Porträt (Kind), Name mit Form, Satz zur Spielweise, Wappen rechts.
	var left: float = _l.left
	var room: float = _l.head_room
	var head: float = _l.head
	var title := UITheme.font_title()
	var name_s: String = tr(content.name)
	var sym := 22.0 * k
	var tfs := PictureTile.fit(title, name_s, 30, room - sym - 8.0)
	var top := pad + (head - (40.0 * k + 12.0 * k + UITheme.font_body().get_multiline_string_size(tr(content.style), HORIZONTAL_ALIGNMENT_LEFT, room, UITheme.fs(UITheme.FS_SMALL)).y)) * 0.5
	var ty := top + 36.0 * k
	draw_colored_polygon(VolkSymbol.shape_points(str(content.symbol), Vector2(left + sym * 0.5, ty - tfs * 0.33), sym * 0.5 + 1.5), UITheme.INK)
	draw_colored_polygon(VolkSymbol.shape_points(str(content.symbol), Vector2(left + sym * 0.5, ty - tfs * 0.33), sym * 0.5), col)
	draw_string(title, Vector2(left + sym + 8.0, ty), name_s, HORIZONTAL_ALIGNMENT_LEFT, room - sym - 8.0, tfs, UITheme.people_text(col, UITheme.WOOD, 0.35))
	var body := UITheme.font_body()
	var sfs := UITheme.fs(UITheme.FS_SMALL)
	draw_multiline_string(body, Vector2(left, ty + 12.0 * k + body.get_ascent(sfs)), tr(content.style), HORIZONTAL_ALIGNMENT_LEFT, room, sfs, -1, UITheme.PARCHMENT_DIM)
	var crest: Texture2D = _l.crest
	if crest != null:
		var cw: float = _l.crest_w
		var cr := Rect2(size.x - pad - cw, pad + (head - cw) * 0.5, cw, cw)
		var ts := crest.get_size()
		var f := minf(cr.size.x / ts.x, cr.size.y / ts.y)
		draw_texture_rect(crest, Rect2(cr.get_center() - ts * f * 0.5, ts * f), false)
	var y := pad + head + GAP * 2
	draw_line(Vector2(pad, y - GAP), Vector2(size.x - pad, y - GAP), Color(UITheme.BRASS, 0.5), 2.0)
	var was_good := true
	for i in content.rows.size():
		var r: Dictionary = content.rows[i]
		if was_good and not r.good and _has_both():
			y += 10.0
		was_good = r.good
		_draw_row(r, Rect2(pad, y, w, _l.rows[i]))
		y += _l.rows[i] + 4.0
	_draw_tile(content.tile, _tile_rect())


## Eine Zeile: Plus/Minus, Bild, großer Wert (mit Rohstoff), alter Wert durchgestrichen, ein paar Wörter.
func _draw_row(r: Dictionary, area: Rect2) -> void:
	var k := _k()
	var narrow: bool = _l.narrow
	var mid := area.position.y + ROW * 0.85 * k * 0.5 + 2.0 if narrow else area.get_center().y
	var tint := PLUS if r.good else MINUS
	draw_style_box(UITheme.panel_style(Color(tint, 0.16), Color(tint, 0.55), 2, UITheme.R_S), area)
	# Vorzeichen: Kreis in Grün mit Plus, in Rot mit Minus (auch ohne Farbe lesbar).
	var rad := 13.0 * k
	var c := Vector2(area.position.x + 10.0 + rad, mid)
	draw_circle(c, rad + 2.0, UITheme.INK)
	draw_circle(c, rad, tint)
	var bar := rad * 0.62
	draw_line(c - Vector2(bar, 0), c + Vector2(bar, 0), UITheme.PARCHMENT, 4.0 * k, true)
	if r.good:
		draw_line(c - Vector2(0, bar), c + Vector2(0, bar), UITheme.PARCHMENT, 4.0 * k, true)
	var x := c.x + rad + 12.0
	var ip := 38.0 * k
	_icon(str(r.icon), Rect2(x, mid - ip * 0.5, ip, ip))
	x += ip + 4.0
	if str(r.icon2) != "":
		_icon(str(r.icon2), Rect2(x, mid - ip * 0.4, ip * 0.8, ip * 0.8))
		x += ip * 0.8 + 4.0
	x += 6.0
	var bold := UITheme.font_bold()
	var vfs := UITheme.fs(UITheme.FS_SUBHEAD)
	if str(r.value) != "":
		draw_string(bold, Vector2(x, mid + vfs * 0.34), r.value, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs, UITheme.PARCHMENT)
		x += bold.get_string_size(r.value, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs).x + 4.0
	var rp := 26.0 * k
	if int(r.res) >= 0:
		ResCoin.draw_coin(self, Vector2(x + rp * 0.5, mid), rp * 0.5, int(r.res), false)
		x += rp + 4.0
	elif int(r.good_icon) >= 0:
		AHud.draw_good(self, Rect2(x, mid - rp * 0.5, rp, rp), int(r.good_icon))
		x += rp + 4.0
	if str(r.was) != "":
		# Grundwert klein und durchgestrichen: „statt“ ohne Wort.
		var wfs := UITheme.fs(UITheme.FS_SMALL)
		var ww := bold.get_string_size(r.was, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs).x
		draw_string(bold, Vector2(x + 2.0, mid + wfs * 0.34), r.was, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs, Color(UITheme.PARCHMENT_DIM, 0.8))
		draw_line(Vector2(x, mid), Vector2(x + ww + 4.0, mid), Color(UITheme.PARCHMENT_DIM, 0.9), 2.0)
		x += ww + 8.0
	x += 8.0
	var body := UITheme.font_body()
	var text: String = tr(r.text)
	var fs := UITheme.fs(UITheme.FS_SMALL)
	var ty := 0.0
	if narrow:
		x = area.position.x + 10.0
		ty = area.position.y + ROW * 0.85 * k + body.get_ascent(fs) - 2.0
	var room := area.end.x - 10.0 - x
	var th := body.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, room, fs).y
	if not narrow:
		ty = mid - th * 0.5 + body.get_ascent(fs)
	draw_multiline_string(body, Vector2(x, ty), text, HORIZONTAL_ALIGNMENT_LEFT, room, fs, -1, UITheme.PARCHMENT)


## Bild einer Zeile: Symbol der Oberfläche oder Baubild des Volks ("pic:<schlüssel>").
func _icon(icon_name: String, rect: Rect2) -> void:
	if icon_name.begins_with("pic:"):
		var tex := PictureTile.picture(str(content.id), icon_name.substr(4))
		if tex != null:
			draw_style_box(UITheme.panel_style(UITheme.WOOD_DARK, UITheme.BRASS_DARK, 2, UITheme.R_XS), rect.grow(1.0))
			PictureTile.draw_picture(self, tex, rect, 1.0)
			return
		icon_name = {"pic:trade": "handel", "pic:harbor": "schiff", "pic:post": "handel"}.get(icon_name, "hammer")
	SymbolIcon.draw_symbol(self, icon_name, rect)


## Kachel unten: Fähigkeit (Zeichen links als Kind, Name, Wirkung, Sanduhr mit Zügen) oder Monument (Bild);
## darunter die Stufen als Punkte (kein Knopf).
func _draw_tile(t: Dictionary, area: Rect2) -> void:
	var k := _k()
	var col: Color = content.color
	draw_style_box(UITheme.panel_style(UITheme.WOOD_DARK, col.lerp(UITheme.GOLD, 0.5), 3, UITheme.R_M), area)
	var top := Rect2(area.position, Vector2(area.size.x, _l.tile_top))
	var narrow: bool = _l.narrow
	var x := area.position.x + 10.0
	var pic: float = _l.pic
	var pic_y := top.position.y + 8.0 if narrow else top.get_center().y - pic * 0.5
	if t.kind == "monument":
		var tex := PictureTile.picture(str(content.id), "monument_%d" % clampi(int(t.levels), 1, 3))
		var pr := Rect2(x, pic_y, pic, pic)
		if tex != null:
			PictureTile.draw_picture(self, tex, pr, 1.0)
		else:
			SymbolIcon.draw_symbol(self, "stern", pr)
	x += pic + 12.0
	var right := area.end.x - 10.0
	var bold := UITheme.font_bold()
	var cd_w: float = _l.cd_w
	if cd_w > 0.0:
		# Abklingzeit als Sanduhr mit Zahl: „alle 4 Züge“.
		var hs := 34.0 * k
		var num := "%d" % int(t.cooldown)
		var nfs := UITheme.fs(UITheme.FS_LEAD)
		var lab := tr("Züge")
		var lfs := UITheme.fs(UITheme.FS_SMALL)
		var lw := UITheme.font_body().get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x
		var bx := right - cd_w
		var hy := (pic_y + pic * 0.5 if narrow else top.get_center().y) - (hs + 6.0 + lfs) * 0.5
		SymbolIcon.draw_symbol(self, "sanduhr", Rect2(bx, hy, hs, hs))
		draw_string(bold, Vector2(bx + hs + 4.0, hy + hs * 0.5 + nfs * 0.34), num, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, UITheme.PARCHMENT)
		draw_string(UITheme.font_body(), Vector2(right - cd_w * 0.5 - lw * 0.5, hy + hs + 6.0 + lfs * 0.8), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, UITheme.PARCHMENT_DIM)
		right = bx - 12.0
	var room := right - x
	var nm: String = tr(t.name)
	var body := UITheme.font_body()
	var fs := UITheme.fs(UITheme.FS_SMALL)
	if narrow:
		# Name in eigener Zeile unter Zeichen und Sanduhr, Wirkung darunter, beides über die ganze Breite.
		var nf := UITheme.font_title()
		var full := area.size.x - 20.0
		var nfs3 := PictureTile.fit(nf, nm, 20, full)
		draw_string(nf, Vector2(area.position.x + 10.0, pic_y + pic + 8.0 + 22.0 * k), nm, HORIZONTAL_ALIGNMENT_LEFT, full, nfs3, UITheme.GOLD)
		draw_multiline_string(body, Vector2(area.position.x + 10.0, pic_y + pic + 8.0 + 28.0 * k + body.get_ascent(fs)), _l.tile_text, HORIZONTAL_ALIGNMENT_LEFT, full, fs, -1, UITheme.PARCHMENT)
	else:
		var nfs2 := PictureTile.fit(UITheme.font_title(), nm, 22, room)
		draw_string(UITheme.font_title(), Vector2(x, top.position.y + 30.0 * k), nm, HORIZONTAL_ALIGNMENT_LEFT, room, nfs2, UITheme.GOLD)
		draw_multiline_string(body, Vector2(x, top.position.y + 40.0 * k + body.get_ascent(fs)), _l.tile_text, HORIZONTAL_ALIGNMENT_LEFT, room, fs, -1, UITheme.PARCHMENT)
	if int(t.levels) <= 0:
		return
	# Stufen als Fortschritt: Punkte auf einer Linie, erreichte gefüllt, darunter klein die Ziffer.
	var cells := int(t.levels)
	var row := Rect2(area.position.x + 10.0, top.end.y, area.size.x - 20.0, STAGES * k)
	var r := 7.0 * k
	var cy := row.position.y + r + 2.0
	var x0 := row.position.x + row.size.x * 0.5 / cells
	var step := row.size.x / cells
	draw_line(Vector2(x0, cy), Vector2(x0 + step * (cells - 1), cy), Color(UITheme.BRASS, 0.45), 2.0 * k)
	var sfs := UITheme.fs(UITheme.FS_SMALL)
	for i in cells:
		var c := Vector2(x0 + step * i, cy)
		var done := i < int(t.level)
		draw_circle(c, r + 1.5, UITheme.INK)
		draw_circle(c, r, UITheme.GOLD if done else UITheme.WOOD_LIGHT)
		if int(t.level) == i + 1:
			draw_arc(c, r + 4.0, 0.0, TAU, 24, UITheme.GOLD, 2.0, true)
		var s: String = ROMAN[mini(i, ROMAN.size() - 1)]
		var sw := bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
		draw_string(bold, Vector2(c.x - sw * 0.5, cy + r + 4.0 + sfs * 0.8), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, UITheme.GOLD if done else UITheme.PARCHMENT_DIM)


# ---------------------------------------------------------------- Im Spiel

## Karte als Ebene über allem (auch über Ertragsschildern): leicht abgedunkelter Grund, Karte in der Mitte,
## darunter die Taste zum Schließen. kind: Gerät, dessen Tasten gezeigt werden. Rückgabe: die Ebene (frei mit
## queue_free); die Karte selbst ist ihr Kind "VolkCard".
static func overlay(card_content: Dictionary, kind: String) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "VolkCardLayer"
	layer.layer = 9  # über Verlauf (8), unter Pause (10)
	var root := Control.new()
	root.name = "Root"  # i18n: aus
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var dim := ColorRect.new()
	dim.color = UITheme.SCRIM_LIGHT
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var card = load("res://scripts/ui/volk_card.gd").new()
	card.content = card_content
	root.add_child(card)
	var hint := PanelContainer.new()
	hint.name = "Hint"  # i18n: aus
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_stylebox_override("panel", UITheme.frame_box(UITheme.BRASS, UITheme.WOOD_DARK, 2, UITheme.R_S, Vector2(10, 4)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	hint.add_child(row)
	row.add_child(ButtonGlyph.make(kind, &"volk", UITheme.KEY_GLYPH * UITheme.text_scale))
	var l := Label.new()
	l.text = "Schließen"
	l.add_theme_font_override("font", UITheme.font_bold())
	l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	l.add_theme_color_override("font_color", UITheme.PARCHMENT)
	row.add_child(l)
	root.add_child(hint)
	root.resized.connect(_center.bind(root, card, hint))
	root.ready.connect(func(): UITheme.fade_in(root, UITheme.T_FAST))
	_center.call_deferred(root, card, hint)
	return layer


static func _center(root: Control, card: Control, hint: Control) -> void:
	if not is_instance_valid(card):
		return
	var view := root.size
	var total := card.size.y + 8.0 + hint.get_combined_minimum_size().y
	card.position = Vector2((view.x - card.size.x) * 0.5, (view.y - total) * 0.5).round()
	hint.size = hint.get_combined_minimum_size()
	hint.position = Vector2((view.x - hint.size.x) * 0.5, card.position.y + card.size.y + 8.0).round()
