extends Control
## HUD des Testmodus Archipel: Spielertafeln mit Lager und Monument-Stufe, Kopfzeile, feste Knopfleiste,
## Meldungen, Ertrags-Marken und eine Liste (Bauliste, Werkstatt-Wahl, Handel).
## Feste Knöpfe: nichts hier ändert Lage oder Größe; Wechselndes steht in festen Plätzen.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const WoodButton = preload("res://scripts/ui/wood_button.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const Res = preload("res://scripts/core/res.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const OfferCard = preload("res://scripts/ui/offer_card.gd")
const TraderSign = preload("res://scripts/ui/trader_sign.gd")
const GainShelf = preload("res://scripts/ui/gain_shelf.gd")

const PANEL_W := 244.0
const PANEL_H := 126.0
const PANEL_GAP := 8.0
const LEFT := 10.0
const TOP := 54.0
const BUTTONS := 6
const BUTTON_SIZE := Vector2(158, 50)
const LIST_W := 430.0
const LIST_ROW_H := 40.0
const LIST_ROWS := 10

var game: AGame
var colors: Array = []
var names: Array = []
var _panels: Array = []
var _top: Label
var _info: Label
var _toast: PanelContainer
var _toast_label: Label
var _toast_left := 0.0
var _buttons: Array = []
var _items: Array = []
var _focus := 0
var _hint_box: Control
var _hint_text := ""
var _hint_kind := ""
var _floats: Control
## Ertragsschilder neben den Spielertafeln: bleiben nach dem Wurf lesbar stehen, während das Spiel weiterläuft.
var gains: GainShelf
var _list: PanelContainer
var _list_title: Label
var _list_rows: Array = []
var _list_items: Array = []
var _list_index := 0
var _list_note: Label
var _help: PanelContainer
var _bar: Control
var _marks: Array = []
## „Bewegung reduzieren“: keine fliegenden Karten.
var reduced := false
var _trader: PanelContainer
## Spieler, den das Band nennt, und die genannten Tausche (-1 = keine Zahl im Text).
var _trader_for := [-1, -1]
var _badges: Array = []
var _window: Control
var _offer_layer: Control
var _offer: OfferCard


## Eigene Symbole der Waren, Reihenfolge wie AGame.NAMES ab RAW (Bretter, Ziegel, Tuch, Brot, Quader).
const WARE_ICONS: Array[Texture2D] = [
	preload("res://assets/icons/ware_planks.svg"), preload("res://assets/icons/ware_tiles.svg"),
	preload("res://assets/icons/ware_cloth.svg"), preload("res://assets/icons/ware_bread.svg"),
	preload("res://assets/icons/ware_block.svg"),
]


## Symbol eines Guts (0–4 Rohstoffe, 5–9 Waren), 256 px: die eine Stelle für alle Anzeigen, klein und groß.
static func good_icon(good: int) -> Texture2D:
	return Res.icon(good) if good < AGame.RAW else WARE_ICONS[good - AGame.RAW]


static func draw_good(ci: CanvasItem, rect: Rect2, good: int, dim := false) -> void:
	ci.draw_texture_rect(good_icon(good), rect, false, Color(1, 1, 1, 0.35) if dim else Color.WHITE)


## Pfeil nach rechts („wird zu“), from = linkes Ende.
static func draw_arrow(ci: CanvasItem, from: Vector2, length: float, color: Color = UITheme.GOLD) -> void:
	var tip := from + Vector2(length, 0)
	var head := length * 0.42
	ci.draw_line(from, tip - Vector2(head * 0.8, 0), color, 3.0, true)
	ci.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-head, -head * 0.75), tip + Vector2(-head, head * 0.75)]), color)


