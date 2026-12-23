extends VBoxContainer
## Tafel „Seit deinem Zug“ (Daten: scripts/game/recap.gd, board()). Oben groß die eigene Bilanz: je Rohstoff die
## Karte mit jetzigem Bestand und darunter +/−; dann die Gründe als kurze Bildzeilen (Wurf mit Zahl, Diebstahl,
## Handel …). Darunter je Mitspieler Porträt und Symbole, Siegpunkte und Titel zuerst, Rohstoffe klein am Rand.
## setup() baut alles auf einmal; mit animate blenden die Teile nacheinander ein (zusammen unter 0,8 s).
## Nur Anzeige: Schließen und Tasten macht der Aufrufer (bot_stage.gd, Abdeckbild).
## Gemeinsamer Baustein beider Spiele: Im Archipel (Daten: scripts/archipel/a_recap.gd) stehen statt der fünf
## Rohstoffkarten die zehn Güter als kleine Karten da; icons liefert dann das Bild je Gut.

const Res = preload("res://scripts/core/res.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")

## Breite des Inhalts (bei 720 Zeilen); passt neben die Spielertafeln.
const WIDTH := 680.0
const CARD := Vector2(60, 83)
const GAP := 8
## Grund -> [Symbol, Beschriftung]
const WHY := {
	"monopoly": ["handel", "Handelsmonopol"],
	"raid": ["karten", "Kaperfahrt"],
	"stolen": ["sturm", "Gestohlen"],
	"discard": ["sturm", "Abgeworfen"],
	"trade": ["handel", "Handel"],
	"ability": ["stern", "Fähigkeit"],
	"bank": ["handel", "Bank"],
	"found": ["fund", "Erhalten"],
	"other": ["karten", "Sonstiges"],
	"yield": ["wuerfel", "Wurf"],
	"harbor": ["schiff", "Hafen"],
}
const TITLES := {"road": ["strasse", "Längster Handelsweg"], "army": ["schild", "Stärkste Wache"]}
const ACTS := {"city": "stadt", "settlement": "siedlung", "road": "strasse", "ship": "schiff", "dev_played": "karte_spielen",
	"dev_bought": "karte_kaufen", "trade": "handel"}
## Kleine Karte je Gut, wenn es mehr als die fünf Rohstoffe gibt (Archipel).
const GOOD_CARD := Vector2(46, 64)
## Einblenden: Abstand zwischen den Teilen (zusammen höchstens STAGGER_MAX) und Dauer je Teil.
const STAGGER := 0.05
const STAGGER_MAX := 0.5
const FADE := UITheme.T_STD

var _game
var _names: Callable
## (Gut) -> Texture2D; leer = die fünf Rohstoffe des klassischen Spiels.
var icons := Callable()


## Karte eines Guts im Archipel: Pergament mit Bild und Bestand, wie die Rohstoffkarte.
class GoodCard extends Control:
	var tex: Texture2D
	var count := 0
	var dim := false

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(UITheme.panel_style(UITheme.PARCHMENT.darkened(0.25 if dim else 0.04), UITheme.BRASS_DARK, 2, UITheme.R_S), r)
		var px := size.x - 14.0
		draw_texture_rect(tex, Rect2((size.x - px) * 0.5, 5, px, px), false, Color(1, 1, 1, 0.45 if dim else 1.0))
		var font := UITheme.font_bold()
		var fs := UITheme.fs(UITheme.FS_BODY)
		draw_string(font, Vector2(0, size.y - 7), str(count), HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(UITheme.INK, 0.5 if dim else 1.0))
## Teile in der Reihenfolge, in der sie erscheinen.
var _parts: Array = []


## data: Recap.board(); names: (Spieler) -> Anzeigename.
func setup(game, data: Dictionary, names: Callable, animate := false) -> void:
	_game = game
	_names = names
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", GAP)
	_own(data.me)
	if not data.others.is_empty():
		var line := ColorRect.new()
		line.color = Color(UITheme.BRASS, 0.45)
		line.custom_minimum_size = Vector2(0, 2)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_part(self, line)
		for r in data.others:
			_part(self, _other(r))
	if animate:
		_play()


## Dauer der Einblendung in Sekunden.
func intro_seconds() -> float:
	return minf(STAGGER * maxi(_parts.size() - 1, 0), STAGGER_MAX) + FADE


func _play() -> void:
	var step := minf(STAGGER, STAGGER_MAX / maxf(_parts.size() - 1, 1.0))
	for i in _parts.size():
		var c: Control = _parts[i]
		c.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(step * i)
		tw.tween_property(c, "modulate:a", 1.0, FADE).set_ease(Tween.EASE_OUT)


