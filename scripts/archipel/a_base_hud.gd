extends "res://scripts/ui/hud.gd"
## Gemeinsame Bausteine des klassischen HUD im Archipel-Modus (docs/stil.md, „Gemeinsame Bausteine“): dieselbe
## Spielertafel, dieselbe Rohstoffspalte, dasselbe Protokoll, dieselben Bänder und Abdeckbilder – am selben Platz.
## Hier steht nur, was Archipel anders zählt: Monument-Stufen statt Siegpunkten, Schiffe, Seewege, Bauaktionen und
## neben den Rohstoffen eine zweite Spalte für die Waren. _game ist die Brücke a_view_model.gd (Namen, Farben,
## Völker), a der Regelkern.

const AGame = preload("res://scripts/archipel/a_game.gd")
const Fx = preload("res://scripts/view/fx.gd")
const AGoal = preload("res://scripts/archipel/a_goal.gd")
const Purpose = preload("res://scripts/archipel/a_purpose.gd")

## Breite links wie Hud.LEFT_UI, dazu die Spalte der Waren.
const LEFT_UI_ARCHIPEL := LEFT_UI + 2.0 + 47.0 + ResStrip.MARK_W
## Die Leiste mit Bildkacheln (a_action_bar.gd) ist höher als die klassische; darüber ruhen die Würfel.
const BAR_TOP_ARCHIPEL := -146.0
const DICE_REST_ARCHIPEL := Vector2(130.0, 172.0)
## Zieltafel direkt unter dem Protokoll, gleich breit; dort liegt bei jeder Ansicht zu Zugbeginn nur Meer.
const GOAL_TOP := LOG_TOP + LOG_SIZE.y + 10.0
## Sperrfläche für die Karte (board_view.fit_blocks): Protokoll und Zieltafel.
const BLOCK := Rect2(-LOG_SIZE.x - LOG_RIGHT - 6.0, LOG_TOP, LOG_SIZE.x + LOG_RIGHT + 6.0, LOG_SIZE.y + 10.0 + AGoal.SIZE.y + 6.0)

var a: AGame
## Bilder der fünf Waren für die zweite Spalte (setzt a_hud.gd).
var ware_icons: Array = []
var _ware_strips: Array = []
## Nächste Stufe des eigenen Monuments (a_goal.gd) und der Mensch, dem sie gilt (-1 = nur Computer).
var goal: AGoal
var goal_player := -1
## Spieler -> Güter, die schon gutgeschrieben, aber noch auf dem Schiff zu sehen sind: Die Tafel zählt sie erst danach.
var at_sea := {}
## Spieler -> Güter, die als Marke noch zur Tafel fliegen (a_hud.gd): Die Tafel zählt sie erst nach dem Warten.
var held_of := Callable()
## Großes Ereignis-Band wie im klassischen Spiel (dort fx.gd): Sturm, Monument-Stufe.
var _banner: EventRibbon
## Farbband „… ist am Zug“ beim Zugwechsel zu einem Computer (bot_stage.gd, turn_band).
var _turn_band: Control
var _turn_left := 0.0
## Tafel „Seit deinem Zug“ (gemeinsamer Baustein, Fx.BotStage.summary_panel).
var _summary: Control
var _summary_dim: ColorRect
var _summary_head
var _banner_y := 0.3
## Eintrag „Erklärung“ ganz links in der Tastenzeile: hat immer seinen Platz, sichtbar nur, wenn es etwas zu erklären gibt.
var _explain_hint: HBoxContainer


func _ready() -> void:
	super._ready()
	# Hand und Aktionsleiste des klassischen Spiels gibt es hier nicht (eigene Leiste in a_hud.gd).
	_hand_panel.visible = false
	# Die Archipel-Leiste reicht über die ganze Breite bis an die Spielerspalte: kein Anheben für den Finger.
	lift_for_finger = false
	goal = AGoal.new()
	add_child(goal)
	move_child(goal, _log_panel.get_index())
	goal.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	goal.position = Vector2(_vp_size().x - LOG_RIGHT - AGoal.SIZE.x, GOAL_TOP)
	_banner = EventRibbon.new()
	_banner.name = "EventBanner"
	add_child(_banner)
	# Bänder liegen über den Fenstern des Archipel-HUD (die hängen neben, nicht in diesem Knoten).
	for ribbon in [_toast, _cue, _banner]:
		ribbon.z_index = 5
	for ribbon in [_cue, _banner]:
		ribbon.max_w = _gap().size.x - 2.0 * EventRibbon.TAIL
	# Abdeckbild (Siegtafel) über allem, auch über der Leiste des Archipel-HUD.
	_overlay.z_index = 20
	_dice_call.z_index = 4