class PlayerPanel extends Control:
	var hud
	var index := 0
	var _last: Array = []
	var _flash: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(PANEL_W, PANEL_H)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flash.resize(AGame.GOODS)
		_flash.fill(0.0)

	func refresh() -> void:
		var stock: Array = hud.game.players[index].stock
		if _last.size() == stock.size():
			for i in stock.size():
				if stock[i] != _last[i]:
					_flash[i] = 1.0
		_last = stock.duplicate()
		queue_redraw()

	func _process(delta: float) -> void:
		var any := false
		for i in _flash.size():
			if _flash[i] > 0.0:
				_flash[i] = maxf(0.0, _flash[i] - delta * 1.4)
				any = true
		if any:
			queue_redraw()

	func _draw() -> void:
		var g: AGame = hud.game
		var pl: Dictionary = g.players[index]
		var active := g.current == index and g.phase != AGame.Phase.GAME_OVER
		var col: Color = hud.colors[index]
		draw_style_box(UITheme.frame_box(UITheme.GOLD if active else UITheme.BRASS_DARK, UITheme.WOOD, 3, 10, Vector2.ZERO), Rect2(Vector2.ZERO, size))
		draw_rect(Rect2(6, 8, 5, size.y - 16), col)
		var crest := Crest.texture(str(pl.people))
		if crest != null:
			draw_texture_rect(crest, Rect2(16, 7, 40, 40), false)
		var font := UITheme.font_bold()
		var title := tr(str(hud.names[index]))
		var fs := 17
		while fs > 12 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 72:
			fs -= 1
		draw_string(font, Vector2(62, 24), title, HORIZONTAL_ALIGNMENT_LEFT, size.x - 70, fs, UITheme.GOLD if active else UITheme.PARCHMENT)
		# Monument: drei Stufen als Türmchen, darunter Schiffe und Seewege.
		for s in 3:
			var done: bool = int(pl.monument) > s
			var r := Rect2(62 + s * 16, 44 - 6 - s * 4, 12, 6 + s * 4)
			draw_rect(r, UITheme.GOLD if done else UITheme.WOOD_DARK)
			draw_rect(r, UITheme.BRASS, false, 1.0)
		var small := UITheme.font_body()
		var ships := g.ship_count(index)
		var line := tr("Schiffe %d · Seewege %d") % [ships, pl.routes.size()]
		draw_string(small, Vector2(116, 44), line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 122, 13, UITheme.PARCHMENT_DIM)
		# Lager: oben Rohstoffe, unten Waren.
		for i in AGame.GOODS:
			var cx := 16.0 + (i % 5) * 45.0
			var cy := 54.0 + (i / 5) * 34.0
			var n: int = pl.stock[i]
			if _flash[i] > 0.0:
				draw_rect(Rect2(cx - 3, cy - 2, 43, 31), Color(UITheme.GOLD, 0.45 * _flash[i]))
			hud.draw_good(self, Rect2(cx, cy + 2, 22, 22), i, n == 0)
			draw_string(font, Vector2(cx + 24, cy + 21), str(n), HORIZONTAL_ALIGNMENT_LEFT, 20, 17, UITheme.PARCHMENT if n > 0 else Color(UITheme.PARCHMENT_DIM, 0.5))


class ListRow extends Control:
	var hud
	var item: Dictionary = {}
	var selected := false

	func _init() -> void:
		custom_minimum_size = Vector2(LIST_W - 36, LIST_ROW_H)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if item.is_empty():
			return
		draw_style_box(UITheme.row_box(selected), Rect2(Vector2.ZERO, size))
		var enabled := bool(item.get("enabled", true))
		var col := UITheme.row_text_color(selected) if enabled else Color(UITheme.PARCHMENT_DIM, 0.55)
		var font := UITheme.font_bold() if selected else UITheme.font_body()
		# Kosten rechts als Symbole mit Zahl; was fehlt, steht in Warnfarbe.
		var cost: Array = item.get("cost", [])
		var have: Array = item.get("have", [])
		var x := size.x - 10.0
		for i in range(cost.size() - 1, -1, -1):
			if int(cost[i]) <= 0:
				continue
			x -= 44.0
			hud.draw_good(self, Rect2(x, size.y * 0.5 - 11, 22, 22), i)
			var missing: bool = have.size() > i and int(have[i]) < int(cost[i])
			draw_string(UITheme.font_bold(), Vector2(x + 24, size.y * 0.5 + 7), str(int(cost[i])), HORIZONTAL_ALIGNMENT_LEFT, 20, 17, UITheme.WARN if missing else UITheme.PARCHMENT)
		var right := tr(str(item.get("right", "")))
		if right != "":
			draw_string(UITheme.font_body(), Vector2(0, size.y * 0.5 + 6), right, HORIZONTAL_ALIGNMENT_RIGHT, x - 8, 16, UITheme.PARCHMENT_DIM)
			x -= UITheme.font_body().get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 8.0
		# Der Titel bekommt den Platz links davon; ist er zu lang, wird die Schrift kleiner.
		var title := tr(str(item.get("text", "")))
		var fs := 19
		while fs > 13 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > x - 22.0:
			fs -= 1
		draw_string(font, Vector2(12, size.y * 0.5 + 7), title, HORIZONTAL_ALIGNMENT_LEFT, x - 20.0, fs, col)


