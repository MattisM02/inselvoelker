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
const CoinFlight = preload("res://scripts/view/coin_flight.gd")
const PixelXform = preload("res://scripts/ui/pixel_xform.gd")
const ResStrip = preload("res://scripts/ui/res_strip.gd")
const KtBox = preload("res://scripts/ui/kt_box.gd")

## Linker Rand, den die Karte frei lässt (Spielertafeln, Rohstoffe, Waren).
const LEFT_UI := ABaseHud.LEFT_UI_ARCHIPEL
const TOP := 54.0
## Händler-Band: mittig in der Lücke zwischen Waren-Spalte und Protokoll bzw. Zieltafel, nie darüber.
const RIGHT_UI := ABaseHud.LOG_RIGHT + ABaseHud.LOG_SIZE.x
const TRADER_W := 1280.0 - LEFT_UI - RIGHT_UI - 20.0

var game: AGame
var colors: Array = []
var names: Array = []
## Gemeinsame Bausteine des klassischen HUD (Spielertafeln, Rohstoffspalten).
var base: ABaseHud
## Sofa: liefert {people, color} des Menschen, dem die Tastenzeile gilt, oder {} (vom Bildschirm gesetzt).
var hint_owner := Callable()
var _info: Label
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
			GameCard.draw_res_card(self, rect, good)
		else:
			GameCard.draw_ware(self, rect, good, AGame.NAMES[good])


## Anleitung: die fünf Ketten „Rohstoff → Ware → wofür“ als Bilder.
class WareRow extends Control:
	var hud
	var player := 0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		custom_minimum_size = Vector2(1000, 74)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var step := size.x / AGame.RAW
		for raw in AGame.RAW:
			var x := step * (raw + 0.5) - 52.0
			hud.draw_good(self, Rect2(x, 2, 32, 32), raw)
			hud.draw_arrow(self, Vector2(x + 40, 18), 22.0)
			hud.draw_good(self, Rect2(x + 70, 2, 32, 32), AGame.RAW + raw)
			var uses := ABaseHud.Purpose.of(hud.game, player, AGame.RAW + raw)
			for i in uses.size():
				ABaseHud.Purpose.draw_picture(self, Rect2(step * (raw + 0.5) + (i - uses.size() * 0.5) * 44.0 + 2.0, 40, 40, 32), uses[i], str(hud.game.players[player].people))


## Ertragsmarke: Aufsteigen am Feld und Flug zur Tafel (s); zusammen wie bisher, damit die Wartezeit der Computer passt.
const POP_RISE := 0.34
const POP_FLY := 0.56
## Durchmesser der Münze einer Marke (ihr Ring in Volksfarbe blendet im Anflug aus). Am Ziel landet sie wie im
## klassischen Spiel in genau der Größe des Symbols der Spalte dicht daneben, wartet dort (A-19) und gleitet dann
## deckungsgleich in das Symbol (CoinFlight.sink).
const FLOAT_D := 28.0


