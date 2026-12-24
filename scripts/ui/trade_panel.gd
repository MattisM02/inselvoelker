extends PanelContainer
## Tauschtisch: das eine Handelsfenster für beide Spielmodi (klassisch: game_screen.gd und tutorial.gd, Archipel:
## a_trade.gd). Oben die Partner mit Porträt (Bank, alle, jeder Mitspieler), darunter links „Du gibst“, rechts
## „Du bekommst“. Das Fenster kennt keine Spielregeln: Hand, Kurse und Partner kommen über setup(), Ergebnisse
## gehen als Signale hinaus.
## Tasten: Links/Rechts Karte, Hoch/Runter mehr/weniger, LB/RB Partner, A Hauptknopf, X Gegenvorschlag annehmen oder
## letztes Angebot holen, Y zweite Kartenreihe, B zurück. Maus: Klick +1, Rechtsklick oder „−“ auf der Karte −1.
## Alle Flächen entstehen einmal in setup() und ändern danach nur ihren Inhalt (feste Knöpfe, docs/stil.md).

const Res = preload("res://scripts/core/res.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const TraderSign = preload("res://scripts/ui/trader_sign.gd")

## Angebot an die Spieler to (Reihenfolge = wer zuerst gefragt wird).
signal offered(to: Array, give: Array, want: Array)
## Tausch mit Bank oder Händler (to = BANK/TRADER): Karten eines Guts zum Kurs gegen 1 anderes.
signal banked(to: int, give: int, get_good: int)
signal counter_taken(to: int, give: Array, want: Array)
signal cancelled
## A ohne gültiges Angebot (für den Ton); der Grund steht im Fenster.
signal refused(reason: String)

const ALL := -1
const BANK := -2
## Fahrender Händler (Archipel, beim Pasch): steht vorn, mit eigenem Kopfbereich.
const TRADER := -3
const ROW := 5
## So breit, dass die volle Hand (fünf Entwicklungskarten) links daneben frei bleibt.
const WIDTH := 760.0
const CELL_W := 65.0


## Kartenbreite: mit Finger auf kleinem Bild mindestens 44 Punkte (TouchScale.pitch_px), am PC CELL_W.
static func cell_w() -> float:
	var px: float = load("res://scripts/ui/touch_scale.gd").pitch_px((Engine.get_main_loop() as SceneTree).root)
	return maxf(CELL_W, px)
const TILE_H := 78.0
const FOOT_H := 42.0
## Rot der Werkbank für „geht nicht“ (a_workbench.gd, MISSING).
const MISSING := UITheme.RED
## So lange nimmt X einen frisch erschienenen Gegenvorschlag nicht an (Tastendruck galt noch dem alten Bild).
const FRESH_MS := 400
const HINT := "Links/Rechts: Karte · Hoch/Runter: mehr, weniger"
const HINT_ROWS := "Links/Rechts: Karte · Hoch/Runter: ± · Y: Reihe"

var kind := "generic"
## Je Gut: > 0 möchte ich, < 0 gebe ich.
var net: Array = []
var target := ALL
## Karte unter dem Cursor: je Kartenreihe erst fünf links („Du gibst“), dann fünf rechts („Du bekommst“).
var index := 0
var _goods := ROW
var _names: Array = Res.NAMES
var _hand: Array = []
## So viel passt je Gut noch ins eigene Lager; leer = ohne Grenze (klassisch).
var _room: Array = []
## [{id, name, people, color, cap: Array (so viel kann er höchstens geben), can_pay: Callable(want) -> bool,
## room: Array (so viel passt noch in sein Lager), fehlt = ohne Grenze}]
var _partners: Array = []
## {rates: [Kurs je Gut, 0 = nimmt sie nicht], stock: [Vorrat je Gut], from: [woher der Kurs kommt: "Hafen", "Markt",
## "Volk" oder ""], people und color: Volk für das Symbol bei "Volk"} oder {}.
var _bank: Dictionary = {}
## Wie _bank, dazu {normal: [Kurs ohne Händler], left, total} oder {}.
var _trader: Dictionary = {}
## Bank und Händler tauschen auf Wunsch mehrfach auf einmal (Archipel): noch einmal hoch = doppelt (8:2 statt 4:1).
var _multi := false
## Antworten dieses Zugs je Spieler: {"give", "want" (abgelehntes Angebot), "reason", "counter": {give, want}}.
var _answers := {}
## Letztes abgeschicktes Angebot {net, target} oder {}.
var _last := {}
## Wer das Angebot gerade prüft (Fenster nur Anzeige), -1 = niemand.
var _waiting := -1
var _msg := ""
## Mitspieler, dessen Gegenvorschlag gerade auf dem Tisch liegt (-1 = mein eigenes Angebot). net zeigt ihn dann.
var _shown := -1
## Mein eigenes Angebot, solange ein Gegenvorschlag auf dem Tisch liegt.
var _mine: Array = []
## Bis dahin (ms) nimmt X nichts an: Der Gegenvorschlag kam gerade erst.
var _fresh_until := 0

var _give_cards: Array = []
var _want_cards: Array = []
var _tiles: Array = []
var _sign: TraderSign
var _rate_label: Label
var _info: Label
var _offer_btn: PanelContainer
var _offer_label: Label
var _back_btn: PanelContainer
var _x_btn: PanelContainer
var _x_label: Label
var _hovered: Control
var _hover_target := ALL


## Eine Karte auf dem Tisch mit fester Zelle: Kurs oben, Menge unten, „−“ zum Wegnehmen, darunter die eigene Hand.
class Card extends Control:
	const TOP := 8.0
	var px := Vector2(58, 80)
	var panel
	var good := 0
	var incoming := false
	var count := 0
	var locked := false
	## Kein Platz im Lager des Empfängers: Zahl auf rotem Grund wie in der Werkbank.
	var full := false
	var focused := false
	var rate := 0
	var before := 0
	var after := 0
	## Gegenvorschlag auf dem Tisch: NONE = eigenes Angebot, sonst unbeteiligt, wie bei mir, anders als bei mir.
	var mark := NONE

	enum {NONE, OUT, SAME, CHANGED}

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func card_rect() -> Rect2:
		return Rect2(Vector2((size.x - px.x) * 0.5, TOP - (5.0 if count > 0 else 0.0)), px)

	## Das runde „−“ links neben der Menge.
	func minus_center() -> Vector2:
		return card_rect().position + Vector2(1, card_rect().size.y - 9)

	func on_minus(pos: Vector2) -> bool:
		var local := get_global_transform_with_canvas().affine_inverse() * pos
		# Mit Finger trifft das kleine „−“ einen Kreis von 44 Punkten (unsichtbar, die Karte bleibt gleich).
		var r := 14.0
		var router := get_tree().root.get_node_or_null("InputRouter") if is_inside_tree() else null
		if router != null and bool(router.touch_pointer):
			r = maxf(r, load("res://scripts/ui/touch_scale.gd").pitch_px(get_tree().root) * 0.5)
		return count > 0 and mark == NONE and local.distance_to(minus_center()) <= r

	func _draw() -> void:
		var rect := card_rect()
		var raw := good < ROW  # Rohstoff: Pergamentkarte des Kartentischs, Rahmen und Schatten zeichnet KtBox
		if not raw:
			draw_style_box(_box(Color(0, 0, 0, 0.3), Color(0, 0, 0, 0), 0), Rect2(rect.position + Vector2(1, 3 if count == 0 else 6), rect.size))
		if mark == CHANGED:
			rect = rect.grow(2)
		if (focused and not raw) or mark == CHANGED:
			var glow := _box(Color(UITheme.GOLD, 0.45), Color(0, 0, 0, 0), 0)
			glow.shadow_color = Color(UITheme.GOLD, 0.45)
			glow.shadow_size = 9 if mark == CHANGED else 6
			draw_style_box(glow, rect.grow(3))
		var tint := Color(UITheme.OFF_TINT, 0.55) if (locked and count == 0) or mark == OUT else Color.WHITE
		if good < ROW:
			GameCard.draw_res_card(self, rect, good, tint != Color.WHITE, focused)
		else:
			GameCard.draw_ware(self, rect, good, str(panel._names[good]), tint)
		if raw:
			pass
		elif focused:
			draw_style_box(_box(Color(0, 0, 0, 0), UITheme.LANTERN, 3), rect.grow(3))
		elif mark == CHANGED:
			draw_style_box(_box(Color(0, 0, 0, 0), UITheme.GOLD, 4), rect.grow(1))
		elif count > 0 and mark != SAME:
			draw_style_box(_box(Color(0, 0, 0, 0), UITheme.GOLD, 2), rect.grow(1))
		if rate > 0:
			_tag("%d:1" % rate, Vector2(rect.get_center().x, rect.position.y + 9), 16, UITheme.PARCHMENT if not locked else UITheme.PARCHMENT_DIM)
		if count > 0:
			_disc(rect.position + Vector2(rect.size.x * 0.5, rect.size.y - 9), 14.0, UITheme.PARCHMENT, UITheme.GOLD, str(count), 20, UITheme.INK)
		if count > 0 and mark == NONE:
			_disc(minus_center(), 10.0, UITheme.WOOD, UITheme.BRASS_LIGHT, "−", 18, UITheme.PARCHMENT)
		# Eigene Hand: vorher und nachher.
		var moved := after != before and mark != OUT
		var text := "%d → %d" % [before, after] if moved else str(before)
		if full:
			draw_style_box(_box(MISSING, Color(0, 0, 0, 0), 0), Rect2(size.x * 0.5 - 18, size.y - 19, 36, 20))
		var font := UITheme.font_bold() if moved else UITheme.font_body()
		draw_string(font, Vector2(0, size.y - 4), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, UITheme.fs(UITheme.FS_SMALL),
			UITheme.PARCHMENT if moved else (UITheme.PARCHMENT_DIM if before > 0 else Color(UITheme.PARCHMENT_DIM, 0.5)))

	func _box(fill: Color, border: Color, bw: int) -> StyleBoxFlat:
		var b := StyleBoxFlat.new()
		b.bg_color = fill
		b.border_color = border
		b.set_border_width_all(bw)
		b.set_corner_radius_all(UITheme.R_S)
		b.anti_aliasing = true
		return b

	func _tag(text: String, c: Vector2, fs: int, fill: Color) -> void:
		var f := UITheme.font_bold()
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_style_box(_box(fill, UITheme.BRASS_DARK, 1), Rect2(c - Vector2(w * 0.5 + 6, 9), Vector2(w + 12, 18)))
		draw_string(f, c + Vector2(-w * 0.5, fs * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.INK)

	func _disc(c: Vector2, r: float, fill: Color, rim: Color, text: String, fs: int, ink: Color) -> void:
		draw_circle(c + Vector2(0, 1.5), r + 1.5, Color(0, 0, 0, 0.35), true, -1.0, true)
		draw_circle(c, r + 1.0, rim, true, -1.0, true)
		draw_circle(c, r - 1.0, fill, true, -1.0, true)
		var f := UITheme.font_bold()
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, c + Vector2(-w * 0.5, fs * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


## Ein Partner: Name, Porträt, daneben seine Antwort (Text oder Gegenvorschlag in Bildern).
class Tile extends PanelContainer:
	var id := 0
	var status: Label
	var offer: Control
	var counter := {}
	## Bank: fester Platz für das Symbol der Kursquelle (Hafen, Marktplatz, Volk); leer = kein Sonderkurs.
	var source: Control
	var source_key := "-"


## state: {net, target, index, answers, last} vom letzten Mal (leer = neu).
## opts: bank (siehe _bank), names (Gütername je Index), waiting (Spieler, der gerade prüft).
func setup(hand: Array, partners: Array, state: Dictionary, opts := {}) -> void:
	_hand = hand
	_partners = partners
	_room = opts.get("room", [])
	_bank = opts.get("bank", {})
	_trader = opts.get("trader", {})
	_multi = bool(opts.get("multi", false))
	_names = opts.get("names", Res.NAMES)
	_waiting = int(opts.get("waiting", -1))
	_goods = int(opts.get("goods", hand.size()))
	_answers = state.get("answers", {})
	_last = state.get("last", {})
	index = clampi(int(state.get("index", ROW)), 0, _goods * 2 - 1)
	var old: Array = state.get("net", [])
	var start := ALL
	if old.is_empty():
		start = TRADER if not _trader.is_empty() else BANK if _shop_possible(BANK) else ALL
	target = int(state.get("target", start))
	if _ids().find(target) < 0:
		# Nur ein Mitspieler: ihn statt „An alle“; sonst der erste Partner.
		target = int(_partners[0].id) if target == ALL and not _partners.is_empty() else _ids()[0]
	var cap := _cap(target)
	for g in hand.size():
		net.append(clampi(int(old[g]), -_give_cap(g), int(cap[g])) if g < old.size() else 0)
	if _is_shop(target):
		_to_shop()
	_open_counter(int(state.get("shown", -1)))
	_build()
	_update()


func give() -> Array:
	return net.map(func(n): return maxi(0, -n))


func want() -> Array:
	return net.map(func(n): return maxi(0, n))


## Was das Fenster beim nächsten Öffnen wieder zeigen soll.
func state() -> Dictionary:
	return {"net": (net if _shown < 0 else _mine).duplicate(), "target": target, "index": index, "answers": _answers, "last": _last, "shown": _shown}


## Auswählbare Partner von links nach rechts.
func _ids() -> Array:
	var out: Array = []
	if not _trader.is_empty():
		out.append(TRADER)
	if not _bank.is_empty():
		out.append(BANK)
	if _partners.size() > 1:
		out.append(ALL)
	for p in _partners:
		out.append(int(p.id))
	return out


# --- Aufbau ---------------------------------------------------------------------

func _build() -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = WIDTH - 32
	box.add_theme_constant_override("separation", 6)
	add_child(box)

	if not _trader.is_empty():
		_sign = TraderSign.new()
		_sign.setup(_trader)
		box.add_child(_sign)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	box.add_child(top)
	var ids := _ids()
	if ids.size() > 1:
		top.add_child(_side_glyph(&"lb"))
	for id in ids:
		top.add_child(_tile(id))
	if ids.size() > 1:
		top.add_child(_side_glyph(&"rb"))

	var table := HBoxContainer.new()
	table.add_theme_constant_override("separation", 6)
	box.add_child(table)
	table.add_child(_tray("Du gibst", false, UITheme.TRAY_GIVE))
	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.custom_minimum_size.x = 44
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var arrow := SymbolIcon.make("pfeil", 34)
	arrow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(arrow)
	_rate_label = _fixed_label("", 44, HORIZONTAL_ALIGNMENT_CENTER, UITheme.GOLD)
	mid.add_child(_rate_label)
	table.add_child(mid)
	table.add_child(_tray("Du bekommst", true, UITheme.TRAY_GET))

	_info = _fixed_label("", WIDTH - 40, HORIZONTAL_ALIGNMENT_CENTER, UITheme.PARCHMENT)
	box.add_child(UITheme.fixed_slot(_info, 24))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	box.add_child(foot)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 3)
	var slot := UITheme.fixed_slot(keys, FOOT_H)
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.clip_contents = true
	foot.add_child(slot)
	KeyHints.fill(keys, kind, HINT_ROWS if _goods > ROW else HINT, UITheme.KEY_GLYPH_SMALL, UITheme.FS_SMALL)
	var x := _button("Letztes Angebot", &"x", 154.0)
	_x_btn = x[0]
	_x_label = x[1]
	foot.add_child(_x_btn)
	_back_btn = _button("Zurück", &"back", 120.0)[0]
	foot.add_child(_back_btn)
	var b := _button("Anbieten", &"accept", 220.0)
	_offer_btn = b[0]
	_offer_label = b[1]
	foot.add_child(_offer_btn)


func _side_glyph(cmd: StringName) -> Control:
	var g := ButtonGlyph.make(kind, cmd, UITheme.KEY_GLYPH_SMALL)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return g


## Eine Tischseite: Überschrift und je Kartenreihe fünf Karten in festen Zellen.
func _tray(title: String, incoming: bool, color: Color) -> Control:
	var pc := PanelContainer.new()
	var sb: StyleBox = UITheme.kt("feldmoos" if color == UITheme.TRAY_GET else "feld").duplicate()
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	pc.add_child(v)
	var head := _fixed_label(title, ROW * cell_w(), HORIZONTAL_ALIGNMENT_CENTER, UITheme.PARCHMENT, UITheme.FS_BODY)
	head.add_theme_font_override("font", UITheme.font_title())
	head.uppercase = true
	v.add_child(head)
	var cards := _want_cards if incoming else _give_cards
	for start in range(0, _goods, ROW):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		v.add_child(row)
		for i in ROW:
			var c := Card.new()
			c.panel = self
			c.good = start + i
			c.incoming = incoming
			# Zwei Kartenreihen: etwas kleinere Karten, damit mehr vom Brett zu sehen bleibt.
			if _goods > ROW:
				c.px = Vector2(50, 69)
			c.custom_minimum_size = Vector2(cell_w(), Card.TOP + c.px.y + 7 + UITheme.fs(UITheme.FS_SMALL))
			c.tooltip_text = str(_names[start + i])
			row.add_child(c)
			cards.append(c)
	return pc


## Größe des Symbols der Kursquelle neben dem Bankkurs.
const SOURCE_PX := 26.0


## Woher der beste Bankkurs kommt: "Hafen", "Markt", "Volk" oder "" (gewöhnlicher Kurs).
func _bank_source() -> String:
	var best := 0
	var from := ""
	for g in _goods:
		var r := int(_bank.rates[g])
		if r > 0 and (best == 0 or r < best):
			best = r
			from = str(_bank.get("from", [])[g]) if _bank.has("from") else ""
	return from


## Symbol der Kursquelle auf der Bank-Kachel, ohne Text (Mattis 22.12.2026, A-02).
func _show_source(t: Tile) -> void:
	var key := _bank_source()
	if key == t.source_key:
		return
	t.source_key = key
	for c in t.source.get_children():
		c.queue_free()
	var icon: Control = null
	match key:
		"Hafen":
			icon = SymbolIcon.make("schiff", SOURCE_PX)
		"Markt":
			icon = SymbolIcon.make("siedlung", SOURCE_PX)
		"Volk":  # i18n: aus
			icon = Medallion.make(str(_bank.get("people", "")), _bank.get("color", UITheme.BRASS), SOURCE_PX)
	if icon != null:
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.source.add_child(icon)


func _tile(id: int) -> Tile:
	var t := Tile.new()
	t.id = id
	t.custom_minimum_size = Vector2(0, TILE_H)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_stretch_ratio = 1.0
	# Große Schrift (130 %): Der Bankkurs steht neben zwei Symbolen und braucht mehr Breite; „An alle“ zeigt
	# nie einen Stand und gibt sie ab (Summe der Anteile bleibt gleich).
	if UITheme.text_scale > 1.0 and not _bank.is_empty() and _ids().has(ALL):
		if id == BANK:
			t.size_flags_stretch_ratio = 1.3
		elif id == ALL:
			t.size_flags_stretch_ratio = 0.7
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	t.add_child(v)
	var p := _partner(id)
	var title := "Händler" if id == TRADER else "Bank" if id == BANK else "An alle" if id == ALL else str(p.name)
	v.add_child(_fixed_label(title, 40, HORIZONTAL_ALIGNMENT_CENTER, UITheme.PARCHMENT))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	v.add_child(h)
	if id == TRADER:
		h.add_child(TraderSign.face(44.0))
	elif p.is_empty():
		h.add_child(SymbolIcon.make("karte_kaufen" if id == BANK else "handel", 44))
	else:
		h.add_child(Medallion.make(str(p.people), p.color, 44.0))
	if id == BANK:
		# Immer reserviert, damit der Kurs daneben nie springt.
		t.source = CenterContainer.new()
		t.source.custom_minimum_size = Vector2(SOURCE_PX, 44)
		t.source.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(t.source)
	var area := Control.new()
	area.custom_minimum_size.y = 44
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.clip_contents = true
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(area)
	t.status = UITheme.label("", "small", UITheme.PARCHMENT_DIM)
	t.status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.status.add_theme_constant_override("line_spacing", -3)
	t.status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	area.add_child(t.status)
	# Die echte Breite kennt das Feld erst nach dem Ordnen: dann die Schrift noch einmal einpassen.
	area.resized.connect(func(): _fit_status(t.status, t.status.text))
	t.offer = Control.new()
	t.offer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.offer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.offer.draw.connect(_draw_counter.bind(t))
	area.add_child(t.offer)
	_tiles.append(t)
	return t


## Gegenvorschlag in Bildern: oben, was du gibst, unten, was du bekommst.
func _draw_counter(t: Tile) -> void:
	if t.counter.is_empty():
		return
	var y := 2.0
	for line in [[t.counter.give, "−"], [t.counter.want, "+"]]:
		t.offer.draw_string(UITheme.font_bold(), Vector2(0, y + 16), line[1], HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_BODY, UITheme.GOLD)
		for it in counter_row(line[0], t.offer.size.x):
			if it.n > 0:
				t.offer.draw_string(UITheme.font_bold(), Vector2(it.x, y + 16), str(it.n), HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL, UITheme.PARCHMENT)
			GameCard.draw_good(t.offer, Rect2(it.icon, y + (19.0 - it.px) * 0.5, it.px, it.px), it.good)
		y += 21.0


## Plätze der Güter einer Gegenvorschlag-Zeile in width Pixeln: [{good, n, x, icon, px}]; n = 0: ohne Zahl. Reicht die
## Breite nicht (sechs Reiter, mehrere Güter), entfällt die „1“, danach werden die Bilder kleiner: Nie fehlt ein Gut.
static func counter_row(goods: Array, width: float) -> Array:
	var got: Array = []
	for g in goods.size():
		if int(goods[g]) > 0:
			got.append(g)
	var full := 12.0 + got.size() * 31.0 - 3.0 <= width
	var numbers := got.filter(func(g): return full or int(goods[g]) > 1).size()
	var gap := 3.0 if full else 0.0
	var px := clampf((width - 12.0 - numbers * 9.0 - (got.size() - 1) * gap) / maxf(1.0, got.size()), 8.0, 19.0)
	var out: Array = []
	var x := 12.0
	for g in got:
		var n := int(goods[g]) if full or int(goods[g]) > 1 else 0
		var icon := x + (9.0 if n > 0 else 0.0)
		out.append({"good": g, "n": n, "x": x, "icon": icon, "px": px})
		x = icon + px + gap
	return out


func _fixed_label(text: String, width: float, align: HorizontalAlignment, color: Color, fs := UITheme.FS_SMALL) -> Label:
	var l := UITheme.label(text, "small", color)
	l.custom_minimum_size.x = width
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.fit_text(l, UITheme.fs(fs))
	return l


## [Knopf, Beschriftung]; feste Breite, der Text passt sich ein.
func _button(text: String, cmd: StringName, width: float) -> Array:
	var pc := PanelContainer.new()
	pc.name = "Knopf_" + str(cmd)
	pc.custom_minimum_size = Vector2(width, FOOT_H)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	pc.add_child(h)
	h.add_child(ButtonGlyph.make(kind, cmd, UITheme.KEY_GLYPH_SMALL))
	var l := _fixed_label(text, 60.0, HORIZONTAL_ALIGNMENT_CENTER, UITheme.PARCHMENT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return [pc, l]


# --- Anzeige --------------------------------------------------------------------

func _update() -> void:
	var gv := give()
	var wt := want()
	var cap := _cap(target)
	var asked: Dictionary = _answers.get(_shown, {})
	for c in _give_cards + _want_cards:
		var g: int = c.good
		var rate := int(_shop(target).rates[g]) if _is_shop(target) else 0
		c.count = int(wt[g] if c.incoming else gv[g])
		c.focused = _waiting < 0 and _at(index) == [g, c.incoming]
		c.rate = 0 if c.incoming else rate
		c.locked = int(cap[g]) <= 0 if c.incoming else (int(_hand[g]) < rate or rate == 0 if _is_shop(target) else _give_cap(g) <= 0)
		c.full = _full(_room, g) if c.incoming else not _is_shop(target) and int(_hand[g]) > 0 and _give_cap(g) <= 0
		c.before = int(_hand[g])
		c.after = int(_hand[g]) + net[g]
		c.mark = Card.NONE
		if _shown >= 0:
			c.mark = Card.OUT if c.count == 0 else Card.SAME if c.count == int((asked.want if c.incoming else asked.give)[g]) else Card.CHANGED
		c.queue_redraw()
	var gn := _sum(gv)
	var wn := _sum(wt)
	_rate_label.text = "%d : %d" % [gn, wn] if gn + wn > 0 else ""
	for t in _tiles:
		var on: bool = t.id == target
		var sb: StyleBox = UITheme.row_box(on).duplicate()
		if t.id == TRADER:
			sb.bg_color = TraderSign.CLOTH if on else TraderSign.CLOTH_DARK
			sb.border_color = TraderSign.CREAM if on else TraderSign.ORANGE
			sb.set_border_width_all(3 if on else 2)
		# Gegenvorschlag auf dem Tisch: sein Absender in Volksfarbe, wer keinen gemacht hat, tritt zurück.
		if on and _shown >= 0:
			sb.border_color = _partner(_shown).color
			sb.set_border_width_all(4)
		t.modulate.a = 1.0 if _shown < 0 or on or has_counter(t.id) else 0.45
		sb.content_margin_left = 6
		sb.content_margin_right = 4
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		t.add_theme_stylebox_override("panel", sb)
		t.counter = _answers.get(t.id, {}).get("counter", {}) if _waiting < 0 else {}
		t.offer.queue_redraw()
		_fit_status(t.status, "" if not t.counter.is_empty() else _status(t.id))
		if t.source != null:
			_show_source(t)
	if _sign != null:
		_sign.set_active(target == TRADER, _given_good())
		add_theme_stylebox_override("panel", TraderSign.frame() if target == TRADER else UITheme.frame_box(UITheme.BRASS, UITheme.WOOD, 3, UITheme.R_M, Vector2(16, 12)))
	_show_info()
	UITheme.set_fit_text(_offer_label, _action_text())
	UITheme.set_fit_text(_x_label, "Annehmen" if not counter().is_empty() else "Letztes Angebot")
	_style_buttons()


## Antworttext im Porträtfeld: höchstens zwei Zeilen, sonst kleinere Schrift.
func _fit_status(l: Label, text: String) -> void:
	l.text = text
	var fs := UITheme.fs(UITheme.FS_SMALL)
	# Echte Breite des Felds (vor dem ersten Ordnen noch 0: dann eine übliche Breite).
	var w: float = l.get_parent().size.x if l.get_parent().size.x > 1.0 else 62.0
	var shown := l.atr(text)
	var room_h: float = l.get_parent().size.y if l.get_parent().size.y > 1.0 else 44.0
	var font := UITheme.font_body()
	while fs > 10:
		var widest := 0.0
		for word in shown.split(" "):
			widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		# Höhe so, wie das Label sie zeichnet (mit Ersatzschrift für „✗“ und Zeilenabstand): nach dem Ordnen
		# seine eigene Mindesthöhe bei dieser Schrift, vorher geschätzt aus Zeilen × Zeilenhöhe.
		var h: float
		if l.size.x > 1.0:
			l.add_theme_font_size_override("font_size", fs)
			h = l.get_minimum_size().y
		else:
			var line_h := font.get_height(fs)
			var lines := maxf(1.0, roundf(font.get_multiline_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y / line_h))
			h = lines * line_h + (lines - 1.0) * float(l.get_theme_constant("line_spacing"))
		if widest <= w and h <= minf(room_h, 44.0):
			break
		fs -= 1
	l.add_theme_font_size_override("font_size", fs)


## Was der Hauptknopf tut.
func _action_text() -> String:
	if _waiting >= 0:
		return "Wartet auf Antwort"
	match target:
		TRADER:
			return "Beim Händler tauschen"
		BANK:
			return "Mit der Bank tauschen"
		ALL:
			return "Allen anbieten"
	return "%s anbieten" % _partner(target).name


## Genau ein goldener Hauptknopf: A, solange das Angebot gilt, sonst das Annehmen des Gegenvorschlags.
func _style_buttons() -> void:
	var ok := _waiting < 0 and can_offer()
	_offer_btn.add_theme_stylebox_override("panel", UITheme.primary_box("disabled" if not ok else "hover" if _hovered == _offer_btn else "normal"))
	_offer_label.add_theme_color_override("font_color", UITheme.INK if ok else UITheme.PARCHMENT_DIM)
	_back_btn.add_theme_stylebox_override("panel", UITheme.button_box("hover" if _hovered == _back_btn else "normal"))
	var take := not counter().is_empty()
	var state_name := "hover" if _hovered == _x_btn else "normal"
	_x_btn.add_theme_stylebox_override("panel", UITheme.primary_box(state_name) if take and not ok else UITheme.button_box(state_name))
	_x_label.add_theme_color_override("font_color", UITheme.INK if take and not ok else UITheme.PARCHMENT)
	_x_btn.modulate.a = 1.0 if has_x() else 0.0


## Kurzer Stand neben dem Porträt: Kurs, prüft, kann nicht zahlen, abgelehnt.
func _status(id: int) -> String:
	if id == TRADER:
		return tr("noch %d") % _trader.left
	if id == BANK:
		# Woher der Kurs kommt, zeigt das Symbol daneben (_show_source).
		var best := 0
		for g in _goods:
			var r := int(_bank.rates[g])
			if r > 0 and (best == 0 or r < best):
				best = r
		return "%d:1" % best
	if id == ALL:
		return ""
	if id == _waiting:
		return "prüft\u00a0…"
	if _declined(id):
		return "✗ lehnt ab"
	if _sum(want()) > 0 and not _can_pay(id):
		return "✗ kann nicht zahlen"
	if not _can_take(id):
		return "✗ Lager voll"
	return ""


## Zeile unter dem Tisch: Meldung, Antwort, Hindernis oder was gleich passiert; ohne Auswahl leer.
func _show_info() -> void:
	var why := block_reason() if _shown < 0 else ""
	var text := _msg
	if text == "" and _waiting >= 0:
		text = "%s prüft dein Angebot." % _partner(_waiting).name
	if text == "" and _shown < 0:
		for id in _asked():
			if _declined(id) and str(_answers[id].reason) != "":
				text = "%s %s." % [tr(str(_partner(id).name)), tr(str(_answers[id].reason))]
				break
	if text == "":
		text = why
	if text == "" and can_offer():
		text = "Du gibst %s und bekommst %s." % [_describe(give()), _describe(want())]
	UITheme.set_fit_text(_info, text)
	_info.add_theme_color_override("font_color", UITheme.WARN if _msg != "" or why.begins_with("✗") else UITheme.PARCHMENT)


func _describe(a: Array) -> String:
	var parts: Array[String] = []
	for g in a.size():
		if int(a[g]) > 0:
			parts.append("%d %s" % [a[g], _names[g]])
	return ", ".join(parts)


# --- Regeln ---------------------------------------------------------------------

func _sum(a: Array) -> int:
	return a.reduce(func(s, n): return s + int(n), 0)


func _partner(id: int) -> Dictionary:
	for p in _partners:
		if int(p.id) == id:
			return p
	return {}


func _full(room: Array, g: int) -> bool:
	return not room.is_empty() and int(room[g]) <= 0


## Wie viel man dem gewählten Partner (an alle: irgendeinem) je Gut höchstens geben kann: Hand und Platz bei ihm.
func _give_cap(g: int) -> int:
	if _is_shop(target):
		return int(_hand[g])
	var most := 0
	for id in _asked():
		var room: Array = _partner(id).get("room", [])
		most = maxi(most, int(_hand[g]) if room.is_empty() else int(room[g]))
	return mini(int(_hand[g]), most)


## Passt mein Angebot ins Lager von id?
func _can_take(id: int) -> bool:
	var room: Array = _partner(id).get("room", [])
	var gv := give()
	return room.is_empty() or range(gv.size()).all(func(g): return int(gv[g]) <= int(room[g]))


## Wie viel man sich von id je Gut höchstens wünschen kann: sein Bestand und Platz im eigenen Lager.
func _cap(id: int) -> Array:
	var out: Array = _hand.map(func(_n): return 0)
	if _is_shop(id):
		for g in out.size():
			out[g] = 0 if _full(_room, g) else mini(1, int(_shop(id).stock[g]))
		return out
	for p in _partners:
		if id == ALL or int(p.id) == id:
			for g in out.size():
				out[g] = maxi(out[g], int(p.cap[g]))
	if not _room.is_empty():
		for g in out.size():
			out[g] = mini(out[g], int(_room[g]))
	return out


func _can_pay(id: int) -> bool:
	return bool(_partner(id).can_pay.call(want()))


## Hat id genau dieses Angebot schon abgelehnt?
func _declined(id: int) -> bool:
	var a: Dictionary = _answers.get(id, {})
	return not a.is_empty() and a.give == give() and a.want == want()


## An wen sich das Angebot richtet.
func _asked() -> Array:
	if _is_shop(target):
		return []
	return _partners.map(func(p): return int(p.id)) if target == ALL else [target]


## Wer wirklich gefragt wird: kann zahlen und hat dieses Angebot noch nicht abgelehnt.
func recipients() -> Array:
	return _asked().filter(func(id): return _can_pay(id) and _can_take(id) and not _declined(id))


## Gilt das Angebot, sodass A es abschickt?
func can_offer() -> bool:
	return _shown < 0 and _sum(want()) > 0 and block_reason() == ""


## Hindernis für A ("" = keines; ob schon etwas gewählt ist, sagt can_offer).
func block_reason() -> String:
	var g := _sum(give())
	var w := _sum(want())
	var shop := _is_shop(target)
	if shop and not _shop_possible(target):
		return "✗ Dafür hast du von keiner Karte genug."
	if w == 0:
		# Nur geben, nichts wünschen: Verschenken gibt es nicht (wie am Brettspieltisch üblich: Handel ist ein Tausch).
		return "Verschenken geht nicht – wähle auch, was du bekommst." if g > 0 and not shop else ""
	if g == 0:
		return "Du musst auch etwas geben."
	if shop:
		return ""
	if not _asked().any(_can_pay):
		return "✗ Niemand kann das bezahlen." if target == ALL else "✗ %s kann das nicht bezahlen." % _partner(target).name
	if not _asked().any(func(id): return _can_pay(id) and _can_take(id)):
		return "✗ Lager voll"
	if recipients().is_empty():
		return "Schon abgelehnt – ändere dein Angebot."
	return ""


## Gegenvorschlag, der auf dem Tisch liegt: {to, give, want}. {} = mein eigenes Angebot liegt da.
func counter() -> Dictionary:
	if _shown < 0:
		return {}
	var c: Dictionary = _answers[_shown].counter
	return {"to": _shown, "give": c.give, "want": c.want}


func has_counter(id: int) -> bool:
	return _waiting < 0 and not _answers.get(id, {}).get("counter", {}).is_empty()


## Beim Öffnen: ein neuer Gegenvorschlag kommt von selbst auf den Tisch (mehrere: der billigste), sonst der von vorhin.
func _open_counter(before: int) -> void:
	if _waiting >= 0:
		return
	var best := -1
	for id in _answers:
		if not has_counter(id) or _answers[id].get("seen", false):
			continue
		_answers[id]["seen"] = true
		if best < 0 or _extra(id) < _extra(best):
			best = id
	if best >= 0:
		_show_counter(best)
		_fresh_until = Time.get_ticks_msec() + FRESH_MS
	elif has_counter(before):
		_show_counter(before)


## Was der Gegenvorschlag mich unterm Strich kostet.
func _extra(id: int) -> int:
	var c: Dictionary = _answers[id].counter
	return _sum(c.give) - _sum(c.want)


## Legt den Gegenvorschlag von id auf den Tisch, Cursor auf der ersten geänderten Karte.
func _show_counter(id: int) -> void:
	if _shown < 0:
		_mine = net.duplicate()
	_shown = id
	target = id
	var a: Dictionary = _answers[id]
	var first := -1
	for g in net.size():
		net[g] = int(a.counter.want[g]) - int(a.counter.give[g])
		for side in [["give", false], ["want", true]]:
			var n := int(a.counter[side[0]][g])
			if n > 0 and n != int(a[side[0]][g]) and first < 0:
				first = _index_of(g, side[1])
	if first >= 0:
		index = first


# --- Bank und Händler -----------------------------------------------------------

func _is_shop(id: int) -> bool:
	return id == BANK or id == TRADER


func _shop(id: int) -> Dictionary:
	return _trader if id == TRADER else _bank


func _shop_ok(id: int, g: int) -> bool:
	return int(_shop(id).rates[g]) > 0 and int(_hand[g]) >= int(_shop(id).rates[g])


func _shop_possible(id: int) -> bool:
	return not _shop(id).is_empty() and range(_goods).any(func(g): return _shop_ok(id, g))


## Gut, das gerade abgegeben wird (-1 = keins).
func _given_good() -> int:
	return net.find_custom(func(n): return n < 0)


func _wanted_good() -> int:
	return net.find_custom(func(n): return n > 0)


## Günstigster Tausch gegen want_good: kleinster Kurs, bei Gleichstand, wovon am meisten übrig bleibt. -1 = keiner.
func _best_give(want_good: int) -> int:
	var rates: Array = _shop(target).rates
	var best := -1
	var score := 0.0
	for g in _goods:
		if g != want_good and _shop_ok(target, g):
			var s := 1000.0 - 100.0 * int(rates[g]) + (int(_hand[g]) - int(rates[g]))
			if best < 0 or s > score:
				best = g
				score = s
	return best


## Auswahl auf einen Tausch mit Bank oder Händler bringen: 1 gewünschtes Gut, dafür ein anderes genau zum Kurs.
func _set_shop(give_good: int, want_good: int, times := 1) -> void:
	if give_good == want_good or (give_good >= 0 and not _shop_ok(target, give_good)):
		give_good = -1
	if want_good >= 0 and give_good < 0:
		give_good = _best_give(want_good)
	net.fill(0)
	if give_good >= 0:
		net[give_good] = -int(_shop(target).rates[give_good]) * times
	if want_good >= 0:
		net[want_good] = times


## Wie oft der Tausch mit Bank oder Händler gerade auf dem Tisch liegt (mindestens 1).
func shop_times() -> int:
	var w := _wanted_good()
	return maxi(1, int(net[w])) if w >= 0 else 1


## Wie oft give_good gegen want_good höchstens geht: Hand, Platz im Lager, Tausche des Händlers.
func _shop_max(give_good: int, want_good: int) -> int:
	if not _multi or give_good < 0 or want_good < 0:
		return 1
	var rate := int(_shop(target).rates[give_good])
	var most := int(_hand[give_good]) / rate if rate > 0 else 0
	if not _room.is_empty():
		most = mini(most, int(_room[want_good]))
	if target == TRADER:
		most = mini(most, int(_trader.get("left", 1)))
	most = mini(most, int(_shop(target).stock[want_good]))
	return maxi(most, 1)


## Noch einmal mehr oder weniger vom selben Tausch (nur mit _multi und wenn schon beide Seiten liegen). false = nicht zuständig.
func _shop_step(d: int) -> bool:
	var give_good := _given_good()
	var want_good := _wanted_good()
	if not _multi or give_good < 0 or want_good < 0:
		return false
	var k := shop_times() + d
	if d < 0 and k < 1:
		return false
	if k > _shop_max(give_good, want_good):
		var rate := int(_shop(target).rates[give_good])
		if int(_hand[give_good]) < rate * k:
			_msg = "Dafür brauchst du %d %s." % [rate * k, _names[give_good]]
		elif k > int(_shop(target).stock[want_good]):
			_msg = "Mehr %s hat die Bank nicht." % _names[want_good]
		elif target == TRADER and k > int(_trader.get("left", 1)):
			_msg = tr("Der Händler tauscht nur noch %d-mal.") % int(_trader.get("left", 1))
		else:
			_msg = "✗ Lager voll"
		return true
	_set_shop(give_good, want_good, k)
	return true


## Beim Wechsel zu Bank oder Händler bleibt die Wunschkarte stehen, die Gib-Menge passt sich an.
func _to_shop() -> void:
	var cap := _cap(target)
	var w := _wanted_good()
	_set_shop(_given_good(), w if w >= 0 and int(cap[w]) > 0 else -1)


# --- Eingaben -------------------------------------------------------------------

## [Gut, bekomme ich?] zur Cursorstelle i.
func _at(i: int) -> Array:
	return [(i / (2 * ROW)) * ROW + i % ROW, i % (2 * ROW) >= ROW]


func _index_of(good: int, incoming: bool) -> int:
	return (good / ROW) * 2 * ROW + good % ROW + (ROW if incoming else 0)


## Esc schließt das Fenster (wie Zurück), solange kein eigenes Angebot auf Antwort wartet.
func backs() -> bool:
	return _waiting < 0


func handle(cmd: StringName) -> void:
	if _waiting >= 0:
		return
	_msg = ""
	match cmd:
		&"left", &"right":
			index = wrapi(index + (1 if cmd == &"right" else -1), 0, _goods * 2)
		&"up", &"more":
			_change(1)
		&"down", &"less":
			_change(-1)
		&"lb", &"rb":
			var ids := _ids()
			_pick(ids[wrapi(ids.find(target) + (1 if cmd == &"rb" else -1), 0, ids.size())])
			_tick()
		&"pick":
			_pick(_hover_target)
		&"y":
			if _goods > ROW:
				index = (index + 2 * ROW) % (_goods * 2)
				_tick()
		&"x":
			var c := counter()
			if not c.is_empty():
				if Time.get_ticks_msec() < _fresh_until:
					return
				counter_taken.emit(c.to, c.give, c.want)
				return
			if has_x():
				_shown = -1
				net = _last_net()
				target = int(_last.target)
				_tick()
		&"accept":
			_msg = block_reason() if _shown < 0 else ""
			if can_offer():
				_last = {"net": net.duplicate(), "target": target}
				if _is_shop(target):
					banked.emit(target, _given_good(), _wanted_good())
				else:
					offered.emit(recipients(), give(), want())
				return
			refused.emit(_msg)
		&"back":
			# Zuerst den inneren Schritt: Gegenvorschlag weglegen, das eigene Angebot steht wieder da.
			if _shown >= 0:
				net = _mine.duplicate()
				_shown = -1
				_tick()
			else:
				cancelled.emit()
				return
	_update()


## Leiser Menüton für Tasten, die sonst keinen haben.
func _tick() -> void:
	var audio := get_node_or_null("/root/Audio") if is_inside_tree() else null
	if audio != null:
		audio.play("ui_move", -6.0)


func _pick(id: int) -> void:
	if has_counter(id):
		_show_counter(id)
		return
	if id == target:
		return
	if _shown >= 0:
		net = _mine.duplicate()
		_shown = -1
	target = id
	if _is_shop(target):
		_to_shop()


## X tut gerade etwas: Gegenvorschlag annehmen oder letztes Angebot holen.
func has_x() -> bool:
	if _waiting >= 0:
		return false
	return not counter().is_empty() or not _last_net().is_empty()


## Letztes Angebot, wenn es noch bezahlbar und nicht schon eingestellt ist (Bank: zum heutigen Kurs), sonst [].
func _last_net() -> Array:
	if _last.is_empty() or _ids().find(int(_last.target)) < 0:
		return []
	var out: Array = _last.net.duplicate()
	var times: int = maxi(1, int(out.max()))
	for g in out.size():
		if out[g] < 0 and _is_shop(int(_last.target)):
			if not _shop_ok(int(_last.target), g):
				return []
			out[g] = -int(_shop(int(_last.target)).rates[g]) * times
		if -out[g] > int(_hand[g]) or (out[g] > 0 and not _room.is_empty() and out[g] > int(_room[g])):
			return []
	return [] if out == net and int(_last.target) == target else out


## Karte unter dem Cursor: eine mehr oder weniger auf ihrer Seite des Tischs.
func _change(d: int) -> void:
	var at := _at(index)
	var g: int = at[0]
	var incoming: bool = at[1]
	if _is_shop(target):
		_change_shop(g, incoming, d)
		return
	var side := 1 if incoming else -1
	var n := maxi(net[g] * side, 0) + d
	if n < 0:
		return
	if incoming and d > 0 and not _room.is_empty() and n > int(_room[g]) or not incoming and n > _give_cap(g) and n <= int(_hand[g]):
		_msg = "✗ Lager voll"
	elif incoming and n > int(_cap(target)[g]):
		if target == ALL:
			_msg = ("Mehr %s hat niemand." if int(_cap(ALL)[g]) > 0 else "Niemand hat %s.") % _names[g]
		else:
			_msg = ("Mehr %s hat %s nicht." if int(_cap(target)[g]) > 0 else "Kein %s bei %s.") % [_names[g], _partner(target).name]
	elif not incoming and n > int(_hand[g]):
		_msg = ("Mehr %s hast du nicht." if int(_hand[g]) > 0 else "Du hast kein %s.") % _names[g]
	elif d > 0 or net[g] * side > 0:
		# Ab hier ist es wieder mein Angebot, ausgehend vom Angezeigten.
		_shown = -1
		net[g] = n * side


func _change_shop(g: int, incoming: bool, d: int) -> void:
	var shop := _shop(target)
	var give_good := _given_good()
	var want_good := _wanted_good()
	if (g == want_good and incoming or g == give_good and not incoming) and _shop_step(d):
		return
	if incoming:
		if d > 0 and g >= ROW:
			_msg = "Waren gibt es nur bei Mitspielern."
		elif d > 0 and _full(_room, g):
			_msg = "✗ Lager voll"
		elif d > 0 and int(shop.stock[g]) <= 0:
			_msg = "Die Bank hat kein %s mehr." % _names[g]
		elif d > 0:
			_set_shop(give_good, g)
			if _sum(give()) == 0:
				_msg = "✗ Dafür hast du von keiner anderen Karte genug."
		elif want_good == g:
			net.fill(0)
	elif d > 0:
		if int(shop.rates[g]) <= 0:
			_msg = "Waren nehmen nur Mitspieler."
		elif not _shop_ok(target, g):
			_msg = "Dafür brauchst du %d %s." % [shop.rates[g], _names[g]]
		else:
			_set_shop(g, want_good if want_good != g else -1)
	elif give_good == g:
		net[g] = 0


## Maus: markiert die Karte unter dem Zeiger und liefert den Befehl für den Linksklick (&"" = keiner).
func hover(pos: Vector2) -> StringName:
	var cmd := &""
	var hit: Control = null
	for b in [[_offer_btn, &"accept"], [_back_btn, &"back"], [_x_btn, &"x"]]:
		if Pointer.over(b[0], pos) and (b[0] != _x_btn or has_x()):
			hit = b[0]
			cmd = b[1]
	if hit != _hovered:
		_hovered = hit
		_style_buttons()
	if cmd != &"":
		return cmd
	for t in _tiles:
		if Pointer.over(t, pos):
			_hover_target = t.id
			return &"pick"
	var c := _card_at(pos)
	if c == null or _waiting >= 0:
		return &""
	var i := _index_of(c.good, c.incoming)
	if index != i:
		index = i
		_update()
	return &"less" if c.on_minus(pos) else &"more"


## Rechtsklick: auf einer Karte eine weniger, sonst „Zurück“.
func hover_alt(pos: Vector2) -> StringName:
	return &"" if _card_at(pos) == null else &"less"


func _card_at(pos: Vector2) -> Card:
	for c in _give_cards + _want_cards:
		if Pointer.over(c, pos):
			return c
	return null


## Kachel des Partners id (für Tests und Bilder).
func tile(id: int) -> Control:
	for t in _tiles:
		if t.id == id:
			return t
	return null