## Abzeichen des Händlers am Knopf „Handeln“: Kurs und übrige Tausche in seinen Farben.
class Badge extends Control:
	var text := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_style_box(UITheme.plaque_box(TraderSign.ORANGE, TraderSign.CREAM, 14), Rect2(Vector2.ZERO, size))
		draw_string(UITheme.font_bold(), Vector2(0, 18), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, UITheme.INK)


## Karte, die beim Handel von einer Tafel zur anderen fliegt.
class FlyCard extends Control:
	var good := 0

	func _draw() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var rect := Rect2(Vector2.ZERO, size)
		if good < AGame.RAW:
			draw_texture_rect(GameCard.res_texture(good), rect, false)
		else:
			GameCard.draw_ware(self, rect, good, AGame.NAMES[good])


## Anleitung: die fünf Umwandlungen „Rohstoff → Ware“ als Bilderzeile.
class WareRow extends Control:
	var hud

	func _init() -> void:
		custom_minimum_size = Vector2(730, 36)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var step := size.x / AGame.RAW
		for raw in AGame.RAW:
			var x := step * (raw + 0.5) - 52.0
			hud.draw_good(self, Rect2(x, 2, 32, 32), raw)
			hud.draw_arrow(self, Vector2(x + 40, 18), 22.0)
			hud.draw_good(self, Rect2(x + 70, 2, 32, 32), AGame.RAW + raw)


## Kleine goldene Marke an einem Knopf der Aktionsleiste.
class ButtonMark extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(16, 16)
		size = Vector2(16, 16)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_circle(Vector2(8, 8), 7.0, UITheme.WOOD_DARK)
		draw_circle(Vector2(8, 8), 5.0, UITheme.GOLD)


class GoodFloat extends Control:
	var hud
	var good := 0
	var amount := 1
	var color := Color.WHITE

	func _draw() -> void:
		draw_circle(Vector2(17, 17), 19, Color(UITheme.WOOD_DARK, 0.85))
		draw_arc(Vector2(17, 17), 19, 0, TAU, 28, color, 3.0, true)
		hud.draw_good(self, Rect2(5, 5, 24, 24), good)
		draw_string(UITheme.font_bold(), Vector2(40, 25), "+%d" % amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UITheme.PARCHMENT)
		draw_string(UITheme.font_bold(), Vector2(39, 24), "+%d" % amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UITheme.WOOD_DARK.lerp(UITheme.PARCHMENT, 0.92))


