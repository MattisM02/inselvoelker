extends VBoxContainer
## „Regeln kurz“ als Tafel zum Überfliegen statt Fließtext: links, was man baut (Symbol, Kosten als Münzen,
## Siegpunkte), rechts der Zug in Reihenfolge. Alle Zahlen kommen aus der Spielkonfiguration (data/balance.json).
## Feinjustieren: Maße in den Konstanten hier oben, Inhalt und Reihenfolge in BUILD_ROWS und turn_rows().

const Res = preload("res://scripts/core/res.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")

## Maße in Bildpunkten bei 1280 × 720.
const COL_W := 470.0      # Breite je Spalte
const COL_GAP := 44       # Abstand der Spalten
const ROW_GAP := 14       # Abstand der Zeilen
const ICON_PX := 38.0     # Symbol vorn in der Zeile
const COIN_PX := 28.0     # Münze in den Kosten
const COIN_GAP := 3
const POINTS_W := 56.0    # feste Spalte für Stern und Punktzahl
const STAR_PX := 24.0

## Bauwerke: Schlüssel in costs, Symbol, Name, Siegpunkte (0 = keine).
const BUILD_ROWS := [
	["road", "strasse", "Straße", 0],
	["settlement", "siedlung", "Siedlung", 1],
	["city", "stadt", "Stadt", 2],
	["dev", "karte_kaufen", "Entwicklungskarte", 0],
]


## Zeilen rechts, in der Reihenfolge des Zugs: [Symbol, Stichwort, kurzer Zusatz].
static func turn_rows(cfg: Dictionary) -> Array:
	var trade: Dictionary = cfg.get("trade", {})
	return [
		["wuerfel", "Würfeln", _t("Je Siedlung 1 Karte, je Stadt 2")],
		["handel", "Handeln", _t("Bank %d:1 · Hafen %d:1 oder %d:1") % [int(trade.get("bank_rate", 4)),
			int(trade.get("generic_harbor_rate", 3)), int(trade.get("specific_harbor_rate", 2))]],
		["siedlung", "Bauen", _t("Zwischen Gebäuden zwei Kanten Abstand")],
		["karte_spielen", "Karte spielen", _t("Höchstens 1 Entwicklungskarte")],
		["sturm", "Bei einer 7", _t("Ab %d Karten die Hälfte abwerfen") % (int(cfg.get("discard_more_than", 7)) + 1)
			+ "\n" + _t("Sturm versetzen, 1 Karte ziehen")],
	]


func setup(cfg: Dictionary) -> void:
	add_theme_constant_override("separation", UITheme.GAP_XL)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", COL_GAP)
	add_child(cols)
	var bonus := int(cfg.get("bonus_points", 2))
	var left := _column(cols, _t("Ziel: %d Siegpunkte") % int(cfg.get("win_points", 10)))
	for r in BUILD_ROWS:
		_row(left, r[1], r[2], "", Res.from_dict(cfg.get("costs", {}).get(r[0], {})), r[3])
	_row(left, "strasse", "Längster Handelsweg", _t("Ab %d Straßen") % int(cfg.get("longest_road_min", 5)), [], bonus)
	_row(left, "schild", "Stärkste Wache", _t("Ab %d Wächtern") % int(cfg.get("largest_army_min", 3)), [], bonus)
	var right := _column(cols, _t("Dein Zug"))
	for r in turn_rows(cfg):
		_row(right, r[0], r[1], r[2], [], 0)


func _column(parent: Control, head: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = COL_W
	col.add_theme_constant_override("separation", ROW_GAP)
	parent.add_child(col)
	var l := UITheme.label(head, "subhead", UITheme.GOLD_LIGHT)
	l.custom_minimum_size.x = COL_W
	UITheme.fit_text(l, UITheme.fs(UITheme.FS_SUBHEAD))
	col.add_child(l)
	return col


## Eine Zeile: Symbol | Name, darunter Zusatz | Münzen | Stern mit Punkten.
func _row(parent: Control, icon: String, title: String, note: String, cost: Array, points: int) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = ICON_PX
	row.add_theme_constant_override("separation", UITheme.GAP_L)
	parent.add_child(row)
	row.add_child(_centered(SymbolIcon.make(icon, ICON_PX)))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var name_l := UITheme.label(title)
	name_l.add_theme_font_override("font", UITheme.font_bold())
	words.add_child(name_l)
	if note != "":
		var note_l := UITheme.label(note, "small", UITheme.LINEN)
		if parent.get_index() > 0:
			# Feste Breite von Anfang an: Ein umbrechendes Label ohne Breite meldet sonst viel zu viel Höhe.
			note_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			note_l.custom_minimum_size.x = COL_W - ICON_PX - UITheme.GAP_L
			note_l.size.x = note_l.custom_minimum_size.x
		words.add_child(note_l)
	if not cost.is_empty():
		var coins := HBoxContainer.new()
		coins.add_theme_constant_override("separation", COIN_GAP)
		row.add_child(coins)
		for r in cost.size():
			for i in int(cost[r]):
				coins.add_child(_centered(SymbolIcon.make("res:%d" % r, COIN_PX)))
	if parent.get_index() > 0:
		return  # rechte Spalte: keine Punkte
	var pts := HBoxContainer.new()
	pts.custom_minimum_size.x = POINTS_W
	pts.alignment = BoxContainer.ALIGNMENT_END
	pts.add_theme_constant_override("separation", UITheme.GAP_XS)
	row.add_child(pts)
	if points > 0:
		pts.add_child(_centered(SymbolIcon.make("stern", STAR_PX)))
		var n := UITheme.label(str(points), "number", UITheme.GOLD_LIGHT)
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pts.add_child(n)


static func _centered(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


static func _t(s: String) -> String:
	return str(TranslationServer.translate(s))