class GoodFloat extends Control:
	var hud
	var good := 0
	var amount := 1
	var color := Color.WHITE
	## Vom Sturm verhindert: blass und durchgestrichen wie Verfallenes auf dem Ertragsschild.
	var blocked := false
	var player := -1
	## Noch nicht auf der Tafel gezählt: Die Zahl dort steigt erst, wenn die Marke an ihr gewartet hat.
	var held := true
	## Deckungsgleich im Symbol der Spalte angekommen: Im nächsten Bild übernimmt das Symbol.
	var docked := false:
		set(v):
			docked = v
			set_process(v)

	## Ein Bild nach der Deckung: Die Tafel zählt hoch (ihr Symbol pulsiert), die Marke ist weg.
	func _process(_delta: float) -> void:
		if not docked:
			set_process(false)
			return
		held = false
		visible = false
		set_process(false)
		hud.base.refresh_held()
		queue_free()
	## Deckkraft von „+n“: Beim Landen blendet die Zahl aus, die Marke wird zur Münze in der Spalte.
	var label_a := 1.0:
		set(v):
			if v != label_a:
				label_a = v
				queue_redraw()
	## Deckkraft des Rings in Volksfarbe: Im Anflug auf die Spalte blendet er aus – dort landet nur die Münze,
	## dasselbe Bild wie das Symbol der Spalte.
	var ring_a := 1.0:
		set(v):
			if v != ring_a:
				ring_a = v
				queue_redraw()

	func _draw() -> void:
		# Dieselbe Glättung wie die Spalte, damit Marke und Symbol am Ziel gleich aussehen: Rohstoffmünzen wie
		# res_coin.gd, Waren wie die Warenspalte (res_strip.gd zeichnet eigene Bilder mit dem Filter der Tafel).
		var filter := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if good < AGame.RAW else CanvasItem.TEXTURE_FILTER_PARENT_NODE
		if texture_filter != filter:
			texture_filter = filter
		# Das Symbol (Münze) steht für sich, ein feiner Ring in Volksfarbe sagt, wessen Ertrag es ist.
		if ring_a > 0.0:
			draw_arc(Vector2(17, 17), 18.5, 0, TAU, 32, Color(color, color.a * ring_a), 1.7, true)
		if blocked:
			hud.draw_good(self, Rect2(3, 3, 28, 28), good, true)
			draw_line(Vector2(6, 28), Vector2(28, 6), UITheme.INK_BAND, 5.0, true)
			draw_line(Vector2(6, 28), Vector2(28, 6), UITheme.LACQUER_LINE, 2.6, true)
			return
		hud.draw_good(self, Rect2(3, 3, 28, 28), good)
		if label_a <= 0.0:
			return
		draw_string(UITheme.font_bold(), Vector2(40, 26), "+%d" % amount, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SUBHEAD, Color(UITheme.INK_BAND, 0.8 * label_a))
		draw_string(UITheme.font_bold(), Vector2(39, 25), "+%d" % amount, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SUBHEAD, Color(UITheme.PARCHMENT, label_a))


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
	base.held_of = _held_of
	base.log_icon = good_icon
	base.theme = theme
	add_child(base)
	base.goal.icons = good_icon
	base.prewarm(vm)
	# Unten: Infozeile. Die Tastenhinweise stehen unten rechts (gemeinsame Zeile von hud.gd), die Aktionen des
	# Zugs in a_action_bar.gd.
	var bar := VBoxContainer.new()
	_place(bar, 0.5, 1.0, INFO_RECT)
	bar.add_theme_constant_override("separation", 4)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	_bar = bar
	resized.connect(_fit_info)
	_fit_info()
	var r := get_node_or_null("/root/InputRouter")
	if r != null and r.has_signal("touch_mode_changed"):
		r.touch_mode_changed.connect(_on_touch_mode)
	_info = UITheme.label("", "small", UITheme.PARCHMENT)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.clip_text = true
	_info.add_theme_color_override("font_outline_color", UITheme.INK_BAND)
	_info.add_theme_constant_override("outline_size", 6)
	# Dunkler Grund genau hinter dem Text, damit er auch über Feldmarken und Inseln lesbar bleibt.
	var back := Panel.new()
	back.show_behind_parent = true
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back_box := UITheme.panel_style(Color(UITheme.INK_BAND, 0.8), Color(UITheme.GOLD_SHADE, 0.6), UITheme.BORDER, UITheme.R_S)
	back_box.shadow_size = 0
	back_box.content_margin_top = 0
	back_box.content_margin_bottom = 0
	back.add_theme_stylebox_override("panel", back_box)
	_info.add_child(back)
	_info.draw.connect(func():
		var font := _info.get_theme_font("font")
		var w := minf(_info.size.x, font.get_string_size(_info.atr(_info.text), HORIZONTAL_ALIGNMENT_LEFT, -1, _info.get_theme_font_size("font_size")).x + 24.0)
		back.visible = _info.text != ""
		back.position = Vector2((_info.size.x - w) * 0.5, 0)
		back.size = Vector2(w, _info.size.y))
	bar.add_child(UITheme.fixed_slot(_info, 24))
	_floats = Control.new()
	_floats.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_floats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_floats)
	gains = GainShelf.new()
	add_child(gains)
	refresh()