func setup(g: AGame, player_colors: Array, player_names: Array) -> void:
	game = g
	colors = player_colors
	names = player_names
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.make_theme()
	for p in g.players.size():
		var panel := PlayerPanel.new()
		panel.hud = self
		panel.index = p
		panel.position = Vector2(LEFT, TOP + p * (PANEL_H + PANEL_GAP))
		add_child(panel)
		_panels.append(panel)
	# Kopfzeile.
	var top_box := PanelContainer.new()
	top_box.add_theme_stylebox_override("panel", UITheme.plaque_box())
	_place(top_box, 0.5, 0.0, Rect2(-310, 8, 620, 38))
	top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_box)
	_top = UITheme.label("", "body")
	_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top.clip_text = true
	top_box.add_child(UITheme.fixed_slot(_top, 26))
	# Meldung (fester Platz, wird nur ein- und ausgeblendet).
	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", UITheme.ribbon_box())
	_place(_toast, 0.5, 0.0, Rect2(-310, 54, 620, 40))
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	add_child(_toast)
	# Dunkle Schrift auf hellem Band, ohne den hellen Schatten des Themas.
	_toast_label = UITheme.label("", "body", UITheme.INK)
	_toast_label.add_theme_font_override("font", UITheme.font_bold())
	_toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.clip_text = true
	_toast.add_child(UITheme.fixed_slot(_toast_label, 26))
	# Knopfleiste unten: Infozeile, sechs feste Knöpfe, Tastenhinweise.
	var bar := VBoxContainer.new()
	var bar_w := BUTTONS * (BUTTON_SIZE.x + 8)
	_place(bar, 0.5, 1.0, Rect2(-bar_w * 0.5 + 126, -124, bar_w, 118))
	bar.add_theme_constant_override("separation", 4)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	_bar = bar
	_info = UITheme.label("", "small", UITheme.PARCHMENT)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.clip_text = true
	_info.add_theme_color_override("font_outline_color", UITheme.WOOD_DARK)
	_info.add_theme_constant_override("outline_size", 6)
	# Dunkler Grund genau hinter dem Text, damit er auch über Feldmarken und Inseln lesbar bleibt.
	var back := Panel.new()
	back.show_behind_parent = true
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back_box := StyleBoxFlat.new()
	back_box.bg_color = Color(UITheme.WOOD_DARK, 0.8)
	back_box.set_corner_radius_all(8)
	back.add_theme_stylebox_override("panel", back_box)
	_info.add_child(back)
	_info.draw.connect(func():
		var font := _info.get_theme_font("font")
		var w := minf(_info.size.x, font.get_string_size(_info.atr(_info.text), HORIZONTAL_ALIGNMENT_LEFT, -1, _info.get_theme_font_size("font_size")).x + 24.0)
		back.visible = _info.text != ""
		back.position = Vector2((_info.size.x - w) * 0.5, 0)
		back.size = Vector2(w, _info.size.y))
	bar.add_child(UITheme.fixed_slot(_info, 24))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(row)
	for i in BUTTONS:
		var b := WoodButton.new()
		b.custom_minimum_size = BUTTON_SIZE
		b.setup("", "")
		b.visible = false
		# Fester Platz je Knopf: ein leerer Platz bleibt frei, nichts rückt nach.
		var slot := Control.new()
		slot.custom_minimum_size = BUTTON_SIZE
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(b)
		b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.add_child(slot)
		_buttons.append(b)
		# Dezente Marke oben rechts am Knopf (fester Platz): hier gibt es noch etwas zu tun.
		var mark := ButtonMark.new()
		mark.position = Vector2(BUTTON_SIZE.x - 13, -6)
		mark.visible = false
		slot.add_child(mark)
		_marks.append(mark)
		var badge := Badge.new()
		badge.position = Vector2(BUTTON_SIZE.x - 74, -15)
		badge.size = Vector2(80, 25)
		badge.visible = false
		slot.add_child(badge)
		_badges.append(badge)
	_hint_box = Control.new()
	_hint_box.custom_minimum_size = Vector2(0, 30)
	_hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_hint_box)
	_floats = Control.new()
	_floats.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_floats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_floats)
	gains = GainShelf.new()
	add_child(gains)
	_build_list()
	refresh()


## Feste Lage: Ankerpunkt (ax, ay) im Bild, rect relativ dazu.
static func _place(c: Control, ax: float, ay: float, rect: Rect2) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = rect.position.x
	c.offset_top = rect.position.y
	c.offset_right = rect.end.x
	c.offset_bottom = rect.end.y
	c.custom_minimum_size = rect.size


func _build_list() -> void:
	_list = PanelContainer.new()
	UITheme.menu_panel(_list, UITheme.GOLD, Vector2(18, 14))
	_place(_list, 1.0, 0.5, Rect2(-LIST_W - 14, -280, LIST_W, 560))
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.visible = false
	add_child(_list)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(box)
	_list_title = UITheme.title_label("", 24)
	_list_title.clip_text = true
	box.add_child(UITheme.fixed_slot(_list_title, 34))
	for i in LIST_ROWS:
		var r := ListRow.new()
		r.hud = self
		box.add_child(r)
		_list_rows.append(r)
	_list_note = UITheme.label("", "small", UITheme.PARCHMENT_DIM)
	_list_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list_note.custom_minimum_size = Vector2(LIST_W - 40, 0)
	box.add_child(UITheme.fixed_slot(_list_note, 48))


func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		_toast.modulate.a = clampf(_toast_left / 0.3, 0.0, 1.0)


func refresh() -> void:
	for panel in _panels:
		panel.refresh()
	for r in _list_rows:
		r.queue_redraw()


func set_top(text: String) -> void:
	_top.text = text


func toast(text: String, seconds := 2.6) -> void:
	_toast_label.text = text
	# Unter dem Band des Händlers, solange es steht.
	var top := float(TOP) + (74.0 if is_instance_valid(_trader) and not _trader.is_queued_for_deletion() else 0.0)
	_toast.offset_bottom += top - _toast.offset_top
	_toast.offset_top = top
	_toast_left = seconds
	_toast.modulate.a = 1.0


