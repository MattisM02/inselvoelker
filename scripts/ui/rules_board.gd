extends HBoxContainer
## „Regeln kurz“ als Tafel zum Überfliegen statt Fließtext: links, was man baut (Symbol, Kosten als Münzen,
## Siegpunkte), rechts der Zug in Reihenfolge. Alle Zahlen kommen aus der Spielkonfiguration (data/balance.json).
## Feinjustieren: Maße in den Konstanten hier oben, Inhalt je Spiel in classic() bzw.
## scripts/archipel/a_rules.gd, scripts/dorf/d_rules.gd.

const Res = preload("res://scripts/core/res.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")

## Maße in Bildpunkten bei 1280 × 720.
const COL_W := 470.0      # Breite je Spalte
const COL_GAP := 44       # Abstand der Spalten
const ROW_GAP := 12       # Abstand der Zeilen
const ICON_PX := 38.0     # Symbol vorn in der Zeile
const PICTURE_SIZE := Vector2(60, 42)  # Bild (Textur) vorn in der Zeile; Symbole stehen dann mittig darin
const COIN_PX := 28.0     # Münze in den Kosten
const COIN_GAP := 3
const COUNT_W := 24.0     # Platz für die Zahl hinter einer Münze ([Münze, Anzahl])
const POINTS_W := 56.0    # feste Spalte für Stern und Punktzahl
const STAR_PX := 24.0

## Bauwerke: Schlüssel in costs, Symbol, Name, Siegpunkte (0 = keine).
const BUILD_ROWS := [
	["road", "strasse", "Straße", 0],
	["settlement", "siedlung", "Siedlung", 1],
	["city", "stadt", "Stadt", 2],
	["dev", "karte_kaufen", "Entwicklungskarte", 0],
]


## Inhalt der Tafel für das klassische Spiel: zwei Spalten {head, rows}. Eine Zeile ist {icon, title, note, coins,
## points}; icon und coins sind Symbolnamen (SymbolIcon) oder Texturen, eine Münze auch [Bild, Anzahl]; alles außer icon und title darf fehlen.
static func classic(cfg: Dictionary) -> Array:
	var trade: Dictionary = cfg.get("trade", {})
	var bonus := int(cfg.get("bonus_points", 2))
	var left: Array = []
	for r in BUILD_ROWS:
		var coins: Array = []
		var cost := Res.from_dict(cfg.get("costs", {}).get(r[0], {}))
		for k in cost.size():
			for i in int(cost[k]):
				coins.append("res:%d" % k)
		left.append({"icon": r[1], "title": r[2], "coins": coins, "points": r[3]})
	left.append({"icon": "strasse", "title": "Längster Handelsweg", "points": bonus,
		"note": _t("Ab %d Straßen") % int(cfg.get("longest_road_min", 5))})
	left.append({"icon": "schild", "title": "Stärkste Wache", "points": bonus,
		"note": _t("Ab %d Wächtern") % int(cfg.get("largest_army_min", 3))})
	return [
		{"head": _t("Ziel: %d Siegpunkte") % int(cfg.get("win_points", 10)), "rows": left},
		{"head": _t("Dein Zug"), "rows": [
			{"icon": "wuerfel", "title": "Würfeln", "note": _t("Je Siedlung 1 Karte, je Stadt 2")},
			{"icon": "handel", "title": "Handeln", "note": _t("Bank %d:1 · Hafen %d:1 oder %d:1") % [
				int(trade.get("bank_rate", 4)), int(trade.get("generic_harbor_rate", 3)), int(trade.get("specific_harbor_rate", 2))]},
			{"icon": "siedlung", "title": "Bauen", "note": _t("Zwischen Gebäuden zwei Kanten Abstand")},
			{"icon": "karte_spielen", "title": "Karte spielen", "note": _t("Höchstens 1 Entwicklungskarte")},
			{"icon": "sturm", "title": "Bei einer 7", "note": _t("Ab %d Karten die Hälfte abwerfen") % (int(cfg.get("discard_more_than", 7)) + 1)
				+ "\n" + _t("Sturm versetzen, 1 Karte ziehen")},
		]},
	]