## Finger kommt oder geht: Infozeile einmal mit der Leiste neu legen.
func _on_touch_mode(_on: bool) -> void:
	_fit_info.call_deferred()


## Infozeile im 1280er-Entwurf, relativ zur unteren Bildmitte.
const INFO_RECT := Rect2(-372, -70, 996, 62)


## Ist das Bild schmaler als der Entwurf (UI-Größe 125 % bei 16:9 und 16:10: 1024 breit), endet die Infozeile
## 12 px vor dem Rand statt außerhalb; links bleibt sie, wo sie ist. Fest je Bildgröße.
func _fit_info() -> void:
	if _bar == null:
		return
	var half := 640.0
	if size.x > 1.0:
		half = size.x * 0.5 - UITheme.hud_inset(size)
	var left := maxf(INFO_RECT.position.x, -half + 12.0)
	var right := minf(INFO_RECT.end.x, half - 12.0)
	_bar.custom_minimum_size.x = right - left
	_bar.offset_left = left
	_bar.offset_right = right
	# Mit Finger steht die Infozeile mit der Leiste höher (a_action_bar.gd).
	var lift: float = load("res://scripts/ui/hud.gd").lift_px()
	_bar.offset_top = INFO_RECT.position.y - lift
	_bar.offset_bottom = INFO_RECT.end.y - lift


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


func refresh() -> void:
	base.update_players(_vm)


func toast(text: String, seconds := 2.6) -> void:
	base.toast(text, seconds, true)


## Mitte der Spielertafel (Ziel für Ertrags-Marken).
func panel_center(p: int) -> Vector2:
	return base.player_rect(p).get_center()


## Schild „+N Gut“ neben der Tafel von Spieler p, ruhig und voll lesbar für `read` Sekunden.
## lost = verfallen, durchgestrichen. Mit island und at steht das Schild statt an der Tafel am Hafen dieser Insel (at = Bildpunkt).
## extra = {kurzer Name: [10]}: Zugang, der nicht vom Würfelfeld kommt (Fleiß, Posten), je in eigener Zeile.
func show_gain(p: int, amounts: Array, lost: Array, read: float, island := -1, at := Callable(), extra := {}) -> void:
	var seat := p if island < 0 else 100 * (p + 1) + island
	var s = gains.open(seat, colors[p], range(AGame.GOODS).map(good_icon), base.gain_anchor(p))
	s.follow = at
	for i in amounts.size():
		s.set_count(i, int(amounts[i]))
		s.set_lost(i, int(lost[i]))
	for section in extra:
		for i in amounts.size():
			s.set_section(str(section), i, int(extra[section][i]))
	gains.rest(s, read)
	s.keep_up()


## Immer über Fenstern, Angebot und Bändern; die Zeit ruht in der Pause.
func tick_gains(delta: float, fade: float) -> void:
	if gains.get_index() != get_child_count() - 1:
		gains.move_to_front()
	gains.tick(delta, fade, reduced)