## Mitte der Spielertafel (Ziel für Ertrags-Marken).
func panel_center(p: int) -> Vector2:
	return _panels[p].position + Vector2(PANEL_W, PANEL_H) * 0.5


## Schild „+N Gut“ neben der Tafel von Spieler p, ruhig und voll lesbar für `read` Sekunden.
func show_gain(p: int, amounts: Array, read: float) -> void:
	var panel: Control = _panels[p]
	var s = gains.open(p, colors[p], range(AGame.GOODS).map(good_icon), panel.position + Vector2(PANEL_W + 8.0, PANEL_H * 0.5))
	for i in amounts.size():
		s.set_count(i, int(amounts[i]))
	gains.rest(s, read)


## Immer über Fenstern, Angebot und Bändern; die Zeit ruht in der Pause.
func tick_gains(delta: float, fade: float) -> void:
	if gains.get_index() != get_child_count() - 1:
		gains.move_to_front()
	gains.tick(delta, fade, reduced)


## Kleine Marke „+n Gut“ an einer Bildstelle, die zur Spielertafel fliegt und verblasst.
func pop(at: Vector2, good: int, amount: int, player: int, delay := 0.0) -> void:
	var f := GoodFloat.new()
	f.hud = self
	f.good = good
	f.amount = amount
	f.color = colors[player]
	f.size = Vector2(80, 36)
	f.position = at - Vector2(30, 18)
	f.modulate.a = 0.0
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floats.add_child(f)
	var tw := f.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(f, "modulate:a", 1.0, 0.12)
	tw.tween_property(f, "position", f.position + Vector2(0, -26), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(f, "position", panel_center(player) - Vector2(30, 18), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(f, "modulate:a", 0.0, 0.5)
	tw.tween_callback(f.queue_free)


# ---------------------------------------------------------------- Handel

## Ereignisband des Fahrenden Händlers: helles Band wie im klassischen Spiel, mit seinem Gesicht und orangem Rand.
func show_trader(text: String, seconds: float, player: int, trades := -1) -> void:
	_drop_trader()
	_trader_for = [player, trades]
	_trader = PanelContainer.new()
	_trader.name = "HaendlerBand"
	_trader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trader.add_theme_stylebox_override("panel", UITheme.frame_box(TraderSign.ORANGE, TraderSign.CREAM, 4, 14, Vector2(18, 6)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_trader.add_child(row)
	row.add_child(TraderSign.face(54.0))
	var l := UITheme.label(text, "body", UITheme.INK)
	l.add_theme_font_override("font", UITheme.font_bold())
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.custom_minimum_size.x = 520
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.fit_text(l, UITheme.fs(24), 14)
	row.add_child(l)
	add_child(_trader)
	_trader.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_trader.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_trader.offset_left = 0
	_trader.offset_right = 0
	_trader.offset_top = TOP
	_trader.offset_bottom = TOP
	_toast.modulate.a = 0.0
	_toast_left = 0.0
	var band := _trader
	var tw := band.create_tween()
	if not reduced:
		band.modulate.a = 0.0
		tw.tween_property(band, "modulate:a", 1.0, 0.2)
	tw.tween_interval(seconds)
	tw.tween_property(band, "modulate:a", 0.0, 0.0 if reduced else 0.3)
	tw.tween_callback(band.queue_free)


## Nimmt das Band sofort weg, wenn es nicht mehr stimmt: anderer Spieler am Zug oder schon getauscht.
func check_trader(current: int, left: int) -> void:
	if _trader_for[0] != current or (_trader_for[1] >= 0 and _trader_for[1] != left):
		_drop_trader()


func _drop_trader() -> void:
	if is_instance_valid(_trader):
		_trader.queue_free()
	_trader = null



## Handelsfenster unten rechts wie im klassischen Spiel; das Brett bleibt links und oben frei.
func show_window(w: Control) -> void:
	hide_window()
	_window = w
	var style := w.get_theme_stylebox("panel") if w.has_theme_stylebox_override("panel") else UITheme.frame_box(UITheme.BRASS, UITheme.WOOD, 3, 10, Vector2(16, 12))
	w.add_theme_stylebox_override("panel", style)
	UITheme.studs(w)
	add_child(w)
	move_child(_floats, -1)
	w.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	w.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	w.grow_vertical = Control.GROW_DIRECTION_BEGIN
	w.offset_left = -12
	w.offset_right = -12
	w.offset_top = -12
	w.offset_bottom = -12


func hide_window() -> void:
	if is_instance_valid(_window):
		remove_child(_window)
		_window.queue_free()
	_window = null


## Angebotstafel für einen Menschen (dieselbe wie im klassischen Spiel).
func show_offer(from_pl, to_pl, have: Array, give: Array, want: Array, can_pay: bool, kind: String) -> void:
	hide_offer()
	_offer_layer = ColorRect.new()
	_offer_layer.color = Color(0.05, 0.035, 0.02, 0.8)
	_offer_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_offer_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_offer_layer)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_offer_layer.add_child(center)
	var pc := PanelContainer.new()
	UITheme.menu_panel(pc, UITheme.GOLD, Vector2(30, 20))
	center.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	v.add_child(UITheme.title_label("Handelsangebot", UITheme.fs(32)))
	_offer = OfferCard.new()
	_offer.setup(from_pl, to_pl, have, give, want, can_pay, kind)
	v.add_child(_offer)


func hide_offer() -> void:
	if is_instance_valid(_offer_layer):
		_offer_layer.queue_free()
	_offer_layer = null


func offer_hover(pos: Vector2) -> StringName:
	return _offer.hover(pos) if is_instance_valid(_offer_layer) else &""


## Handel abgeschlossen: Die Karten fliegen zwischen den Spielertafeln (b < 0: zur Bank am rechten Rand).
func fly_trade(a: int, b: int, give: Array, get_goods: Array) -> void:
	if reduced or not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var pa := panel_center(a)
	var pb := panel_center(b) if b >= 0 else Vector2(get_viewport_rect().size.x * 0.6, get_viewport_rect().size.y * 0.5)
	for lane in [[give, pa, pb, 0.0], [get_goods, pb, pa, 0.12]]:
		for i in mini(lane[0].size(), 6):
			var f := FlyCard.new()
			f.good = int(lane[0][i])
			f.size = Vector2(40, 55)
			f.pivot_offset = f.size * 0.5
			f.position = lane[1] - f.size * 0.5 + Vector2(8 * i, 0)
			f.modulate.a = 0.0
			f.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_floats.add_child(f)
			var tw := f.create_tween()
			tw.tween_interval(lane[3] + 0.06 * i)
			tw.tween_property(f, "modulate:a", 1.0, 0.08)
			tw.tween_property(f, "position", lane[2] - f.size * 0.5, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(f, "modulate:a", 0.0, 0.15)
			tw.tween_callback(f.queue_free)


# ---------------------------------------------------------------- Anleitung

## Text-Tafel in der Bildmitte (kurze Spielanleitung); lines sind Absätze. Nach Absatz wares_after folgt die
## Bilderzeile der Waren.
func show_help(title: String, lines: Array, kind: String, wares_after := -1) -> void:
	hide_help()
	_help = PanelContainer.new()
	UITheme.menu_panel(_help, UITheme.GOLD, Vector2(28, 20))
	_place(_help, 0.5, 0.5, Rect2(-372, -300, 790, 600))
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_help)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help.add_child(box)
	box.add_child(UITheme.title_label(title, 30))
	for i in lines.size():
		var l := UITheme.label(str(lines[i]), "body")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(730, 0)
		l.add_theme_font_size_override("font_size", 18)
		box.add_child(l)
		if i == wares_after:
			var row := WareRow.new()
			row.hud = self
			box.add_child(row)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	box.add_child(KeyHints.make(kind, "A: weiter", 24.0, 17))


func hide_help() -> void:
	if _help != null:
		_help.queue_free()
		_help = null


func help_open() -> bool:
	return _help != null


# ---------------------------------------------------------------- Knopfleiste

## items: [{id, text, enabled, info}] (höchstens 6). Die Knöpfe behalten Platz und Größe.
func set_actions(items: Array, keep_focus := false) -> void:
	var old_id := current_action()
	_items = items
	for i in BUTTONS:
		var b: WoodButton = _buttons[i]
		_badges[i].text = str(items[i].get("badge", "")) if i < items.size() else ""
		_badges[i].visible = _badges[i].text != ""
		_badges[i].queue_redraw()
		if i < items.size():
			b.setup(str(items[i].id), str(items[i].text))
			b.visible = true
			b.self_modulate.a = 1.0 if bool(items[i].get("enabled", true)) else 0.45
			b.get_child(0).modulate.a = 1.0 if bool(items[i].get("enabled", true)) else 0.45
		else:
			b.setup("", "")
			b.visible = false
		_marks[i].visible = i < items.size() and bool(items[i].get("mark", false))
	_focus = 0
	if keep_focus:
		for i in items.size():
			if str(items[i].id) == old_id:
				_focus = i
	_apply_focus()


func _apply_focus() -> void:
	for i in BUTTONS:
		_buttons[i].focused = i == _focus and i < _items.size()
	_info.text = str(_items[_focus].get("info", "")) if _focus < _items.size() else ""


## Hängt ein Fenster so ein, dass Infozeile und Tastenhinweise der Leiste darüber sichtbar bleiben.
func add_under_bar(c: Control) -> void:
	add_child(c)
	move_child(c, _bar.get_index())


func set_info(text: String) -> void:
	_info.text = text


func current_action() -> String:
	return str(_items[_focus].id) if _focus < _items.size() else ""


func action_enabled() -> bool:
	return _focus < _items.size() and bool(_items[_focus].get("enabled", true))


func move_action(step: int) -> void:
	if _items.is_empty():
		return
	_focus = wrapi(_focus + step, 0, _items.size())
	_apply_focus()


func press_action() -> void:
	if _focus < _items.size():
		_buttons[_focus].press()


## Knopf unter dem Mauszeiger auswählen; true, wenn einer getroffen ist.
func hover_action(pos: Vector2) -> bool:
	for i in _items.size():
		if _buttons[i].get_global_rect().has_point(pos):
			if i != _focus:
				_focus = i
				_apply_focus()
			return true
	return false


func set_hints(kind: String, base: String) -> void:
	if kind == _hint_kind and base == _hint_text:
		return
	_hint_kind = kind
	_hint_text = base
	for c in _hint_box.get_children():
		c.queue_free()
	if base == "":
		return
	var row := KeyHints.make(kind, base, 24.0, 16)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hint_box.add_child(row)


# ---------------------------------------------------------------- Liste

## items: [{id, text, cost (10 Zahlen), have, right, enabled, note}].
func show_list(title: String, items: Array, index := 0) -> void:
	_list_title.text = title
	_list_items = items
	_list_index = clampi(index, 0, maxi(0, items.size() - 1))
	_list.visible = true
	_render_list()


func hide_list() -> void:
	_list.visible = false
	_list_items = []


func list_open() -> bool:
	return _list.visible


func _render_list() -> void:
	# Mehr Einträge als Zeilen: das Fenster wandert mit der Auswahl.
	var first := clampi(_list_index - LIST_ROWS + 1, 0, maxi(0, _list_items.size() - LIST_ROWS))
	for i in LIST_ROWS:
		var r: ListRow = _list_rows[i]
		var k := first + i
		r.item = _list_items[k] if k < _list_items.size() else {}
		r.selected = k == _list_index
		r.queue_redraw()
	_show_note()


## Hinweis zum gewählten Eintrag; die Schrift wird kleiner, bis er in den festen Platz passt.
func _show_note() -> void:
	var text := str(list_item().get("note", ""))
	var font := _list_note.get_theme_font("font")
	var fs := UITheme.fs(16)
	while fs > 12 and font.get_multiline_string_size(tr(text), HORIZONTAL_ALIGNMENT_LEFT, LIST_W - 40, fs).y > 50.0:
		fs -= 1
	_list_note.add_theme_font_size_override("font_size", fs)
	_list_note.text = text


func list_item() -> Dictionary:
	return _list_items[_list_index] if _list_index < _list_items.size() else {}


func move_list(step: int) -> void:
	if _list_items.is_empty():
		return
	_list_index = wrapi(_list_index + step, 0, _list_items.size())
	_render_list()


func hover_list(pos: Vector2) -> bool:
	if not _list.visible:
		return false
	var first := clampi(_list_index - LIST_ROWS + 1, 0, maxi(0, _list_items.size() - LIST_ROWS))
	for i in LIST_ROWS:
		if first + i < _list_items.size() and _list_rows[i].get_global_rect().has_point(pos):
			if first + i != _list_index:
				_list_index = first + i
				# Fenster nicht verschieben, nur die Auswahl.
				for j in LIST_ROWS:
					_list_rows[j].selected = first + j == _list_index
					_list_rows[j].queue_redraw()
				_show_note()
			return true
	return false