func setup(columns: Array) -> void:
	add_theme_constant_override("separation", COL_GAP)
	# Hat die Tafel Bilder, bekommen alle Zeilen beider Spalten dieselbe breitere Bildspalte: Die Namen fluchten.
	var pictures: bool = columns.any(func(c): return c.rows.any(func(r): return r.icon is Texture2D))
	var cell := PICTURE_SIZE if pictures else Vector2(ICON_PX, ICON_PX)
	for c in columns:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = COL_W
		col.add_theme_constant_override("separation", ROW_GAP)
		add_child(col)
		var l := UITheme.label(c.head, "subhead", UITheme.GOLD_LIGHT)
		l.custom_minimum_size.x = COL_W
		UITheme.fit_text(l, UITheme.fs(UITheme.FS_SUBHEAD))
		col.add_child(l)
		var with_points: bool = c.rows.any(func(r): return int(r.get("points", 0)) > 0)
		for r in c.rows:
			_row(col, r, with_points, cell)


## Eine Zeile: Symbol | Name, darunter Zusatz | Münzen | Stern mit Punkten.
func _row(parent: Control, r: Dictionary, with_points: bool, cell: Vector2) -> void:
	var coins: Array = r.get("coins", [])
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = cell.y
	row.add_theme_constant_override("separation", UITheme.GAP_L)
	parent.add_child(row)
	row.add_child(_picture(r.icon, cell))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var name_l := UITheme.label(r.title)
	name_l.add_theme_font_override("font", UITheme.font_bold())
	words.add_child(name_l)
	if r.get("note", "") != "":
		var note_l := UITheme.label(r.note, "small", UITheme.LINEN)
		# Feste Breite von Anfang an: Ein umbrechendes Label ohne Breite meldet sonst viel zu viel Höhe.
		var w := COL_W - cell.x - UITheme.GAP_L
		if with_points:
			w -= POINTS_W + UITheme.GAP_L
		if not coins.is_empty():
			w -= coins.size() * (COIN_PX + COIN_GAP) - COIN_GAP + UITheme.GAP_L
			w -= coins.filter(func(c): return c is Array).size() * (COUNT_W + COIN_GAP)
		note_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note_l.custom_minimum_size.x = w
		note_l.size.x = w
		words.add_child(note_l)
	if not coins.is_empty():
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", COIN_GAP)
		row.add_child(box)
		for c in coins:
			box.add_child(_picture(c[0] if c is Array else c, Vector2(COIN_PX, COIN_PX)))
			if c is Array:
				var n := UITheme.label(str(c[1]), "number")
				n.custom_minimum_size.x = COUNT_W
				n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				UITheme.fit_text(n, UITheme.fs(UITheme.FS_BODY))
				box.add_child(n)
	if not with_points:
		return
	var pts := HBoxContainer.new()
	pts.custom_minimum_size.x = POINTS_W
	pts.alignment = BoxContainer.ALIGNMENT_END
	pts.add_theme_constant_override("separation", UITheme.GAP_XS)
	row.add_child(pts)
	if int(r.get("points", 0)) > 0:
		pts.add_child(_picture("stern", Vector2(STAR_PX, STAR_PX)))
		var n := UITheme.label(str(r.points), "number", UITheme.GOLD_LIGHT)
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pts.add_child(n)


## Symbolname (quadratisch, mittig) oder Textur (füllt box) in einem Feld der Größe box, senkrecht mittig in der Zeile.
static func _picture(what: Variant, box: Vector2) -> Control:
	var c: Control
	if what is Texture2D:
		var t := TextureRect.new()
		t.texture = what
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		c = t
	else:
		c = SymbolIcon.make(what)
	c.custom_minimum_size = box
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


static func _t(s: String) -> String:
	return str(TranslationServer.translate(s))