func _process(delta: float) -> void:
	super._process(delta)
	if _banner.step(delta):
		_place_banner()
	_step_turn(delta)
	_step_summary(delta)


## Großes Band in der oberen Bildmitte: title im Stoff, text auf der Holzleiste; Wappen von player oder symbol im
## Medaillon. Zeiten und Lage wie fx._show_banner.
func banner(title: String, text: String, color: Color, symbol := "", player := -1, hold := Fx.BANNER_HOLD_LONG, y := 0.3) -> void:
	_banner_y = y
	_banner.reduced = reduced_motion()
	_banner.accent = color
	_banner.emblem = Crest.texture(_game.players[player].people_id) if _game != null and player >= 0 and player < _game.players.size() else null
	_banner.emblem_symbol = symbol if _banner.emblem == null else ""
	_banner.small = false
	_banner.title = title
	_banner.text = text
	_banner.play(hold, Fx.BANNER_IN, Fx.BANNER_OUT)
	_place_banner()


func _fill_hint_row(sig: String, base: String, kind := "generic") -> void:
	super._fill_hint_row(sig, base, kind)
	if base == "" or is_instance_valid(_explain_hint):
		return
	_explain_hint = HBoxContainer.new()
	_explain_hint.name = "explain_hint"
	_explain_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_explain_hint.add_theme_constant_override("separation", 6)
	_explain_hint.add_child(ButtonGlyph.make(kind, &"explain", UITheme.KEY_GLYPH))
	_explain_hint.add_child(KeyHints._label("Erklärung", UITheme.FS_BODY, false, true))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(16, 0)
	_explain_hint.add_child(gap)
	_explain_hint.modulate.a = 0.0
	_hint_row.add_child(_explain_hint)
	_hint_row.move_child(_explain_hint, 0)


func show_explain_hint(on: bool) -> void:
	if is_instance_valid(_explain_hint):
		# Touch: kein Tastenbild für die Erklärung; die Karte öffnet sich beim Antippen des Gebäudes.
		_explain_hint.modulate.a = 1.0 if on and not ControllerType.touch else 0.0


func banner_title() -> String:
	return _banner.title if _banner.playing() else ""


## Lücke zwischen Waren-Spalte und Protokoll bzw. Zieltafel: Alle Bänder oben bleiben darin.
func _gap() -> Rect2:
	var left := LEFT_UI_ARCHIPEL + 10.0
	var vp := _vp_size()
	return Rect2(left, 0, vp.x - LOG_RIGHT - LOG_SIZE.x - 10.0 - left, vp.y)


func _place_banner() -> void:
	var vp := _vp_size()
	_banner.place_center(Vector2(_gap().get_center().x, vp.y * _banner_y), vp)


func _cue_room() -> float:
	return _gap().size.x - 2.0 * EventRibbon.TAIL


func _place_cue() -> void:
	_cue.place_center(Vector2(_gap().get_center().x, 30.0 + (UITheme.HEAD_BAND_H if _head != null and _head.visible else 0.0)), _vp_size())


func _active_of(_g) -> int:
	return a.current if a != null and a.phase != AGame.Phase.GAME_OVER else -1


func _tile_sig(game, p) -> Array:
	var pl: Dictionary = a.players[p.index]
	var builds := a.builds_left if p.index == _active_of(game) and a.phase == AGame.Phase.MAIN else -1
	# Platz 4 wie im klassischen Spiel der Siegfortschritt: steigt er, leuchtet die Stern-Plakette auf.
	return [p.people_id, p.color(), p.display_name(), p.index == _active_of(game), int(pl.monument),
		pl.routes.size(), builds, p.index == you]


## Im Archipel ändert die Tafel ohne Neuaufbau nur „am Zug“; alles andere baut sie neu.
func _tile_live_fields() -> Array:
	return []


func _tile_body_update(_tile: Control, _g, _p, _before: Array, _sig: Array) -> bool:
	return true


