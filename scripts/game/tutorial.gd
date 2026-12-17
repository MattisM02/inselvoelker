extends Node
## Kurzes interaktives Tutorial: eine geführte erste Runde für einen Spieler (Waldläufer)
## auf einem echten Brett mit echter Spiellogik. Schritte: Würfeln, Ertrag, Bauen, Handeln,
## Sturm, Volksfähigkeit, Zug beenden. Jeder Controller darf bedienen.
## Die Mitspieler sind nur Kulisse (Gebäude aus dem Aufbau), sie spielen nicht.
## Lektion 2 „Erste Partie“ (lesson = 2): eine kurze echte Partie gegen 1 Computer mit Bildtafeln –
## Aufbauphase, Computerzug, Entwicklungskarte, Spielerhandel, Abwurf bei 7, Titel, Siegbedingung.

signal finished
## Am Ende von Lektion 1 (oder im Intro) gewählt: Lektion 2 starten (main.gd baut das Tutorial neu auf).
signal lesson_requested(lesson: int)

const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")
const SteamLayer = preload("res://scripts/platform/steam.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const MenuList = preload("res://scripts/ui/menu_list.gd")
const PauseMenu = preload("res://scripts/ui/pause_menu.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const BoardNav = preload("res://scripts/game/board_nav.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const ResPicker = preload("res://scripts/ui/res_picker.gd")
const PictureRow = preload("res://scripts/ui/picture_row.gd")

const P := Game.Phase
const PEOPLES: Array = ["waldlaeufer", "handelsliga", "bergvolk"]
const ME := 0
const DEFAULT_SEED := 20261215
## Reihenfolge der Schritte (für Fortschrittsanzeige und Tests).
const STEPS: Array[String] = ["intro", "roll", "yield", "build", "trade", "storm", "steal", "ability", "end", "done"]
## Lektion 2: Waldläufer gegen einen Computer (Bergvolk).
const PEOPLES2: Array = ["waldlaeufer", "bergvolk"]
const BOT := 1
const STEPS2: Array[String] = ["l2_intro", "l2_setup", "l2_dev", "l2_trade", "l2_bot", "l2_seven", "l2_titles", "l2_win", "l2_done"]
## Wartezeit je Computer-Aktion in Lektion 2 (Sekunden; 0 = sofort, z. B. in Tests).
var bot_delay := 0.8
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
## 1 = Grundlagen, 2 = Erste Partie.
var lesson := 1
var _bot
## Erhöht sich bei jedem Schritt: verspätete Computer-Aktionen eines alten Schritts verfallen.
var _bot_token := 0
## Besuchte Schritte in Reihenfolge (Tests).
var steps_seen: Array[String] = []


func start(seed_value := DEFAULT_SEED, lesson_no := 1) -> void:
	lesson = lesson_no
	var cfg: Dictionary = Game.load_config("res://data/balance.json", "standard")
	if cfg.is_empty():
		push_error("Tutorial nicht gestartet: Konfiguration fehlerhaft")
		finished.emit.call_deferred()
		return
	game = Game.new()
	game.event.connect(_on_event)
	Audio.attach(game)
	game.setup(cfg, PEOPLES2 if lesson == 2 else PEOPLES, seed_value, ME)
	if lesson == 2:
		# Der Computer bietet dem Lernenden keinen Handel an (das Tutorial führt selbst einen vor).
		_bot = Bot.new(seed_value, {"bergvolk": {"player_trade": 0.0, "accept_random": 0.0}})
	else:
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
	_goto("l2_intro" if lesson == 2 else "intro")


## Auf dem Brett: Tastenbilder zeigen Esc = Pause, ⌫ = Zurück (ControllerType.on_board).
func _enter_tree() -> void:
	ControllerType.on_board = not is_paused()


func _exit_tree() -> void:
	ControllerType.on_board = false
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
	if lesson == 2:
		return "Erste Partie %d/%d" % [STEPS2.find(step) + 1, STEPS2.size()]
	var i := STEPS.find(step)
	return "Tutorial %d/%d" % [i + 1, STEPS.size()]


func _goto(id: String) -> void:
	step = id
	steps_seen.append(id)
	_bot_token += 1
	_clear()
	if id.begins_with("l2_"):
		_goto2(id)
		_refresh()
		return
	var me = game.players[ME]
	match id:
		"intro":
			_say("Willkommen bei Inselvölker! Du spielst die %s (Farbe %s). Ziel: als Erster %d Siegpunkte. Deine zwei Siedlungen mit Straßen stehen schon – je 1 Siegpunkt. Im echten Spiel wird vorher um die Reihenfolge gewürfelt: Wer am höchsten würfelt, setzt zuerst und beginnt." % [me.display_name(), str(me.people.get("color_name", "")), int(game.cfg.get("win_points", 10))])
			_menu([{"id": "next", "text": "Los geht's"}, {"id": "l2", "text": "Lektion 2: Erste Partie (mit Computer)"}], func(id):
				if id == "l2":
					lesson_requested.emit(2)
				else:
					_goto("roll"))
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
			_say("Mehr geht in einem Zug: Siedlungen und Städte bauen, Entwicklungskarten kaufen und ausspielen. Zum Schluss beendest du deinen Zug. Spielen mehrere Menschen an einem Bildschirm, verdeckt ein Zwischenbildschirm kurz deine Entwicklungskarten – die Rohstoffe liegen für alle offen.")
			_menu([{"id": "end", "text": "Zug beenden"}], func(_id):
				game.end_turn()
				_goto("done"))
		"done":
			SteamLayer.unlock("TUTORIAL")
			_say("Geschafft! Du kennst jetzt eine ganze Runde. Im Spiel öffnet + das Pausemenü, dort stehen unter „Regeln kurz“ alle Regeln. Viel Spaß auf der Insel!")
			_menu([{"id": "menu", "text": "Zum Hauptmenü"}, {"id": "l2", "text": "Weiter: Lektion 2 – Erste Partie"}], func(id):
				if id == "l2":
					lesson_requested.emit(2)
				else:
					finished.emit())
	_refresh()


# --- Lektion 2: Erste Partie --------------------------------------------------------

func _name(i: int) -> String:
	var n: String = hud.player_name(i) if hud != null else ""
	return n if n != "" else game.players[i].display_name()


func _goto2(id: String) -> void:
	var me = game.players[ME]
	match id:
		"l2_intro":
			_say("Erste Partie: Du spielst die %s gegen den Computer (%s). Wer zuerst %d Siegpunkte hat, gewinnt." % [_name(ME), _name(BOT), _win_points()])
			_pictures([{"icon": "siedlung", "big": "1", "text": "Siedlung"}, {"icon": "stadt", "big": "2", "text": "Stadt"},
				{"icon": "stern", "big": "%d" % _win_points(), "text": "Punkte = Sieg"}],
				[{"id": "next", "text": "Los geht's"}], func(_id): _goto("l2_setup"))
		"l2_setup":
			_setup_turn()
		"l2_dev":
			_my_roll(func():
				var cost: Array = game.cost_of(ME, "dev")
				_top_up(ME, cost)
				_say("Entwicklungskarten kosten %s. Sie bringen Wächter (gegen den Sturm), Fortschritt oder geheime Siegpunkte. Gekaufte Karten spielst du frühestens im nächsten Zug aus." % Res.describe(cost))
				_pictures([{"icon": "schild", "text": "Wächter"}, {"icon": "strasse", "text": "2 Straßen"},
					{"icon": "fund", "text": "Fund"}, {"icon": "handel", "text": "Monopol"}, {"icon": "stern", "big": "1", "text": "Siegpunkt"}],
					[{"id": "dev", "text": "Karte kaufen", "icon": "karte_kaufen"}], func(_id):
						var r: Dictionary = game.buy_dev()
						if _ok(r):
							var t: String = me.dev_cards[-1].type
							hud.toast("Gezogen: %s – %s" % [Res.DEV_NAMES[t], Res.DEV_TEXTS[t]], 4.0)
							_goto("l2_trade")))
		"l2_trade":
			var give := Res.empty()
			give[Res.WOOL] = 1
			var want := Res.empty()
			want[Res.ORE] = 1
			_top_up(ME, give)
			_top_up(BOT, want)
			_say("Handel mit Mitspielern: Du bietest Karten an und nennst, was du dafür willst. Der andere nimmt an oder lehnt ab – hier der Computer.")
			_pictures([{"icon": "res:%d" % Res.WOOL, "big": "1", "text": "gibst du"}, {"icon": "pfeil", "text": ""},
				{"icon": "res:%d" % Res.ORE, "big": "1", "text": "bekommst du"}],
				[{"id": "offer", "text": "1 Wolle gegen 1 Erz anbieten", "icon": "handel"}], func(_id):
					if _ok(game.propose_trade(BOT, give, want)):
						_clear()
						_say("%s überlegt …" % _name(BOT))
						_later(func():
							_ok(game.respond_trade(true))
							hud.toast("%s nimmt an: 1 Wolle gegen 1 Erz." % _name(BOT), 3.0)
							_refresh()
							_say("Handel angenommen. Jetzt beendest du deinen Zug – dann spielt der Computer.")
							_menu([{"id": "end", "text": "Zug beenden", "icon": "sanduhr"}], func(_id2):
								_trim_hands()
								_ok(game.end_turn())
								_goto("l2_bot"))))
		"l2_bot":
			_say("%s ist am Zug: Der Computer würfelt, baut und handelt selbst. Was er tut, steht im Protokoll." % _name(BOT))
			hud.set_hint_keys(kind, "Der Computer spielt … · +: Pause")
			_bot_turn(func(): _goto("l2_seven"))
		"l2_seven":
			_trim_hands()
			var extra := Res.empty()
			extra[Res.WOOD] = me.res[Res.WOOD] + 3
			extra[Res.BRICK] = me.res[Res.BRICK] + 3
			extra[Res.GRAIN] = me.res[Res.GRAIN] + 3
			_top_up(ME, extra)
			_say("Bei einer 7: Wer mehr als %d Karten hat, wirft die Hälfte ab. Du hast jetzt %s – würfle." % [game.discard_limit(ME), UiTheme.cards(me.card_count())])
			_auto_roll(7, func():
				game.roll(7)
				_refresh()
				_seven_flow())
		"l2_titles":
			_say("Titel: Der Längste Handelsweg (mindestens %d Straßen am Stück) und die Stärkste Wache (mindestens %d Wächter ausgespielt) bringen je %d Punkte – bis jemand mehr hat." % [
				int(game.cfg.get("longest_road_min", 5)), int(game.cfg.get("largest_army_min", 3)), int(game.cfg.get("bonus_points", 2))])
			_pictures([{"icon": "strasse", "big": "%d+" % int(game.cfg.get("longest_road_min", 5)), "text": "Handelsweg"},
				{"icon": "stern", "big": "+%d" % int(game.cfg.get("bonus_points", 2)), "text": "Punkte"},
				{"icon": "schild", "big": "%d+" % int(game.cfg.get("largest_army_min", 3)), "text": "Wache"},
				{"icon": "stern", "big": "+%d" % int(game.cfg.get("bonus_points", 2)), "text": "Punkte"}],
				[{"id": "next", "text": "Weiter"}], func(_id): _goto("l2_win"))
		"l2_win":
			_say("Siegbedingung: Sobald du in deinem Zug %d Punkte hast, gewinnst du sofort. Siegpunktkarten zählen von selbst. Du hast jetzt %d." % [_win_points(), game.total_vp(ME)])
			_pictures([{"icon": "siedlung", "big": "1", "text": "Siedlung"}, {"icon": "stadt", "big": "2", "text": "Stadt"},
				{"icon": "stern", "big": "1", "text": "Punktkarte"}, {"icon": "schild", "big": "2", "text": "Titel"},
				{"icon": "haken", "big": "%d" % _win_points(), "text": "Sieg"}],
				[{"id": "end", "text": "Zug beenden", "icon": "sanduhr"}], func(_id):
					_trim_hands()
					_ok(game.end_turn())
					_goto("l2_done"))
		"l2_done":
			SteamLayer.unlock("TUTORIAL_2")
			_say("Geschafft! Du kennst jetzt die ganze Partie. In der Lobby spielst du gegen bis zu drei Computer oder Freunde. Viel Spaß auf der Insel!")
			_menu([{"id": "menu", "text": "Zum Hauptmenü"}], func(_id): finished.emit())


func _win_points() -> int:
	return int(game.cfg.get("win_points", 10))


## Aufbauphase: der Lernende setzt Siedlung und Straße selbst, der Computer seine dazwischen (Reihenfolge
## hin und zurück: du, Computer, Computer, du).
func _setup_turn() -> void:
	_refresh()
	if not game.is_setup():
		_goto("l2_dev")
		return
	if game.active != ME:
		_say("Aufbau: Jetzt setzt %s Siedlung und Straße. Die Reihenfolge läuft hin und zurück – der Letzte setzt zweimal hintereinander." % _name(BOT))
		_bot_step(_setup_turn)
		return
	var mine := 0
	for v in game.buildings:
		if game.buildings[v].player == ME:
			mine += 1
	if game.phase == P.SETUP_SETTLEMENT:
		if mine == 0:
			_say("Aufbau: Setze deine erste Siedlung auf eine Ecke. Gut sind Ecken an Feldern mit 6 oder 8 und an verschiedenen Rohstoffen. Siedlungen brauchen 2 Kanten Abstand.")
		else:
			_say("Deine zweite Siedlung: Für sie bekommst du sofort je 1 Rohstoff der angrenzenden Felder.")
		_pick("vertex", game.valid_settlement_spots(ME), func(v):
			if _ok(game.place_setup_settlement(v)):
				_setup_turn())
	else:
		_say("Und eine Straße an diese Siedlung.")
		_pick("edge", game.valid_road_spots(ME), func(e):
			if _ok(game.place_setup_road(e)):
				_setup_turn())


## Eigener Wurf mit einer Zahl, die sicher etwas bringt; danach then.
func _my_roll(then: Callable) -> void:
	if game.active != ME:
		_bot_turn(func(): _my_roll(then))
		return
	_say("Dein Zug: Würfle.")
	_auto_roll(_good_number(), func():
		game.roll(_good_number())
		_refresh()
		then.call())


## Abwurf, Sturm und Ziehen nach der 7.
func _seven_flow() -> void:
	_refresh()
	match game.phase:
		P.DISCARD:
			var p: int = game.discarding_player()
			if p != ME:
				_bot_step(_seven_flow)
				return
			var need: int = game.discard_needed[ME]
			var picker = ResPicker.new()
			picker.kind = kind
			picker.setup_counts("Wirf %d Karten ab" % need, game.players[ME].res.duplicate(), need, false)
			picker.confirmed.connect(func(counts):
				if _ok(game.discard(ME, counts)):
					_seven_flow())
			_widget = picker
			hud.set_action(picker)
			_say("Du hast %s – wirf %d ab. Links/Rechts wählt den Rohstoff, Hoch/Runter die Menge, A bestätigt." % [UiTheme.cards(game.players[ME].card_count()), need])
			hud.set_hint_keys(kind, "Links/Rechts: Rohstoff · Hoch/Runter: Menge · A: abwerfen · +: Pause")
		P.MOVE_STORM:
			_say("Jetzt versetzt du den Sturm: Sein Feld liefert nichts. Am besten auf ein Feld des Computers.")
			_pick("hex", _storm_targets(), func(h):
				if _ok(game.move_storm(h)):
					_seven_flow())
		P.STEAL:
			_ok(game.steal(BOT))
			_seven_flow()
		_:
			_goto("l2_titles")


## Spielt den Computerzug, bis du wieder würfeln musst; danach then.
func _bot_turn(then: Callable) -> void:
	_refresh()
	if game.phase == P.GAME_OVER:
		_goto("l2_done")
		return
	if game.active == ME and game.phase == P.ROLL:
		then.call()
		return
	if Bot.actor(game) == ME:
		# Sicherheitsnetz: Muss der Lernende während des Computerzugs abwerfen, erledigt das die Kulisse.
		_trim_after_seven()
		if Bot.actor(game) == ME and game.phase == P.TRADE_PENDING:
			game.respond_trade(false)
	_bot_step(func(): _bot_turn(then))


## Eine Computer-Aktion nach kurzer Pause (verfällt, wenn der Schritt inzwischen gewechselt hat).
func _bot_step(then: Callable) -> void:
	var token := _bot_token
	_later(func():
		if token != _bot_token or game == null:
			return
		if Bot.actor(game) != ME:
			_bot.step(game)
		then.call())


## Ruft f nach bot_delay auf. Der Timer hängt am Tutorial: Verlässt man es vorher, verfällt der Aufruf.
## Während der Pause wird gewartet.
func _later(f: Callable) -> void:
	if bot_delay <= 0.0:
		f.call_deferred()
		return
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = bot_delay
	add_child(t)
	t.timeout.connect(func():
		t.queue_free()
		if is_paused():
			_later(f)
		else:
			f.call())
	t.start()


## Menü mit Bildtafel darüber (Bilder statt Erklärtext).
func _pictures(tiles: Array, items: Array, on_pick: Callable) -> void:
	var panel := PictureMenu.new()
	var m := _make_menu(items, on_pick)
	# Rechts sind nur gut 360 px Platz (Hud, dialogs_right): Menü samt Rahmen passt hinein.
	m.custom_minimum_size.x = PICTURE_MENU_W
	panel.setup(PictureRow.make(tiles), m)
	_widget = panel
	hud.set_action(panel)
	hud.set_hint_keys(kind, "Hoch/Runter: wählen · A: bestätigen · +: Pause")


const PICTURE_MENU_W := 300.0


## Bildtafel + Menü als ein Widget: Eingaben und Maus gehen an das Menü.
class PictureMenu extends PanelContainer:
	var menu: Control

	func setup(pictures: Control, m: Control) -> void:
		menu = m
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 10)
		add_child(box)
		box.add_child(pictures)
		box.add_child(m)

	func handle(cmd: StringName) -> void:
		menu.handle(cmd)

	func hover(pos: Vector2) -> StringName:
		return menu.hover(pos)


## Zugbeginn wie im Spiel: die Würfel schweben in der Mitte, A wirft sie (jeder Controller darf), die
## Augen stehen fest (forced = Summe); nach der Landung würfelt die Spiellogik und es geht weiter.
func _auto_roll(forced: int, then: Callable) -> void:
	_clear()
	_rolling = then
	_roll_forced = forced
	_throwing = false
	_landed = false
	view.await_dice()
	hud.show_dice_call("Leertaste / Enter: Würfeln" if kind == "keyboard" else ControllerType.hint_text(kind, "A: Würfeln"), view.dice_call_pos, kind)
	hud.set_hint_keys(kind, "A: Würfeln · +: Pause")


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
	hud.set_prompt("%s\n%s" % [progress_text(), ControllerType.hint_text(kind, text)])


func _clear() -> void:
	_widget = null
	hud.set_action(null)
	hud.hide_dice_call()
	view.set_targets("", [], Color.WHITE)
	_board_kind = ""
	_board_ids = []
	_board_sel = -1


func _menu(items: Array, on_pick: Callable) -> void:
	var m := _make_menu(items, on_pick)
	_widget = m
	hud.set_action(m)
	hud.set_hint_keys(kind, "Hoch/Runter: wählen · A: bestätigen · +: Pause")


func _make_menu(items: Array, on_pick: Callable) -> Control:
	var m = MenuList.new()
	m.setup("", items, false)
	m.confirmed.connect(on_pick)
	return m


## target: Art der Ziele auf dem Brett („vertex“, „edge“, „hex“); kind bleibt der Gerätetyp für die Tastenbilder.
func _pick(target: String, ids: Array, on_pick: Callable) -> void:
	_widget = null
	hud.set_action(null)
	_board_kind = target
	_board_ids = ids
	_board_pick = on_pick
	view.set_targets(target, ids, game.players[ME].color())
	_board_sel = view.step_selection(target, ids, -1, Vector2.ZERO) if not ids.is_empty() else -1
	view.set_selected(_board_sel)
	hud.set_hint_keys(kind, "Stick/Kreuz: Platz wählen · X: nächster Platz · A: setzen · +: Pause")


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
	ControllerType.on_board = false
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
	ControllerType.on_board = is_inside_tree()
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
	# Esc öffnet wie im Spiel immer die Pause (Mattis 18.12.).
	if cmd == &"start" or InputRouter.is_escape(device, cmd):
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
