extends Control
## HUD des Testmodus Archipel: Meldungen und Ertrags-Marken. Spielertafeln und Rohstoffspalten sind die des
## klassischen Spiels (base, a_base_hud.gd), die Aktionsleiste steht in a_action_bar.gd.
## Nichts hier ändert Lage oder Größe; Wechselndes steht in festen Plätzen.

const Tempo = preload("res://scripts/core/tempo.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const Res = preload("res://scripts/core/res.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const OfferCard = preload("res://scripts/ui/offer_card.gd")
const TraderSign = preload("res://scripts/ui/trader_sign.gd")
const GainShelf = preload("res://scripts/ui/gain_shelf.gd")
const ABaseHud = preload("res://scripts/archipel/a_base_hud.gd")

## Linker Rand, den die Karte frei lässt (Spielertafeln, Rohstoffe, Waren).
const LEFT_UI := ABaseHud.LEFT_UI_ARCHIPEL
const TOP := 54.0

var game: AGame
var colors: Array = []
var names: Array = []
## Gemeinsame Bausteine des klassischen HUD (Spielertafeln, Rohstoffspalten).
var base: ABaseHud
var _info: Label
var _toast: PanelContainer
var _toast_label: Label
var _toast_left := 0.0
var _hint_box: Control
var _hint_text := ""
var _hint_kind := ""
var _floats: Control
## Ertragsschilder neben den Spielertafeln: bleiben nach dem Wurf lesbar stehen, während das Spiel weiterläuft.
var gains: GainShelf
var _help: PanelContainer
var _bar: Control
## „Bewegung reduzieren“: keine fliegenden Karten.
var reduced := false
var _trader: PanelContainer
## Spieler, den das Band nennt, und die genannten Tausche (-1 = keine Zahl im Text).
var _trader_for := [-1, -1]
var _window: Control
var _offer_layer: Control
var _offer: OfferCard
var _vm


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


## vm: Brücke a_view_model.gd (Namen, Farben und Völker der Spieler für die gemeinsamen Bausteine).
func setup(g: AGame, player_colors: Array, player_names: Array, vm) -> void:
	game = g
	colors = player_colors
	names = player_names
	_vm = vm
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.make_theme()
	base = ABaseHud.new()
	base.a = g
	base.ware_icons = WARE_ICONS
	base.theme = theme
	add_child(base)
	base.prewarm(vm)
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
	# Unten: Infozeile und Tastenhinweise. Die Aktionen des Zugs stehen in a_action_bar.gd.
	var bar := VBoxContainer.new()
	_place(bar, 0.5, 1.0, Rect2(-372, -70, 996, 62))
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


func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		_toast.modulate.a = clampf(_toast_left / 0.3, 0.0, 1.0)


func refresh() -> void:
	base.update_players(_vm)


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
	return base.player_rect(p).get_center()


## Schild „+N Gut“ neben der Tafel von Spieler p, ruhig und voll lesbar für `read` Sekunden.
func show_gain(p: int, amounts: Array, read: float) -> void:
	var s = gains.open(p, colors[p], range(AGame.GOODS).map(good_icon), base.gain_anchor(p))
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
	tw.set_speed_scale(Tempo.rate())
	tw.tween_interval(delay)
	tw.tween_property(f, "modulate:a", 1.0, 0.12)
	tw.tween_property(f, "position", f.position + Vector2(0, -26), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(f, "position", base.good_anchor(player, good) - Vector2(17, 17), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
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
	tw.set_speed_scale(Tempo.text_rate())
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
			tw.set_speed_scale(Tempo.rate())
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


# ---------------------------------------------------------------- Zeile unten

## Hängt ein Fenster so ein, dass Infozeile und Tastenhinweise der Leiste darüber sichtbar bleiben;
## under_toast: auch die Meldung oben bleibt darüber.
func add_under_bar(c: Control, under_toast := false) -> void:
	add_child(c)
	move_child(c, _toast.get_index() if under_toast else _bar.get_index())


func set_info(text: String) -> void:
	_info.text = text


## Tastenhinweis „F1 / Y: Anleitung“ (die Anleitung ist nur ein Hotkey, kein Knopf).
static func help_hint(kind: String) -> String:
	return ("F1" if kind == "keyboard" else "Y") + ": " + TranslationServer.translate("Anleitung")


## help: im eigenen Zug mit dem Eintrag für die Anleitung.
func set_hints(kind: String, base: String, help := false) -> void:
	if help and base != "":
		base = tr(base) + " · " + help_hint(kind)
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