## Zeile 1: Monument-Stufen (Stern wie die Siegpunkte), Seewege. Zeile 2: freie Bauaktionen, wenn man dran ist.
## Schiffe zählt die Tafel nicht extra: Jeder Seeweg hat genau ein Schiff (AGame.ship_count), es wäre dieselbe Zahl.
func _tile_body(tile: Control, _g, p) -> void:
	var pl: Dictionary = a.players[p.index]
	var row := HBoxContainer.new()
	row.position = Vector2(72, 27)
	row.add_theme_constant_override("separation", 5)
	var stages := _plaque("stern", "%d/%d" % [int(pl.monument), a.monument_stages(p.index)], 22, true)
	stages.name = "VpPlaque"
	row.add_child(stages)
	row.add_child(_plaque("seeweg", str(pl.routes.size()), 16))
	tile.add_child(row)
	if p.index == _active_of(_g) and a.phase == AGame.Phase.MAIN:
		var marks := HBoxContainer.new()
		marks.position = Vector2(72, 60)
		marks.add_child(_plaque("hammer", str(a.builds_left), 16, false, UITheme.GOLD if a.builds_left > 0 else UITheme.BRASS_DARK))
		tile.add_child(marks)


## Meldungen stehen über dem Schild der Archipel-Leiste (a_action_bar.gd, PLATE), nicht darauf.
func _place_toast() -> void:
	var vp := _vp_size()
	_toast.place_center(Vector2(vp.x * 0.5, vp.y + BAR_TOP_ARCHIPEL - 70.0), vp)


## Zugwechsel zu einem Computer: kurzes Farbband quer übers Bild, wie im klassischen Spiel.
func show_turn(p: int, secs: float) -> void:
	hide_turn()
	if _game == null or p < 0 or p >= _game.players.size():
		return
	_turn_band = Fx.BotStage.turn_band(_game, p, _game.players[p].display_name())
	_turn_band.z_index = 5
	_turn_band.modulate.a = 0.0
	add_child(_turn_band)
	# Hier ein Schild in der Lücke statt eines Streifens über das ganze Bild; lange Namen werden kleiner.
	var box: StyleBox = _turn_band.get_theme_stylebox("panel")
	box.set_border_width_all(3)
	box.set_corner_radius_all(UITheme.R_M)
	var l: Label = _turn_band.find_children("*", "Label", true, false)[0]
	var room := _gap().size.x - 110.0
	if l.get_combined_minimum_size().x > room:
		l.custom_minimum_size.x = room
		var px := l.get_theme_font_size("font_size")
		var font := l.get_theme_font("font")
		var shown := l.atr(l.text).to_upper() if l.uppercase else l.atr(l.text)
		if font != null and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.MIN_FONT).x > room:
			# Passt nicht einmal in der kleinsten Schrift (Englisch, Schrift 130 %): zwei Zeilen statt „…“.
			l.add_theme_font_size_override("font_size", maxi(UITheme.MIN_FONT, roundi(px * 0.8)))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		else:
			UITheme.fit_text(l, px, UITheme.MIN_FONT)
	_turn_left = maxf(secs, 0.3)
	_place_turn()


func hide_turn() -> void:
	if is_instance_valid(_turn_band):
		_turn_band.queue_free()
	_turn_band = null


## Text des Farbbands (für Tests), leer ohne Band.
func turn_text() -> String:
	if not is_instance_valid(_turn_band):
		return ""
	var parts: Array[String] = []
	for l in _turn_band.find_children("*", "Label", true, false):
		parts.append((l as Label).text)
	return " ".join(parts)


func _place_turn() -> void:
	var gap := _gap()
	var h := _turn_band.get_combined_minimum_size().y
	_turn_band.size = Vector2(gap.size.x, h)
	_turn_band.position = Vector2(gap.position.x, gap.size.y * 0.3 - h * 0.5)


## Tafel „Seit deinem Zug“ wie im klassischen Spiel. data: ARecap.board(); icons: (Gut) -> Texture2D.
func show_summary(data: Dictionary, kind: String, icons: Callable) -> void:
	hide_summary()
	var short := func(p: int) -> String: return str(_game.players[p].display_name()).trim_prefix("Computer – ")
	var made: Dictionary = Fx.BotStage.summary_panel(_game, data, short, kind, reduced_motion(), icons)
	_summary_dim = made.dim
	_summary_head = made.head
	_summary = made.panel
	_summary_dim.z_index = 18
	_summary.z_index = 19
	add_child(_summary_dim)
	add_child(_summary)
	made.fill.call()
	_step_summary(0.0)


func hide_summary() -> void:
	for c in [_summary, _summary_dim]:
		if is_instance_valid(c):
			c.queue_free()
	_summary = null
	_summary_dim = null
	_summary_head = null


func summary_open() -> bool:
	return is_instance_valid(_summary)


## Text der Tafel (für Tests), leer ohne Tafel.
func summary_text() -> String:
	if not is_instance_valid(_summary):
		return ""
	var parts: Array[String] = []
	for l in _summary.find_children("*", "Label", true, false):
		parts.append((l as Label).text)
	return " | ".join(parts)