func _part(to: Node, c: Control) -> void:
	to.add_child(c)
	_parts.append(c)


# --- Bausteine ---------------------------------------------------------------------

static func _row(gap := 6) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", gap)
	return h


static func _text(t: String, px: int, col: Color, title := false) -> Label:
	var l := Label.new()
	l.text = t
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", UITheme.font_title() if title else UITheme.font_bold())
	l.add_theme_font_size_override("font_size", UITheme.fs(px))
	l.add_theme_color_override("font_color", col)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


static func _icon(symbol: String, px: float) -> Control:
	var c: Control = SymbolIcon.make(symbol, px)
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


func _face(p: int, px: float) -> Control:
	var pl = _game.players[p]
	var m: Control = Medallion.make(str(pl.people_id), pl.color(), px)
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return m


static func _tint(n: int) -> Color:
	return UITheme.OK.lightened(0.25) if n > 0 else UITheme.WARN.lightened(0.15)


static func _signed(n: int) -> String:
	return "+%d" % n if n > 0 else "−%d" % absi(n)  # i18n: aus


## Schildchen: dunkles Holz mit feinem Rand in Farbe edge.
static func _chip(edge: Color) -> Array:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UITheme.WOOD_LIGHT, 0.55)
	sb.border_color = Color(edge, 0.8)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(UITheme.R_S)
	sb.content_margin_left = 8
	sb.content_margin_right = 9
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	pc.add_theme_stylebox_override("panel", sb)
	var h := _row(5)
	pc.add_child(h)
	return [pc, h]


## Siegpunkte als Plakette mit Stern: „+1“.
static func _vp_chip(n: int) -> Control:
	var c := _chip(UITheme.GOLD if n > 0 else UITheme.WARN)
	c[1].add_child(_icon("stern", 24))
	c[1].add_child(_text(_signed(n), 21, UITheme.GOLD.lightened(0.3) if n > 0 else _tint(n)))
	return c[0]


static func _title_chip(key: String, won: bool) -> Control:
	var c := _chip(UITheme.GOLD if won else UITheme.WARN)
	c[1].add_child(_icon(TITLES[key][0], 22))
	c[1].add_child(_text(TITLES[key][1] if won else "%s verloren" % TITLES[key][1], 16,
		UITheme.PARCHMENT if won else _tint(-1)))
	return c[0]


## „+2 [Holz]“: Änderung und Rohstoffsymbol, px = Symbolgröße.
func _amount(to: Control, r: int, n: int, px: float, font: int) -> void:
	var pair := _row(2)
	pair.add_child(_text(_signed(n), font, _tint(n)))
	if icons.is_valid():
		var t := TextureRect.new()
		t.texture = icons.call(r)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(px, px)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pair.add_child(t)
	else:
		pair.add_child(_icon("res:%d" % r, px))
	to.add_child(pair)


# --- Eigene Bilanz -----------------------------------------------------------------

func _own(me: Dictionary) -> void:
	var many: bool = me.now.size() > Res.COUNT
	var top := _row(6 if many else 12)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(top)
	# Porträt auf Höhe der Kartenmitte (nicht der ganzen Spalte aus Karte und +/−).
	var face := CenterContainer.new()
	face.name = "Profilbild"  # i18n: aus
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.custom_minimum_size.y = GOOD_CARD.y if many else CARD.y
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	face.add_child(_face(int(me.player), 60.0 if many else 72.0))
	_part(top, face)
	for r in me.now.size():
		var now := int(me.now[r])
		var n := int(me.diff[r])
		var v := VBoxContainer.new()
		v.name = "Karte%d" % r
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 0)
		var card: Control
		if many:
			card = GoodCard.new()
			card.tex = icons.call(r)
			card.count = now
			card.custom_minimum_size = GOOD_CARD
			card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			card = GameCard.res_card(r, now, CARD)
		# Unverändertes tritt zurück, Geändertes steht in voller Farbe da (auch wenn jetzt keine Karte mehr da ist).
		card.dim = now == 0 and n == 0
		card.modulate = Color(1, 1, 1, 1.0 if n != 0 else 0.6)
		v.add_child(card)
		var l := _text(_signed(n) if n != 0 else "·", 22 if many else 28, _tint(n) if n != 0 else Color(UITheme.PARCHMENT_DIM, 0.6))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		_part(top, v)
	var marks: Array = []
	if int(me.vp) != 0:
		marks.append(_vp_chip(int(me.vp)))
	for t in me.won:
		marks.append(_title_chip(t, true))
	for t in me.lost:
		marks.append(_title_chip(t, false))
	for e in me.reasons:
		marks.append(_reason(e))
	_flow(marks)


