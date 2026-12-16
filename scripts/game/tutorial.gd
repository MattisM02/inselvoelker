extends Node
## Kurzes interaktives Tutorial: eine geführte erste Runde für einen Spieler (Waldläufer)
## auf einem echten Brett mit echter Spiellogik. Schritte: Würfeln, Ertrag, Bauen, Handeln,
## Sturm, Volksfähigkeit, Zug beenden. Jeder Controller darf bedienen.
## Die Mitspieler sind nur Kulisse (Gebäude aus dem Aufbau), sie spielen nicht.

signal finished

const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const MenuList = preload("res://scripts/ui/menu_list.gd")
const PauseMenu = preload("res://scripts/ui/pause_menu.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const BoardNav = preload("res://scripts/game/board_nav.gd")

const P := Game.Phase
const PEOPLES: Array = ["waldlaeufer", "handelsliga", "bergvolk"]
const ME := 0
const DEFAULT_SEED := 20261215
## Reihenfolge der Schritte (für Fortschrittsanzeige und Tests).
const STEPS: Array[String] = ["intro", "roll", "yield", "build", "trade", "storm", "steal", "ability", "end", "done"]
const PIPS := {2: 1, 3: 2, 4: 3, 5: 4, 6: 5, 8: 5, 9: 4, 10: 3, 11: 2, 12: 1}

var game
var view
var hud
var step := ""
## Controller-Typ des zuletzt benutzten Geräts: Hinweise in seiner Beschriftung (jeder darf bedienen).
var kind := "generic"
var _canvas: CanvasLayer
var _widget: Control
var _board_kind := ""
var _board_ids: Array = []
var _board_sel := -1
var _nav = BoardNav.new()
var _board_pick: Callable
var _pause_layer: CanvasLayer
var pause_menu: Control
var _gain_text := ""
## Warten die Würfel auf A oder fliegen sie: was nach dem Wurf geschieht (sonst ungültig).
var _rolling: Callable
## Festgelegte Summe des anstehenden Wurfs (Tutorial-Drehbuch).
var _roll_forced := 0
var _throwing := false
var _landed := false


func start(seed_value := DEFAULT_SEED) -> void:
	var cfg: Dictionary = Game.load_config("res://data/balance.json", "standard")
	if cfg.is_empty():
		push_error("Tutorial nicht gestartet: Konfiguration fehlerhaft")
		finished.emit.call_deferred()
		return
	game = Game.new()
	game.event.connect(_on_event)
	Audio.attach(game)
	game.setup(cfg, PEOPLES, seed_value, ME)
	_auto_setup()
	view = BoardView.new()
	# Im Tutorial stehen links lange Erklärungen und rechts immer ein Menü.
	view.fit_margins = Hud.BOARD_MARGINS_TUTORIAL
	view.dice_rest = Hud.DICE_REST_TUTORIAL
	add_child(view)
	view.build(game)
	view.dice_hit.connect(Audio.play_dice_hit)
	Audio.quiet_accept = _accept_throws_dice
	view.dice_landed.connect(_on_dice_landed)
	_canvas = CanvasLayer.new()
	add_child(_canvas)
	hud = Hud.new()
	hud.theme = UiTheme.make_theme()
	# Tutorial: lange Erklärtexte links unter den Spielern, Menüs rechts (dort ist Platz).
	hud.prompt_in_column = true
	hud.dialogs_right = true
	_canvas.add_child(hud)
	InputRouter.pressed.connect(_on_pressed)
	InputRouter.pointer_moved.connect(_on_pointer)
	InputRouter.wheel.connect(_on_wheel)
	InputRouter.pointer_drag.connect(_on_drag)
	InputRouter.camera_home.connect(_on_camera_home)
	_goto("intro")


func _exit_tree() -> void:
	if Audio.quiet_accept == _accept_throws_dice:
		Audio.quiet_accept = Callable()
	if InputRouter.pressed.is_connected(_on_pressed):
		InputRouter.pressed.disconnect(_on_pressed)
		InputRouter.pointer_moved.disconnect(_on_pointer)
		InputRouter.wheel.disconnect(_on_wheel)
		InputRouter.pointer_drag.disconnect(_on_drag)
		InputRouter.camera_home.disconnect(_on_camera_home)


# --- Aufbau ----------------------------------------------------------------------

## Setzt die Startsiedlungen und -straßen aller Völker automatisch (bester Platz nach Ertrag).
func _auto_setup() -> void:
	var guard := 0
	while game.is_setup() and guard < 100:
		guard += 1
		if game.phase == P.SETUP_SETTLEMENT:
			var best := -1
			var best_s := -1
			for v in game.valid_settlement_spots(game.active):
				var s := _spot_value(v)
				if s > best_s:
					best_s = s
					best = v
			game.place_setup_settlement(best)
		else:
			game.place_setup_road(game.valid_road_spots(game.active)[0])


func _spot_value(v: int) -> int:
	var s := 0
	var kinds := {}
	for hi in game.board.vertices[v].hexes:
		var h = game.board.hexes[hi]
		if h.land and Res.TERRAIN_RES.has(h.terrain):
			s += PIPS.get(int(h.number), 0) * 10
			kinds[h.terrain] = true
	return s + kinds.size()


## Gibt dem Spieler Rohstoffe aus der Bank, bis er mindestens need hat.
func _top_up(p: int, need: Array) -> void:
	for r in Res.COUNT:
		var missing: int = need[r] - game.players[p].res[r]
		if missing > 0:
			game._take_from_bank(p, r, missing)


## Legt überzählige Karten zurück in die Bank, damit bei der 7 niemand abwerfen muss.
func _trim_hands() -> void:
	for pl in game.players:
		var limit: int = game.discard_limit(pl.index)
		while pl.card_count() > limit:
			for r in Res.COUNT:
				if pl.res[r] > 0 and pl.card_count() > limit:
					pl.res[r] -= 1
					game.bank[r] += 1


## Eine Zahl, die dem Spieler sicher etwas bringt (Feld an eigener Siedlung, nicht unter dem Sturm).
func _good_number() -> int:
	var best := 8
	var best_pips := -1
	for v in game.buildings:
		if game.buildings[v].player != ME:
			continue
		for hi in game.board.vertices[v].hexes:
			var h = game.board.hexes[hi]
			if not h.land or not Res.TERRAIN_RES.has(h.terrain) or hi == game.storm_hex:
				continue
			var pip: int = PIPS.get(int(h.number), 0)
			if pip > best_pips:
				best_pips = pip
				best = int(h.number)
	return best


# --- Schritte -------------------------------------------------------------------

func progress_text() -> String:
	var i := STEPS.find(step)
	return "Tutorial %d/%d" % [i + 1, STEPS.size()]


func _goto(id: String) -> void:
	step = id
	_clear()
	var me = game.players[ME]
	match id:
		"intro":
			_say("Willkommen bei Inselvölker! Du spielst die %s (Farbe Orange). Ziel: als Erster %d Siegpunkte. Deine zwei Siedlungen mit Straßen stehen schon – je 1 Siegpunkt. Im echten Spiel wird vorher um die Reihenfolge gewürfelt: Wer am höchsten würfelt, setzt zuerst und beginnt." % [me.display_name(), int(game.cfg.get("win_points", 10))])
			_menu([{"id": "next", "text": "Los geht's"}], func(_id): _goto("roll"))
		"roll":
			_say("Jeder Zug beginnt mit dem Würfeln: Die Würfel schweben in der Mitte – drücke A. Im Spiel kannst du auch deinen Controller schütteln, wenn er einen Bewegungssensor hat. Alle Felder mit der gewürfelten Zahl liefern Rohstoffe an die Gebäude an ihren Ecken.")
			_auto_roll(_good_number(), func():
				var before: Array = me.res.duplicate()
				game.roll(_good_number())
				var gained := Res.empty()
				for r in Res.COUNT:
					gained[r] = me.res[r] - before[r]
				_gain_text = Res.describe(gained)
				_goto("yield"))
		"yield":
			# Die Erklärung aus dem Würfelschritt bleibt hier stehen.
			_say("Jeder Zug beginnt mit dem Würfeln. Gewürfelt: %d – alle Felder mit dieser Zahl liefern Rohstoffe an die Gebäude an ihren Ecken. Ertrag für dich: %s. Deine Karten siehst du unten links – im echten Spiel nur du, wenn du am Zug bist. Siedlung = 1 Karte, Stadt = 2 Karten." % [game.last_roll[0] + game.last_roll[1], _gain_text])
			_menu([{"id": "next", "text": "Weiter"}], func(_id): _goto("build"))
		"build":
			var cost: Array = game.cost_of(ME, "road")
			_top_up(ME, cost)
			_say("Bauen: Eine Straße kostet %s – die Karten dafür hast du jetzt. Wähle mit Stick/Kreuz eine leuchtende Kante und drücke A. Straßen führen zu neuen Siedlungsplätzen." % Res.describe(cost))
			_pick("edge", game.valid_road_spots(ME), func(e):
				if _ok(game.build_road(e)):
					_goto("trade"))
		"trade":
			var rate: int = game.trade_rate(ME, Res.WOOL)
			var give := Res.empty()
			give[Res.WOOL] = rate
			_top_up(ME, give)
			_say("Handeln: Fehlt dir ein Rohstoff, tausche mit der Bank %d:1 – Häfen sind günstiger. Mit Mitspielern handelst du über „Mit Spieler handeln“; sie nehmen mit ihrem eigenen Controller an." % rate)
			_menu([{"id": "bank", "text": "%d Wolle gegen 1 Getreide tauschen" % rate}], func(_id):
				if _ok(game.bank_trade(Res.WOOL, Res.GRAIN)):
					_goto("storm"))
		"storm":
			# Kulisse: Mitspieler halten ein paar Karten, niemand muss abwerfen.
			for o in game.players:
				if o.index != ME and o.card_count() == 0:
					game._take_from_bank(o.index, Res.WOOD, 1)
			_trim_hands()
			game.phase = P.ROLL
			_say("Die 7: Niemand erhält etwas. Wer mehr als 7 Karten hat, wirft die Hälfte ab. Dann versetzt du den Sturm – sein Feld liefert nichts. Im nächsten Zug fällt eine 7 – würfle wie eben.")
			_menu([{"id": "seven", "text": "Weiter – nächster Zug"}], func(_id): _auto_roll(7, func():
				game.roll(7)
				_trim_after_seven()
				_say("Versetze den Sturm auf ein Feld deiner Mitspieler (Stick/Kreuz, dann A). Als Waldläufer liefert dir ein Feld mit Sturm trotzdem 1 Karte pro Gebäude.")
				_pick("hex", _storm_targets(), func(h):
					if _ok(game.move_storm(h)):
						_goto("steal"))))
		"steal":
			if game.phase != P.STEAL:
				_say("Danach ziehst du 1 zufällige Karte von einem Spieler mit Gebäude an diesem Feld – gab es nur einen, wurde schon automatisch gezogen. Alle sehen, welche Karte es war – die Rohstoffe liegen offen.")
				_menu([{"id": "next", "text": "Weiter"}], func(_id): _goto("ability"))
				_refresh()
				return
			_say("Danach ziehst du 1 zufällige Karte von einem Spieler mit Gebäude an diesem Feld. Alle sehen, welche Karte es war – die Rohstoffe liegen offen.")
			var items: Array = []
			for v in game.steal_candidates:
				items.append({"id": v, "text": "Von %s ziehen (%s)" % [game.players[v].display_name(), UiTheme.cards(game.players[v].card_count())]})
			_menu(items, func(v):
				if _ok(game.steal(v)):
					_goto("ability"))
		"ability":
			var ab: Dictionary = me.ability()
			me.ability_charge = game.ability_cooldown(ME)
			_say("Volksfähigkeit: %s – %s. Sie lädt sich in deinen Zügen auf (alle %d Züge) und ist jetzt bereit." % [ab.get("name", ""), ab.get("text", ""), game.ability_cooldown(ME)])
			if game.ability_block_reason(ME) != "":
				_menu([{"id": "next", "text": "Weiter"}], func(_id): _goto("end"))
				return
			_menu([{"id": "ability", "text": "Fähigkeit: %s" % ab.get("name", "")}], func(_id):
				if _ok(game.use_ability()):
					if game.phase == P.ROAD_BUILDING:
						_say("Pfadfinder: Setze deine Gratis-Straße (Stick/Kreuz, dann A).")
						_pick("edge", game.valid_road_spots(ME), func(e):
							if _ok(game.build_free_road(e)):
								_goto("end"))
					else:
						_goto("end"))
		"end":
			_say("Mehr geht in einem Zug: Siedlungen und Städte bauen, Entwicklungskarten kaufen und ausspielen. Zum Schluss beendest du deinen Zug – dann verdeckt ein Zwischenbildschirm deine Karten für den nächsten Spieler.")
			_menu([{"id": "end", "text": "Zug beenden"}], func(_id):
				game.end_turn()
				_goto("done"))
		"done":
			_say("Geschafft! Du kennst jetzt eine ganze Runde. Im Spiel öffnet + das Pausemenü, dort stehen unter „Regeln kurz“ alle Regeln. Viel Spaß auf der Insel!")
			_menu([{"id": "menu", "text": "Zum Hauptmenü"}], func(_id): finished.emit())
	_refresh()


## Zugbeginn wie im Spiel: die Würfel schweben in der Mitte, A wirft sie (jeder Controller darf), die
## Augen stehen fest (forced = Summe); nach der Landung würfelt die Spiellogik und es geht weiter.
func _auto_roll(forced: int, then: Callable) -> void:
	_clear()
	_rolling = then
	_roll_forced = forced
	_throwing = false
	_landed = false
	view.await_dice()
	hud.show_dice_call("Leertaste / Enter: Würfeln" if kind == "keyboard" else ControllerType.hint_text(kind, "A: Würfeln"), view.dice_call_pos)
	hud.set_hint(ControllerType.hint_text(kind, "A: Würfeln · +: Pause"))


func _throw_now() -> void:
	if not _rolling.is_valid() or _throwing:
		return
	_throwing = true
	hud.hide_dice_call()
	hud.set_hint("")
	var dd: Array = game.draw_dice(_roll_forced)
	view.throw_dice(dd[0], dd[1])
	Audio.play_dice_shake()


## Wirft A gerade die Würfel? Dann kein Bestätigungston (siehe Audio.quiet_accept).
func _accept_throws_dice() -> bool:
	return _rolling.is_valid() and not is_paused()


func _on_dice_landed() -> void:
	if not _throwing:
		return
	_landed = true
	if not is_paused():
		_roll_now()


func _roll_now() -> void:
	if not _rolling.is_valid():
		return
	var then := _rolling
	_rolling = Callable()
	_throwing = false
	_landed = false
	then.call()


## Sturmziele: Felder mit fremden Gebäuden bevorzugt (damit es etwas zu ziehen gibt).
func _storm_targets() -> Array:
	var with_others: Array = []
	for hi in game.valid_storm_hexes():
		for v in game.board.hexes[hi].vertices:
			if v >= 0 and game.buildings.has(v) and game.buildings[v].player != ME and game.players[game.buildings[v].player].card_count() > 0:
				with_others.append(hi)
				break
	return with_others if not with_others.is_empty() else game.valid_storm_hexes()


## Sicherheitsnetz: Sollte doch jemand abwerfen müssen, erledigt das die Kulisse.
func _trim_after_seven() -> void:
	var guard := 0
	while game.phase == P.DISCARD and guard < 10:
		guard += 1
		var p: int = game.discarding_player()
		var need: int = game.discard_needed[p]
		var out := Res.empty()
		for r in Res.COUNT:
			var take: int = mini(need - Res.total(out), game.players[p].res[r])
			out[r] = take
		game.discard(p, out)


func _ok(r: Dictionary) -> bool:
	if not r.ok:
		hud.toast(r.err)
	return r.ok


func _say(text: String) -> void:
	hud.set_prompt("%s\n\n%s" % [progress_text(), ControllerType.hint_text(kind, text)])


func _clear() -> void:
	_widget = null
	hud.set_action(null)
	hud.hide_dice_call()
	view.set_targets("", [], Color.WHITE)
	_board_kind = ""
	_board_ids = []
	_board_sel = -1


func _menu(items: Array, on_pick: Callable) -> void:
	var m = MenuList.new()
	m.setup("", items, false)
	m.confirmed.connect(on_pick)
	_widget = m
	hud.set_action(m)
	hud.set_hint(ControllerType.hint_text(kind, "Hoch/Runter: wählen · A: bestätigen · +: Pause"))


func _pick(kind: String, ids: Array, on_pick: Callable) -> void:
	_widget = null
	hud.set_action(null)
	_board_kind = kind
	_board_ids = ids
	_board_pick = on_pick
	view.set_targets(kind, ids, game.players[ME].color())
	_board_sel = view.step_selection(kind, ids, -1, Vector2.ZERO) if not ids.is_empty() else -1
	view.set_selected(_board_sel)
	hud.set_hint(ControllerType.hint_text(kind, "Stick/Kreuz: Platz wählen · X: nächster Platz · A: setzen · +: Pause"))


func _refresh() -> void:
	view.sync(game)
	hud.update_players(game)
	hud.show_hand(game, ME)


# --- Pause ------------------------------------------------------------------------

func is_paused() -> bool:
	return pause_menu != null


func open_pause() -> void:
	if is_paused():
		return
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 10
	add_child(_pause_layer)
	pause_menu = PauseMenu.new()
	pause_menu.cfg = game.cfg
	pause_menu.owner_name = "Tutorial"
	pause_menu.quit_question = "Tutorial verlassen und zum Hauptmenü?"
	_pause_layer.add_child(pause_menu)
	pause_menu.resumed.connect(close_pause)
	pause_menu.quit_confirmed.connect(func():
		close_pause()
		finished.emit())


func close_pause() -> void:
	if is_instance_valid(_pause_layer):
		_pause_layer.queue_free()
	_pause_layer = null
	pause_menu = null
	# Landeten die Würfel während der Pause, jetzt weitermachen.
	if _rolling.is_valid() and _landed:
		_roll_now()


# --- Eingaben ---------------------------------------------------------------------

func _on_pressed(device: int, cmd: StringName) -> void:
	if game == null:
		return
	kind = InputRouter.device_kind(device)
	if is_paused():
		pause_menu.handle(cmd)
		return
	if cmd == &"start":
		open_pause()
		return
	if _rolling.is_valid():
		if cmd == &"accept":
			_throw_now()
		return
	if _board_kind != "":
		if BoardNav.is_dir(cmd):
			_board_sel = _nav.step(view, _board_kind, _board_ids, _board_sel, device, InputRouter.nav_vector(device, cmd))
			view.set_selected(_board_sel)
		elif cmd == &"x":
			_board_sel = view.cycle_selection(_board_kind, _board_ids, _board_sel)
			view.set_selected(_board_sel)
		elif cmd == &"accept" and _board_sel >= 0:
			_board_pick.call(_board_sel)
		return
	if is_instance_valid(_widget) and _widget.has_method("handle"):
		_widget.handle(cmd)


## Maus: wie im Spiel markieren und per Klick bestätigen (im Tutorial darf jedes Gerät bedienen).
func _on_pointer(pos: Vector2) -> void:
	if game == null:
		return
	if is_paused():
		_claim(pause_menu.hover(pos))
		return
	if _rolling.is_valid():
		InputRouter.claim_pointer()
		return
	if _board_kind != "":
		var id: int = view.target_at(pos)
		if id >= 0:
			if id != _board_sel:
				_board_sel = id
				view.set_selected(id, false)
			InputRouter.claim_pointer()
		return
	if is_instance_valid(_widget) and _widget.has_method("hover"):
		_claim_widget(_widget, pos)


func _claim(cmd: StringName) -> void:
	if cmd != &"":
		InputRouter.claim_pointer(cmd)


## Maus über einem Widget: Linksklick-Befehl aus hover(), Rechtsklick-Befehl aus hover_alt() (falls vorhanden).
func _claim_widget(w: Control, pos: Vector2) -> void:
	var cmd: StringName = w.hover(pos)
	var alt: StringName = w.hover_alt(pos) if w.has_method("hover_alt") else &""
	if cmd != &"" or alt != &"":
		InputRouter.claim_pointer(cmd, alt)


## Kamera per Maus wie im Spiel: Rad zoomt zum Zeiger, Ziehen verschiebt bzw. dreht, Pos1/Doppelklick
## mittlere Taste = Gesamtansicht.
func _on_wheel(step: int, pos: Vector2) -> void:
	if view != null and not is_paused():
		view.zoom_at(pos, -BoardView.ZOOM_STEP * step)


func _on_drag(button: int, rel: Vector2, pos: Vector2) -> void:
	if view == null or is_paused():
		return
	if button == MOUSE_BUTTON_RIGHT:
		view.rotate_by(-rel.x * BoardView.YAW_PER_PX)
	else:
		view.pan_screen(pos - rel, pos)


func _on_camera_home() -> void:
	if view != null and not is_paused():
		view.reset_view()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_HOME and view != null and not is_paused():
		view.reset_view()
		get_viewport().set_input_as_handled()


func _on_event(kind: String, d: Dictionary) -> void:
	if hud == null:
		return
	var text := ""
	match kind:
		"rolled":
			text = "Würfel: %d + %d = %d" % [d.dice[0], d.dice[1], d.sum]
			if view:
				view.set_dice(d.dice[0], d.dice[1])
			if hud:
				hud.show_roll(int(d.sum), view.dice_screen_pos if view else Callable())
		"built":
			text = "%s baut %s." % [game.players[d.player].display_name(), {"road": "eine Straße", "settlement": "eine Siedlung", "city": "eine Stadt"}[d.kind]]
		"bank_trade":
			text = "Tausch: %d %s gegen 1 %s." % [d.rate, Res.NAMES[d.give], Res.NAMES[d.get]]
		"storm":
			text = "Der Sturm zieht weiter."
		"stolen":
			var cards: Array = d.get("cards", [])
			text = ("1 %s gestohlen." % Res.NAMES[int(cards[0])]) if not cards.is_empty() else "1 Karte gestohlen."
		"ability":
			text = "%s nutzt %s." % [game.players[d.player].display_name(), game.players[d.player].ability().get("name", "")]
	if text != "":
		hud.add_log(text)