## Mittig über der Karte, rechts neben den Spielertafeln; als Ganzes verkleinert, bis sie ins Bild passt.
func _step_summary(delta: float) -> void:
	if not is_instance_valid(_summary):
		return
	_summary_head.step(delta * 1.6)
	var v := _vp_size()
	var left := float(LEFT_UI_ARCHIPEL)
	var sz := _summary.get_combined_minimum_size()
	var k := minf(1.0, minf((v.x - left - 24.0) / sz.x, (v.y - 24.0) / sz.y))
	_summary.size = sz
	_summary.scale = Vector2.ONE * k
	var at := Vector2(left + (v.x - left) * 0.5, v.y * 0.48) - sz * k * 0.5
	_summary.position = at.clamp(Vector2(12, 12), (v - sz * k - Vector2(12, 12)).max(Vector2(12, 12))).round()
	# Nicht halb über der Zieltafel: Passt die Tafel darunter, rückt sie unter deren Unterkante.
	if goal.visible and Rect2(_summary.position, sz * k).intersects(Rect2(goal.position, goal.size)):
		var top := goal.position.y + goal.size.y + 8.0
		if top + sz.y * k <= v.y - 12.0:
			_summary.position.y = roundf(top)


func _step_turn(delta: float) -> void:
	if not is_instance_valid(_turn_band):
		return
	_turn_left -= delta
	if _turn_left > 0.0:
		_turn_band.modulate.a = minf(1.0, _turn_band.modulate.a + delta * 8.0)
		_place_turn()
	else:
		_turn_band.modulate.a -= delta * 6.0
		if _turn_band.modulate.a <= 0.0:
			hide_turn()


## Siegtafel des klassischen Spiels (victory_board.gd) im Abdeckbild: Porträt, Überschrift, Tabelle, Würfel-Statistik
## und die Knöpfe nebeneinander. Spalten: Dörfer, Schiffe, Seewege, Monument-Stufen. winner < 0: Unentschieden.
## stats = {rolls, gained}; choices = Knopf-Kennungen; unlocked = neue Erfolge. Liefert die Tafel (handle/hover/chosen).
func show_victory_archipel(winner: int, humans: Array, stats: Dictionary, choices: Array, unlocked: Array = []) -> Control:
	var lost := winner >= 0 and not humans.is_empty() and not winner in humans
	var sub := ""
	if winner < 0:
		show_overlay("Unentschieden", "", "", Color.WHITE, "", false)
	else:
		var w = _game.players[winner]
		var won := "%s gewinnt!" % w.display_name()
		show_overlay("Niederlage" if lost else won, "", "", w.color(), w.people_id, false)
		_overlay_medallion.custom_minimum_size = Vector2(72, 72)
		sub = won if lost else ""
		if lost:
			_overlay_title.add_theme_color_override("font_color", UITheme.PARCHMENT)
	UITheme.fit_line(_overlay_title)
	var board = VictoryBoard.new()
	board.columns = ["Dörfer", "Seewege", "Monument"]
	board.keys = ["villages", "routes", "total"]
	board.setup(_game, winner, func(p: int) -> Dictionary:
		return {"villages": a.village.count(p), "routes": a.players[p].routes.size(), "total": int(a.players[p].monument)},
		stats, {"humans": humans, "choices": choices, "subtitle": sub, "unlocked": unlocked})
	_overlay_extra.add_child(board)
	return board


## Rohstoffe 0–4 aus dem Lager (im Archipel immer offen).
func shown_res(i: int) -> Array:
	return _seen_stock(i).slice(0, AGame.RAW) if a != null and i >= 0 and i < a.players.size() else Res.empty()


func _seen_stock(i: int) -> Array:
	var away: Array = at_sea.get(i, AGame.empty())
	var flying: Array = held_of.call(i) if held_of.is_valid() else AGame.empty()
	return range(AGame.GOODS).map(func(g): return maxi(0, int(a.players[i].stock[g]) - int(away[g]) - int(flying[g])))


func _update_card_counts() -> void:
	pass