## Schildchen in Zeilen umbrechen, mittig. (Kein HFlowContainer: Dessen Höhe steht erst nach dem Layout fest,
## die Tafel muss ihre Größe aber sofort kennen.)
func _flow(items: Array) -> void:
	var row: HBoxContainer = null
	var w := 0.0
	for c in items:
		var cw: float = c.get_combined_minimum_size().x
		if row == null or w + 6.0 + cw > WIDTH:
			row = _row(6)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			add_child(row)
			w = 0.0
		_part(row, c)
		w += cw + (6.0 if w > 0.0 else 0.0)


func _reason(e: Dictionary) -> Control:
	var sum := -(int(e.hidden) if e.why != "found" else 0)
	for r in e.plus.size():
		sum += int(e.plus[r]) - int(e.minus[r])
	var edge: Color = UITheme.BRASS if e.why == "trade" or e.why == "bank" else _tint(sum if sum != 0 else 1)
	var c := _chip(edge)
	var h: Control = c[1]
	if e.why == "yield":
		h.add_child(_icon("wuerfel", 22))
		h.add_child(_text(str(int(e.sum)), 21, UITheme.PARCHMENT))
	else:
		h.add_child(_icon(WHY[e.why][0], 22))
		h.add_child(_text(WHY[e.why][1], UITheme.FS_SMALL, UITheme.PARCHMENT))
	if int(e.who) >= 0 and e.why != "yield":
		h.add_child(_face(int(e.who), 30.0))
	for r in e.minus.size():
		if int(e.minus[r]) > 0:
			_amount(h, r, -int(e.minus[r]), 24, 19)
	for r in e.plus.size():
		if int(e.plus[r]) > 0:
			_amount(h, r, int(e.plus[r]), 24, 19)
	if int(e.hidden) > 0:
		_cards(h, int(e.hidden) if e.why == "found" else -int(e.hidden), 19)
	return c[0]


## „−1 [Kartenrücken]“: Karten, deren Art nicht bekannt ist.
static func _cards(to: Control, n: int, font: int) -> void:
	var pair := _row(3)
	pair.add_child(_text(_signed(n), font, _tint(n)))
	var back: Control = GameCard.back(UITheme.BRASS, -1, Vector2(17, 23))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pair.add_child(back)
	to.add_child(pair)


# --- Mitspieler --------------------------------------------------------------------

func _other(r: Dictionary) -> Control:
	var p := int(r.player)
	var h := _row(8)
	# Zweite Zeile unter dem Namen: Titel; dazu die Rohstoffe, wenn sie oben nicht mehr hinpassen.
	var below := _row(6)
	h.add_child(_face(p, 42.0))
	var nl := _text(str(_names.call(p)), 18, UITheme.people_text(_game.players[p].color(), UITheme.WOOD, 0.4), true)
	nl.custom_minimum_size = Vector2(150, 0)
	UITheme.fit_text(nl, UITheme.fs(UITheme.FS_BODY), 11)
	h.add_child(nl)
	if int(r.vp) != 0:
		h.add_child(_vp_chip(int(r.vp)))
	for t in r.won:
		below.add_child(_title_chip(t, true))
	for t in r.lost:
		# Wer den Titel verloren hat, steht schon beim neuen Halter; nur wenn ihn jetzt niemand hat, hier zeigen.
		if int(_game.longest_road_holder if t == "road" else _game.largest_army_holder) < 0:
			below.add_child(_title_chip(t, false))
	for k in ACTS:
		var n := int(r.acts.get(k, 0))
		if n <= 0:
			continue
		var small: bool = k in ["trade", "dev_bought", "ship"]
		var pair := _row(1)
		pair.name = k
		pair.add_child(_icon(ACTS[k], 26.0 if small else 34.0))
		if n > 1:
			pair.add_child(_text("×%d" % n, 16 if small else 19, UITheme.PARCHMENT))
		h.add_child(pair)
	var hand := _row(6)
	hand.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	hand.name = "Hand"
	hand.modulate = Color(1, 1, 1, 0.85)
	if r.res.is_empty():
		if int(r.cards) != 0:
			_cards(hand, int(r.cards), 17)
	else:
		for k in r.res.size():
			if int(r.res[k]) != 0:
				_amount(hand, k, int(r.res[k]), 22, 17)
	var tight: bool = h.get_combined_minimum_size().x + 8.0 + hand.get_combined_minimum_size().x > WIDTH
	(below if tight else h).add_child(hand)
	var v := VBoxContainer.new()
	v.name = "Spieler%d" % p
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	v.add_child(h)
	if below.get_child_count() > 0:
		var indent := MarginContainer.new()
		indent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		indent.add_theme_constant_override("margin_left", 50)
		indent.add_child(below)
		v.add_child(indent)
	else:
		below.free()
	return v