## Kleine Marke „+n Gut“ an einer Bildstelle, die zur Spielertafel fliegt und verblasst. to: anderes Ziel (Hafen),
## INF = Ziel nicht im Bild (dann verblasst sie an Ort und Stelle), (-1, -1) = Spielertafel.
## blocked: vom Sturm verhindert, durchgestrichen und ohne Flug.
func pop(at: Vector2, good: int, amount: int, player: int, delay := 0.0, to := Vector2(-1, -1), blocked := false) -> void:
	var f := GoodFloat.new()
	f.hud = self
	f.blocked = blocked
	f.held = not blocked and to == Vector2(-1, -1)
	f.good = good
	f.amount = amount
	f.color = colors[player]
	f.player = player
	f.size = Vector2(80, 36)
	f.position = at - Vector2(30, 18)
	f.pivot_offset = Vector2(17, 17)
	f.modulate.a = 0.0
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floats.add_child(f)
	base.refresh_held()
	var tw := f.create_tween()
	tw.set_speed_scale(Tempo.rate())
	tw.tween_interval(delay)
	tw.tween_property(f, "modulate:a", 1.0, UITheme.T_FAST)
	var lifted := f.position + Vector2(0, -26)
	tw.tween_property(f, "position", lifted, POP_RISE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if blocked or to != Vector2(-1, -1):
		# Sturm (A-03) oder Hafen (A-05): nicht zur Tafel, die Tafel wartet also auch nicht auf diese Marke.
		if blocked:
			tw.tween_interval(0.7)
			to = Vector2.INF
		var goal: Vector2 = to if to.is_finite() else f.position + Vector2(17, -9)
		tw.tween_property(f, "position", goal - Vector2(17, 17), UITheme.T_SLOW).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(f, "modulate:a", 0.0, UITheme.T_SLOW)
		tw.tween_callback(f.queue_free)
		return
	# Flug zur Münze der Tafel: dieselbe Bahn wie im klassischen Spiel (CoinFlight) – im Bogen, ohne Ruck am Start
	# und ohne hartes Abbremsen, zum Ende weich auf Münzgröße, „+n“ blendet aus. Das Ziel wird jedes Bild neu gefragt;
	# warten dort schon Marken desselben Guts, legt sich diese ein Stück zur Seite (flacher Stapel, nur so weit Platz ist).
	var rank := 0
	for o in _floats.get_children():
		if o is GoodFloat and o != f and o.held and o.player == player and o.good == good:
			rank += 1
	var land_d: float = base.good_px(player, good)
	var land := land_d / FLOAT_D
	var room := base.good_room(player, good) - land_d * CoinFlight.REST_PULSE * 0.5
	var off := CoinFlight.stack_offset(rank, land_d, room) - Vector2(17, 17)
	tw.tween_method(func(k: float):
		var goal: Vector2 = base.good_anchor(player, good) + off
		f.position = CoinFlight.pos(lifted, goal, k)
		f.rotation = CoinFlight.lean(k, lifted, goal) * 0.6
		f.scale = Vector2.ONE * lerpf(1.0 + 0.1 * CoinFlight.height(k), land, smoothstep(0.45, 1.0, k))
		f.label_a = 1.0 - smoothstep(0.25, 0.7, k)
		f.ring_a = 1.0 - smoothstep(0.45, 0.9, k), 0.0, 1.0, POP_FLY)
	# Neben dem Symbol kurz warten (A-19), dann gleitet die Marke deckend in das Symbol der Spalte: auf seine Mitte
	# und seine Größe (pulsiert es noch von der Marke davor, auf genau diese Größe). Ein Bild lang liegt sie
	# deckungsgleich darauf, im nächsten übernimmt das Symbol (es pulsiert, die Zahl springt) und die Marke ist weg –
	# kein Überblenden, kein Doppelbild.
	tw.tween_interval(ABaseHud.Fx.REST_SECONDS - CoinFlight.MERGE_SECONDS)
	tw.tween_method(func(m: float):
		var s := CoinFlight.sink(m)
		var center: Vector2 = base.good_anchor(player, good)
		f.position = (center + off).lerp(center - Vector2(17, 17), s)
		# Nie genau gerade: Sonst rückt Godot die Marke beim Zeichnen auf ganze Einheiten (pixel_xform.gd).
		f.rotation = PixelXform.FREE
		f.scale = Vector2.ONE * lerpf(land, land * base.good_pulse(player, good), s), 0.0, 1.0, CoinFlight.MERGE_SECONDS)
	tw.tween_callback(func(): f.docked = true)


## Güter, die als Marke noch zur Tafel von Spieler i unterwegs sind oder dort warten (die Tafel zählt sie noch nicht).
func _held_of(i: int) -> Array:
	var out := AGame.empty()
	if _floats == null:
		return out
	for f in _floats.get_children():
		if f is GoodFloat and f.held and f.player == i and not f.is_queued_for_deletion():
			out[f.good] += f.amount
	return out


# ---------------------------------------------------------------- Handel

## Ereignisband des Fahrenden Händlers: helles Band wie im klassischen Spiel, mit seinem Gesicht und orangem Rand.
func show_trader(text: String, seconds: float, player: int, trades := -1) -> void:
	_drop_trader()
	_trader_for = [player, trades]
	_trader = PanelContainer.new()
	_trader.name = "HaendlerBand"
	_trader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Lesefläche: Pergament mit Tusche, die Außenlinie im Orange des Händlers.
	var band_box: KtBox = UITheme.kt("perg").duplicate()
	band_box.border_color = TraderSign.ORANGE.darkened(0.2)
	band_box.content_margin_left = 18
	band_box.content_margin_right = 18
	band_box.content_margin_top = 6
	band_box.content_margin_bottom = 6
	_trader.add_theme_stylebox_override("panel", band_box)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_trader.add_child(row)
	row.add_child(TraderSign.face(54.0))
	var l := UITheme.label(text, "body", UITheme.TUSCHE)
	l.add_theme_font_override("font", UITheme.font_bold())
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Breite aus dem echten Bild (schmale Fenster, UI 125 %): sonst ragt das Band über das Protokoll.
	var w := minf(TRADER_W, base._vp_size().x - LEFT_UI - RIGHT_UI - 20.0) if base != null else TRADER_W
	var room := w - 36.0 - 54.0 - 12.0
	var font: Font = l.get_theme_font("font")
	if font != null and font.get_string_size(tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.MIN_FONT).x > room:
		# Passt auch klein nicht in eine Zeile: zweizeilig statt gekürzt.
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = room
		l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	else:
		UITheme.fit_text(l, UITheme.fs(UITheme.FS_SUBHEAD))
	row.add_child(l)
	add_child(_trader)
	_place(_trader, 0.5, 0.0, Rect2((LEFT_UI - RIGHT_UI - w) * 0.5, TOP, w, 0.0))
	var band := _trader
	var tw := band.create_tween()
	tw.set_speed_scale(Tempo.text_rate())
	if not reduced:
		band.modulate.a = 0.0
		tw.tween_property(band, "modulate:a", 1.0, UITheme.T_STD)
	tw.tween_interval(seconds)
	tw.tween_property(band, "modulate:a", 0.0, 0.0 if reduced else UITheme.T_STD)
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
	var style := w.get_theme_stylebox("panel") if w.has_theme_stylebox_override("panel") else UITheme.frame_box(UITheme.BRASS, UITheme.NIGHT, 3, UITheme.R_L, Vector2(16, 12))
	w.add_theme_stylebox_override("panel", style)
	UITheme.studs(w)
	# Wie im klassischen Spiel (Hud._fit_rooms): Ist das Fenster breiter als der Platz rechts neben Spielertafeln,
	# Rohstoffen und Waren (UI 125 %, 960 × 540), wird es als Ganzes verkleinert, statt die Warenspalte zu überdecken.
	var vp := base._vp_size() if base != null else Vector2(1280, 720)
	var box := UITheme.fit_box(w, Vector2(vp.x - LEFT_UI - 8.0 - 12.0, vp.y - 24.0))
	add_child(box)
	move_child(_floats, -1)
	box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = -12
	box.offset_right = -12
	box.offset_top = -12
	box.offset_bottom = -12


func hide_window() -> void:
	if is_instance_valid(_window):
		var box := _window.get_parent()
		if box != null and box.get_parent() == self:
			remove_child(box)
			box.queue_free()
		else:
			_window.queue_free()
	_window = null


## Angebotstafel für einen Menschen (dieselbe wie im klassischen Spiel).
func show_offer(from_pl, to_pl, have: Array, give: Array, want: Array, can_pay: bool, kind: String, by_name := false) -> void:
	hide_offer()
	_offer_layer = ColorRect.new()
	_offer_layer.color = UITheme.SCRIM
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
	v.add_theme_constant_override("separation", UITheme.GAP_L)
	pc.add_child(v)
	v.add_child(UITheme.title_label("Handelsangebot", UITheme.fs(UITheme.FS_HEADING)))
	_offer = OfferCard.new()
	_offer.setup(from_pl, to_pl, have, give, want, can_pay, kind, to_pl.short_name() if by_name else "Du")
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
			tw.tween_property(f, "modulate:a", 1.0, UITheme.T_FAST)
			# Im Bogen wie jede Münze (CoinFlight), am Ziel weich kleiner und blasser statt schlagartig weg.
			var from: Vector2 = f.position
			var to: Vector2 = lane[2] - f.size * 0.5
			tw.tween_method(func(k: float):
				f.position = CoinFlight.pos(from, to, k)
				f.rotation = CoinFlight.lean(k, from, to), 0.0, 1.0, UITheme.T_SLOW + 0.1)
			tw.tween_property(f, "modulate:a", 0.0, UITheme.T_FAST)
			tw.parallel().tween_property(f, "scale", Vector2.ONE * 0.7, UITheme.T_FAST).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(f.queue_free)


# ---------------------------------------------------------------- Anleitung

## Text-Tafel in der Bildmitte (kurze Spielanleitung); lines sind Absätze. Nach Absatz wares_after folgt die
## Bilderzeile der Waren.
func show_help(title: String, lines: Array, kind: String, wares_after := -1) -> void:
	hide_help()
	_help = PanelContainer.new()
	UITheme.menu_panel(_help, UITheme.GOLD, Vector2(28, 20))
	# Große Schrift: größere Tafel, und der Text wird so weit verkleinert, dass alles ins Bild passt.
	var area := Vector2(1060, 620) if UITheme.text_scale <= 1.0 else Vector2(1180, 690)
	_place(_help, 0.5, 0.5, Rect2(-area * 0.5, area))
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_help)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help.add_child(box)
	box.add_child(UITheme.title_label(title, UITheme.FS_HEADING))
	var labels: Array[Label] = []
	for i in lines.size():
		var l := UITheme.label(str(lines[i]), "body")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(area.x - 60.0, 0)
		l.size.x = area.x - 60.0
		box.add_child(l)
		labels.append(l)
		if i == wares_after:
			var row := WareRow.new()
			row.hud = self
			row.player = maxi(0, base.goal_player)
			box.add_child(row)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	box.add_child(KeyHints.make(kind, "A: weiter"))
	_help.custom_minimum_size = Vector2.ZERO
	var fs := UITheme.fs(UITheme.FS_BODY)
	for l in labels:
		l.add_theme_font_size_override("font_size", fs)
	while fs > UITheme.MIN_FONT and _help.get_combined_minimum_size().y > area.y:
		fs -= 1
		for l in labels:
			l.add_theme_font_size_override("font_size", fs)
	_help.custom_minimum_size = area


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
	move_child(c, base.get_index() + 1 if under_toast else _bar.get_index())


func set_info(text: String) -> void:
	_info.text = text


## Tastenhinweis „F1 / Y: Anleitung“ (die Anleitung ist nur ein Hotkey, kein Knopf).
static func help_hint(kind: String) -> String:
	return ("F1" if kind == "keyboard" else "Y") + ": " + TranslationServer.translate("Anleitung")


## Tastenhinweise unten rechts, dieselbe Zeile wie im klassischen Spiel. help: im eigenen Zug mit dem Eintrag
## für die Anleitung.
func set_hints(kind: String, text: String, help := false) -> void:
	if help and text != "":
		text = tr(text) + " · " + help_hint(kind)
	var who: Dictionary = hint_owner.call() if hint_owner.is_valid() else {}
	base.set_hint_owner(str(who.get("people", "")), who.get("color", Color.WHITE))
	base.set_hint_keys(kind, text)