## Zweite Spalte rechts neben den Rohstoffen: die Ware steht in der Zeile ihres Rohstoffs.
func _update_res_strips(game) -> void:
	super._update_res_strips(game)
	_update_goal()
	while _ware_strips.size() < _res_strips.size():
		var strip = ResStrip.new()
		strip.name = "Waren%d" % _ware_strips.size()
		strip.icons = ware_icons
		strip.size = ResStrip.SIZE + Vector2(ResStrip.MARK_W, 0)
		strip.custom_minimum_size = strip.size
		_players_row.add_sibling(strip)
		_ware_strips.append(strip)
	for i in _ware_strips.size():
		_ware_strips[i].position = _res_strips[i].position + Vector2(ResStrip.SIZE.x + WARE_GAP, 0)
		_ware_strips[i].set_counts(_seen_stock(i).slice(AGame.RAW, AGame.GOODS))
		_ware_strips[i].marks = Purpose.marks(a, i) if i == goal_player else []


## Das Ziel gehört dem Menschen am Zug; in fremden Zügen bleibt das des letzten Menschen stehen.
func _update_goal() -> void:
	var human := func(p: int) -> bool: return not _game.players[p].is_computer()
	if human.call(a.current):
		goal_player = a.current
	elif goal_player < 0:
		# Vor dem ersten eigenen Zug: der Mensch, der als Nächster drankommt.
		for k in a.players.size():
			var p := (a.current + k) % a.players.size()
			if goal_player < 0 and human.call(p):
				goal_player = p
	goal.show_goal(a, goal_player)


## Abstand der Warenspalte zur Rohstoffspalte.
const WARE_GAP := 2.0


## Freier Platz (Bildpunkte) links neben der Münze des Guts good bei Spieler i: so weit darf der Stapel wartender
## Marken dorthin rücken (Rand der Spalte und Abstand zur Nachbarspalte).
func good_room(i: int, good: int) -> float:
	if good < AGame.RAW:
		return res_room(i, good)
	return ResStrip.PAD.x + WARE_GAP


## Bildpunkt des Guts (0–4 Rohstoffe, 5–9 Waren) in den Spalten von Spieler i: Ziel für Ertrag und Handel.
func good_anchor(i: int, good: int) -> Vector2:
	if good < AGame.RAW or i < 0 or i >= _ware_strips.size():
		return res_anchor(i, clampi(good, 0, AGame.RAW - 1))
	var strip: Control = _ware_strips[i]
	return PixelXform.drawn(strip) * strip.coin_center(good - AGame.RAW)


## Durchmesser des Symbols des Guts good in den Spalten von Spieler i: so groß geht eine Ertragsmarke darin auf.
func good_px(i: int, good: int) -> float:
	if good < AGame.RAW or i < 0 or i >= _ware_strips.size():
		return ResStrip.COIN
	return _ware_strips[i].coin_px()


## Größenfaktor, mit dem das Symbol des Guts good bei Spieler i gerade gezeichnet wird (Puls nach einer angekommenen
## Marke, sonst 1): Die nächste Marke gleitet in genau dieser Größe hinein.
func good_pulse(i: int, good: int) -> float:
	if good < AGame.RAW or i < 0 or i >= _ware_strips.size():
		return res_pulse(i, clampi(good, 0, AGame.RAW - 1))
	return _ware_strips[i].pulse_scale(good - AGame.RAW)


## Bezugspunkt der Ertragsschilder von Spieler i: rechts neben der Spalte seiner Waren.
func gain_anchor(i: int) -> Vector2:
	var strip: Control = _ware_strips[i]
	return strip.position + Vector2(strip.size.x + 8.0, ResStrip.SIZE.y * 0.5)


## Abstand der Spielerspalte zur Leiste darunter (über der Leiste liegen noch Werkbank-Marken).
const HEAD_FIT_GAP := 16.0


## Kopfband wie in der klassischen Partie: Zug, wer am Zug ist, rechts das Ziel in Monumentstufen. Es steht nur,
## wenn die Spielerspalte darunter noch über die Leiste passt (UI 125 % mit vier Spielern: kein Band, Spalte wie bisher).
func _update_head(_g) -> void:
	if _head == null or a == null or _game == null:
		return
	var n: int = _game.players.size()
	var fits: bool = COLUMN_POS_HEAD.y + n * TILE.y + (n - 1) * TILE_GAP <= _vp_size().y + BAR_TOP_ARCHIPEL - HEAD_FIT_GAP
	if _head.visible != fits:
		_head.visible = fits
		_head_sig = []
		_players_row.position = COLUMN_POS_HEAD if fits else COLUMN_POS
		_place_cue()
	if not fits:
		return
	var act := _active_of(null)
	var p = _game.players[act] if act >= 0 and act < _game.players.size() else null
	var stages := a.monument_stages(act) if act >= 0 else a.monument_stages(0)
	_set_head(maxi(1, int(a.turn)), act, p, tr("Ziel: %d Monumentstufen") % stages)
