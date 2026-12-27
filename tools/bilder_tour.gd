extends Node
## Fester Bilder-Rundgang über alle wichtigen Bildschirme, mit festen Seeds und fester Bildrate (--fixed-fps 60):
## Hauptmenü, Optionen, Neues Spiel, Online, Testpartie, Erfolge, Anleitung, Lobby, klassische Partie (Spiel,
## Kosten, Handel, Abwurf, Sturm, Zugwechsel, Angebot, Pause, Sieg), Laden, Archipel (Werkbank, Händler, Pause,
## Siegtafel). Zwei Verwendungen, beide mit Fenster (--screen 1):
##   Golden-Bilder:  tests/golden_test.tscn vergleicht mit tests/golden/*.png (1280×720), Erneuern mit
##                   tools/golden_update.tscn (bewusst, nach gewollten Änderungen).
##   Layout-Prüfung: --audit schreibt je Bildschirm die Befunde von tools/text_fit.gd und tools/layout_audit.gd
##                   (abgeschnitten, Überdeckung, Mindestgröße, Fokus); tools/layout_matrix.py ruft das für alle
##                   Sprachen, UI- und Schriftgrößen und Auflösungen auf.
## Aufruf: godot --path . --audio-driver Dummy --screen 1 --fixed-fps 60 --resolution 1280x720
##   res://tools/bilder_tour.tscn -- [--golden=compare|update] [--audit] [--out=<ordner>] [--size=1280x720]
##   [--lang=en] [--ui=125] [--text=130] [--only=name1,name2] [--long]
## --long: längste Texte statt der üblichen – Name mit 24 Zeichen (online erlaubt), „Version 0.9.0 (Build 999)“ und der
## Speicherhinweis des Browsers im Hauptmenü.

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const BBot = preload("res://scripts/aufbau/b_bot.gd")
const BSave = preload("res://scripts/aufbau/b_save.gd")
const TestSetup = preload("res://scripts/ui/test_setup.gd")
const TextFit = preload("res://tools/text_fit.gd")
const LayoutAudit = preload("res://tools/layout_audit.gd")
const Golden = preload("res://tools/golden.gd")
const ShotSize = preload("res://tools/shot_size.gd")
const AbilityMark = preload("res://scripts/ui/ability_mark.gd")
const EventRibbon = preload("res://scripts/ui/event_ribbon.gd")

## Bildschirme, auf denen mehrere Spieler gleichzeitig wählen (je Platz ein Fokus) oder keiner wählt.
const FOCUS_ANY := ["lobby", "spiel_zugwechsel", "erfolg_meldung", "angebot"]

## 23.12.2026 22:00 (Ortszeit je nach Zeitzone des Rechners).
const SAVED_AT := 1798059600

var golden := ""
var audit := false
var out := ""
var size := Vector2i(1280, 720)
var lang := ""
var text := 0
var ui := 0
var only: PackedStringArray = []
var long := false
const LONG_NAME := "Wilhelmine-Maximiliane W"
var shots: Array[String] = []
var golden_fail: Array[String] = []
var findings: Array[String] = []
var focus_counts: Array[String] = []
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--golden="):
			golden = v
		elif a == "--audit":
			audit = true
		elif a == "--long":
			long = true
		elif a.begins_with("--out="):
			out = v
		elif a.begins_with("--lang="):
			lang = v
		elif a.begins_with("--text="):
			text = int(v)
		elif a.begins_with("--ui="):
			ui = int(v)
		elif a.begins_with("--only="):
			only = v.split(",")
		elif a.begins_with("--size="):
			size = Vector2i(int(v.get_slice("x", 0)), int(v.get_slice("x", 1)))
	if DisplayServer.get_name() == "headless":
		push_error("bilder_tour: braucht ein Fenster (ohne --headless, mit --screen 1)")
		get_tree().quit(2)
		return
	if golden != "" and (size != Golden.SIZE or lang != "" or text > 0 or ui > 0):
		push_error("bilder_tour: Golden-Bilder gibt es nur in 1280×720, Deutsch, UI und Schrift 100 %")
		get_tree().quit(2)
		return
	if out == "":
		out = ProjectSettings.globalize_path("res://").path_join("../entwuerfe/bilder_tour")
	DirAccess.make_dir_recursive_absolute(out)
	ShotSize.apply(get_window(), size)
	for k in 3:
		InputRouter._kinds[k] = ["joycon_r", "xbox", "playstation"][k]
	_run.call_deferred()


func _run() -> void:
	# Feste Bildrate prüfen: mit --fixed-fps 60 ist jeder Schritt genau 1/60 s, sonst laufen Bewegungen je nach
	# Rechnertempo unterschiedlich weit.
	await _frames(3)
	if golden != "" and absf(get_process_delta_time() - 1.0 / 60.0) > 1e-6:
		push_error("bilder_tour: Golden-Bilder nur mit --fixed-fps 60 (Schritt %f s)" % get_process_delta_time())
		get_tree().quit(2)
		return
	seed(7)
	if long:
		ProjectSettings.set_setting("application/config/version", "0.9.0 (Build 999)")
		preload("res://scripts/platform/web_env.gd").force = 1
		preload("res://scripts/platform/web_env.gd").private_window = true
	load("res://scripts/ui/main_menu.gd").force_dev = true
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	var saves := OS.get_user_data_dir().path_join("bilder_tour_saves_%d" % OS.get_process_id())
	_clear_dir(saves)
	_main.saves_dir = saves
	add_child(_main)
	ShotSize.apply(get_window(), size)
	if text > 0:
		preload("res://scripts/ui/ui_theme.gd").text_scale = text / 100.0
	if ui > 0:
		get_tree().root.content_scale_factor = ui / 100.0
	if lang != "":
		preload("res://scripts/core/i18n.gd").apply(lang)
		TextFit.german_check = lang == "en"
	await _frames(45)
	await _menus()
	await _classic()
	await _after_save(saves)
	await _archipel()
	await _aufbau()
	_clear_dir(saves.path_join("aufbau"))
	DirAccess.remove_absolute(saves.path_join("aufbau"))
	_clear_dir(saves)
	DirAccess.remove_absolute(saves)
	_finish()


# --- Menüs ---------------------------------------------------------------------------------

func _menu() -> Node:
	return _main.get("_menu_layer").get_child(0)


## Hauptmenü wie im ausgelieferten Spiel: ohne die Einträge, die es nur mit --dev gibt (Testpartie, Aufbau-Vorschau).
## Die Tour selbst läuft mit ihnen, weil sie die Testpartie braucht. Ohne zusätzliche Bilder dazwischen: Der
## Hintergrund (Möwen, Boote) bewegt sich, und jedes spätere Golden-Bild hängt an der Zahl der Bilder davor.
func _release_shot(shot_name: String) -> void:
	_release(true)
	_menu()._rebuild_main()
	await _shot(shot_name)
	_release(false)
	_menu()._rebuild_main()


func _release(on: bool) -> void:
	load("res://scripts/ui/main_menu.gd").force_release = on


func _menus() -> void:
	await _release_shot("hauptmenue")
	# Auch „Neues Spiel“ und „Online spielen“ wie ausgeliefert (ohne den dritten Modus, den es nur mit --dev gibt).
	_release(true)
	# „Neues Spiel“ öffnet die Modus-Karten; A auf der vorgewählten Karte die Tafel dahinter.
	# Zusammen genauso viele Bilder wie früher die eine Seite (30 + Bild + 20): Der Hintergrund und die Partien
	# danach hängen an der Zahl der Bilder davor, ihre Referenzen bleiben so gültig.
	_menu()._on_main_choice("new")
	await _frames(28)
	await _shot("modus")
	_press(&"accept")
	await _frames(13)
	await _shot("neues_spiel")
	_press(&"back")
	await _frames(3)
	_press(&"back")
	await _frames(3)
	await _page("online", "online")
	_release(false)
	await _page("test", "testpartie")
	await _page("options", "optionen", false)
	var ol = _menu()._widget
	# „Anzeige“ ist seit 25.12.2026 ein Bereich der Optionen, keine Unterseite mehr.
	while ol.current_row() != "language":
		ol.handle(&"down")
	await _frames(10)
	await _shot("optionen_anzeige")
	await _frames(6)
	ol = _menu()._widget
	while ol.current_row() != "keys":
		ol.handle(&"down")
	ol.handle(&"accept")
	await _frames(10)
	await _shot("optionen_tasten")
	ol.handle(&"back")
	await _frames(6)
	_press(&"back")
	await _frames(20)
	_menu()._show_achievements()
	await _frames(30)
	await _shot("erfolge")
	_press(&"back")
	await _frames(20)
	_main._start_tutorial()
	await _frames(90)
	await _shot("anleitung")
	_main._show_menu()
	await _frames(30)
	# Lobby: Xbox bereit, Joy-Con wählt noch, Xbox stellt einen Computer ein.
	_main._show_lobby()
	await _frames(30)
	InputRouter.pressed.emit(1, &"accept")
	await _frames(5)
	InputRouter.pressed.emit(1, &"accept")
	InputRouter.any_button.emit(0)
	await _frames(5)
	InputRouter.pressed.emit(1, &"x")
	await _frames(40)
	await _shot("lobby")
	_main._show_menu()
	await _frames(20)


## Hauptmenü-Seite öffnen und aufnehmen; leave = mit „Zurück“ verlassen.
func _page(id: String, shot_name: String, leave := true) -> void:
	_menu()._on_main_choice(id)
	await _frames(30)
	await _shot(shot_name)
	if leave:
		_press(&"back")
		await _frames(20)


# --- Klassische Partie ---------------------------------------------------------------------

func _classic() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var built: Array = TestSetup.build(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast"}, rng)
	if long:
		for seat in built[0]:
			seat.name = LONG_NAME
	_main._start_game(built[0], built[1])
	await _frames(30)
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	var me := Bot.new(3)
	for i in 20000:
		await get_tree().process_frame
		var g = gs.game
		if g.turn_number >= 12 and g.active == 0 and g.phase == Game.Phase.MAIN and gs.mode == "widget" and gs._widget_bar:
			break
		match gs.mode:
			"intro":
				InputRouter.pressed.emit(gs.intro_device(), &"accept")
				InputRouter.released.emit(gs.intro_device(), &"accept")
			"board", "rolling", "cover":
				if gs.mode == "board" and gs._board_sel < 0:
					me.step(g)
					gs._advance()
				else:
					_press(&"accept")
			"offer":
				_press(&"back")
			"widget":
				me.step(g)
				gs._advance()
	var g = gs.game
	for r in Res.COUNT:
		g.players[0].res[r] = maxi(g.players[0].res[r], 2)
	gs._advance()
	await _frames(150)
	await _shot("spiel")
	# Kosten: Stadt gewählt, Erz fehlt (rot markiert).
	var keep: Array = g.players[0].res.duplicate()
	g.players[0].res = [1, 1, 0, 1, 1]
	gs._advance()
	await _frames(10)
	_press(&"right")
	_press(&"right")
	await _frames(30)
	await _shot("spiel_kosten")
	g.players[0].res = keep
	gs._advance()
	await _frames(20)
	# Pausemenü.
	_press(&"start")
	await _frames(30)
	await _shot("pause")
	_press(&"start")
	await _frames(20)
	# Handel: mit Angebot und mit Gegenvorschlag.
	gs._on_main_choice("trade")
	await _frames(20)
	for cmd in [&"rb", &"up", &"left", &"left", &"left", &"up"]:
		_press(cmd)
	await _frames(20)
	await _shot("handel")
	var tp = gs._widget
	for o in [1, 2]:
		tp._answers[o] = {"give": tp.give(), "want": tp.want(), "reason": "braucht nichts davon",
			"counter": {"give": [1, 1, 0, 0, 0], "want": tp.want()} if o == 2 else {}}
	tp._open_counter(-1)
	tp._update()
	await _frames(20)
	await _shot("handel_gegenvorschlag")
	_press(&"back")
	await _frames(5)
	# Abwerfen bei einer 7.
	for r in Res.COUNT:
		g.players[0].res[r] = 3
	g.discard_queue = [0]
	g.discard_needed = {0: 7}
	g.return_phase = Game.Phase.MAIN
	g.phase = Game.Phase.DISCARD
	gs.revealed_for = 0
	gs._advance()
	await _frames(5)
	# Seit dem Abwurf-Vorschlag (#396) bestätigt A sofort: Fenster mit Vorschlag zeigen, eine Karte umstellen.
	for cmd in [&"up", &"right", &"down"]:
		_press(cmd)
	await _frames(20)
	await _shot("abwurf")
	gs._clear_interaction()
	# Sturm versetzen (der Räuber): Feldwahl auf dem Brett.
	g.discard_queue = []
	g.discard_needed = {}
	g.phase = Game.Phase.MOVE_STORM
	gs._advance()
	await _frames(40)
	_press(&"right")
	await _frames(30)
	await _shot("sturm_versetzen")
	gs._clear_interaction()
	g.phase = Game.Phase.MAIN
	gs._advance()
	await _frames(20)
	# Überblendungen: Zugwechsel, Handelsangebot, Sieg.
	var p0 = g.players[0]
	var p1 = g.players[1]
	gs._clear_interaction()
	gs.hud.show_overlay("%s ist am Zug" % p1.display_name(), "", "", p1.color(), p1.people_id)
	gs.hud.overlay_keys(gs._kind_for(), "A: weiter")
	await _frames(30)
	await _shot("spiel_zugwechsel")
	var keep1: Array = p1.res.duplicate()
	p1.res = [0, 1, 2, 3, 1]
	gs.hud.show_offer(p0, p1, [1, 1, 0, 0, 0], [0, 0, 0, 2, 0], true, "keyboard")
	await _frames(120)
	await _shot("angebot")
	p1.res = keep1
	var full := _simulate(g)
	var opts := {"humans": [full[0].winner], "choices": ["rematch", "lobby", "menu"], "unlocked": ["FIRST_WIN", "FINISH_GAME"]}
	gs.hud.show_victory(full[0], full[0].winner, "", full[1], opts)
	gs.hud.overlay_keys(gs._kind_for(), "Links/Rechts: wählen · A: bestätigen")
	await _frames(40)
	await _shot("sieg")
	print("bilder_tour: speichern ", gs.save_now())


## Ganze Partie nur mit Bots (Völker wie in g) für die Siegtafel: [Spiel, Statistik].
func _simulate(g) -> Array:
	var s := Game.new()
	s.setup(Game.load_config("res://data/balance.json"), g.players.map(func(p): return p.people_id), 5)
	for i in 4:
		s.players[i].player_name = "Spieler 1" if i == 0 else "Computer"
	var st := {"rolls": range(13).map(func(_i): return 0), "gained": [0, 0, 0, 0], "vp": []}
	s.event.connect(func(kind, d):
		if kind == "rolled":
			st.rolls[int(d.sum)] += 1
		elif kind == "produced":
			for i in 4:
				st.gained[i] += Res.total(d.gains[i])
		elif kind in ["turn", "win"]:
			st.vp.append([s.turn_number] + range(4).map(func(i): return s.total_vp(i))))
	var b := Bot.new(5, Bot.load_weights())
	for i in 100000:
		if s.phase == Game.Phase.GAME_OVER:
			break
		b.step(s)
	return [s, st]


## Hauptmenü mit Spielstand und „Spiel laden“.
func _after_save(saves: String) -> void:
	# Feste Speicherzeit: „Spiel laden“ zeigt Datum und Uhrzeit des Stands.
	for f in DirAccess.get_files_at(saves):
		if f.ends_with(".json"):
			var doc = JSON.parse_string(FileAccess.get_file_as_string(saves.path_join(f)))
			if doc is Dictionary and doc.has("saved_at"):
				doc.saved_at = SAVED_AT
				var fw := FileAccess.open(saves.path_join(f), FileAccess.WRITE)
				fw.store_string(JSON.stringify(doc, "\t"))
				fw.close()
	_main._show_menu()
	await _frames(40)
	await _release_shot("hauptmenue_mit_stand")
	_menu()._on_main_choice("load")
	await _frames(30)
	await _shot("laden")
	_main._show_menu()
	await _frames(20)


# --- Archipel ------------------------------------------------------------------------------

func _archipel() -> void:
	var seats := [
		{"device": InputRouter.KEYBOARD, "people": "handelsliga", "bot": false, "name": "Mattis"},
		{"device": -10, "people": "bergvolk", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "seefahrerbund", "bot": true, "name": "", "level": "medium"},
	]
	if long:
		for seat in seats:
			seat.name = LONG_NAME
	_main._start_game(seats, {"mode": "archipel", "speed": "normal", "test": true})
	await _frames(90)
	var screen = _main._game
	var g: AGame = screen.game
	await _shot("archipel_start")
	# Pasch: der Händler legt an.
	g._pending_dice = [3, 3]
	_press(&"accept")
	for i in 900:
		if screen.mode == "main":
			break
		if screen.mode in ["yield", "roll"]:
			_press(&"accept")
		await get_tree().process_frame
	await _frames(90)
	await _shot("archipel_haendler")
	screen._do_action("trade")
	await _frames(30)
	await _shot("archipel_handel")
	_press(&"back")
	await _frames(20)
	# Werkbank: drei Werkstätten auf dem Heimatfeld (eine auf Stufe 2) und genug Rohstoffe.
	g.builds_left = 3
	var made := 0
	var home: int = g.home_field(0)
	for b in g.buildings_of(0):
		if b.kind != "prod" or made >= 3:
			continue
		var s: int = int(b.ware)
		if home >= 0 and s >= 0 and s < AGame.RAW and g.slots[home][s] == null:
			g.slots[home][s] = g._workshop_entry(0, s)
			g.slots[home][s].level = 2 if made == 1 else 1
			made += 1
	g.players[0].stock = [6, 3, 1, 4, 2, 1, 0, 0, 0, 0]
	screen._token += 1
	screen.show_main()
	await _frames(20)
	screen.bar.select("craft")
	_press(&"accept")
	await _frames(40)
	await _shot("archipel_werkbank")
	_press(&"back")
	await _frames(20)
	screen.open_pause(InputRouter.KEYBOARD)
	await _frames(30)
	await _shot("archipel_pause")
	screen.close_pause()
	await _frames(10)
	# Siegtafel (ohne die Feier davor).
	g.winner = 1
	g.phase = AGame.Phase.GAME_OVER
	screen.mode = "over"
	screen._show_over_panel()
	await _frames(60)
	await _shot("archipel_siegtafel")


# --- Aufbau --------------------------------------------------------------------------------

func _aufbau() -> void:
	var seats := [
		{"device": InputRouter.KEYBOARD, "people": "bergvolk", "bot": false, "name": "Mattis"},
		{"device": -10, "people": "handelsliga", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "seefahrerbund", "bot": true, "name": "", "level": "medium"},
	]
	_main._start_game(seats, {"mode": "aufbau", "speed": "normal", "board": "standard"})
	await _frames(90)
	var screen = _main._game
	var g = screen.game
	await _shot("aufbau_start")
	# Startplätze: alle setzen sofort (der Mensch wie ein Computer), dann läuft die Partie.
	var helper = BBot.new(g, 0, "medium")
	while g.phase == "setup":
		var p: int = g.setup_player()
		var c: Array = (helper if p == 0 else screen.bots[p]).setup_choice()
		g.setup_place(p, int(c[0]), int(c[1]))
	screen.mode = "play"
	await _frames(240)
	# Die Computer ruhen, Vorräte und Angebote stehen fest: so zeigen die Bilder immer dasselbe.
	screen.bots.clear()
	for p in 4:
		g.command(p, "withdraw", [])
		g.players[p].res = [3, 2, 1, 2, 1]
	g.command(1, "offer", [Res.BRICK, Res.WOOD])
	g.command(3, "offer", [Res.WOOL, Res.ORE])
	await _frames(20)
	await _shot("aufbau_spiel")
	# Bauring am eigenen Gebäude.
	var own := -1
	for v in g.buildings:
		if int(g.buildings[v].player) == 0 and (own < 0 or int(v) < own):
			own = int(v)
	screen.cursor_kind = "vertex"
	screen.cursor_id = own
	_press(&"accept")
	await _frames(20)
	await _shot("aufbau_bauring")
	_press(&"back")
	await _frames(10)
	# Handelstafel: Bank, Häfen und die Zeile der Mitspieler.
	_press(&"lt")
	screen.hud.trade_give = Res.WOOD
	screen.hud.trade_get = Res.GRAIN
	screen.hud.trade_row = 2
	screen.hud.trade_slot = 1
	await _frames(20)
	await _shot("aufbau_handel")
	_press(&"back")
	await _frames(10)
	screen.open_pause(InputRouter.KEYBOARD)
	await _frames(30)
	await _shot("aufbau_pause")
	screen.close_pause()
	await _frames(10)
	# Siegtafel.
	g.winner = 1
	g.phase = "over"
	screen._on_game_event("win", {"player": 1, "vp": g.vp(1)})
	await _frames(60)
	await _shot("aufbau_siegtafel")
	BSave.delete()


# --- Aufnehmen und prüfen ------------------------------------------------------------------

func _shot(shot_name: String) -> void:
	ShotSize.apply(get_window(), size)
	_flush_log()
	await _frames(2)
	var hud = _hud()
	if hud != null:
		# Der Würfel-Hinweis pulsiert nach Wanduhr (hud.gd): für das Bild ruhig stellen.
		hud.set_process(false)
		hud._dice_call.modulate = Color.WHITE
	# Fähigkeitsringe atmen ebenfalls nach Wanduhr (ability_mark.gd): für das Bild ruhig.
	# Funken der Ereignis-Bänder fliegen nach globalem Zufall (event_ribbon.gd): für das Bild weg.
	for r in get_tree().get_nodes_in_group(EventRibbon.GROUP):
		r._sparks.clear()
		r.queue_redraw()
	var was_still: bool = AbilityMark.still
	AbilityMark.still = true
	var marks: Array = []
	_find_marks(get_tree().root, marks)
	for m in marks:
		m.queue_redraw()
	await RenderingServer.frame_post_draw
	if hud != null:
		hud.set_process(true)
	AbilityMark.still = was_still
	# Auch übersprungene Bilder warten gleich lang: sonst liefe der Rest des Rundgangs zeitlich anders.
	if not only.is_empty() and not shot_name in only:
		return
	var img := get_viewport().get_texture().get_image()
	shots.append(shot_name)
	var tag := _tag()
	if golden == "update":
		print("bilder_tour: Golden ", Golden.save(shot_name, img))
	elif golden != "":
		var res: Dictionary = Golden.compare(shot_name, img, out)
		if not res.ok:
			golden_fail.append("%s: %s" % [shot_name, res.msg])
		print("bilder_tour: %s %s" % [shot_name, res.msg])
	if audit:
		img.save_png(out.path_join("%s_%s.png" % [tag, shot_name]))
		var root := get_tree().root
		for f in TextFit.check(root):
			findings.append("%s | %s | Text: %s" % [tag, shot_name, f])
		for f in LayoutAudit.check(root):
			findings.append("%s | %s | %s" % [tag, shot_name, f])
		# Der Aufbau zeichnet sein HUD selbst (keine Controls): Er prüft seine Flächen selbst.
		var own_hud = _main.get("_game").get("hud") if is_instance_valid(_main) and is_instance_valid(_main.get("_game")) else null
		if own_hud != null and own_hud.has_method("layout_findings"):
			for f in own_hud.layout_findings():
				findings.append("%s | %s | %s" % [tag, shot_name, f])
		var fc := LayoutAudit.focus_count(root)
		focus_counts.append("%s %d" % [shot_name, fc])
		if fc > 1 and not shot_name in FOCUS_ANY:
			findings.append("%s | %s | Fokus auf %d Flächen: %s" % [tag, shot_name, fc, ", ".join(LayoutAudit.focus_names(root))])


## Das Protokoll oben rechts gibt neue Zeilen nach Wanduhr-Zeit frei (hud.gd _pump_log, mindestens 3 s je Zeile):
## Für gleiche Bilder alle wartenden Zeilen sofort zeigen. true, wenn etwas nachgerückt ist.
func _flush_log() -> bool:
	var hud = _hud()
	if hud == null or hud._log_pending.is_empty():
		return false
	for i in 50:
		if hud._log_pending.is_empty():
			break
		for e in hud._log_lines:
			e.shown_at = -1000000
		hud._pump_log()
	return true


func _find_marks(n: Node, out: Array) -> void:
	if n.get_script() == AbilityMark:
		out.append(n)
	for ch in n.get_children():
		_find_marks(ch, out)


## HUD der laufenden Partie (klassisch oder Archipel) oder null.
func _hud():
	var gs = _main.get("_game") if is_instance_valid(_main) else null
	if not is_instance_valid(gs) or not gs.is_inside_tree() or gs.get("hud") == null:
		return null
	var hud = gs.hud
	if hud.get("base") != null:
		hud = hud.base
	return hud if is_instance_valid(hud) and hud.get("_log_pending") != null else null


func _tag() -> String:
	return "%dx%d_%s_ui%d_t%d%s" % [size.x, size.y, lang if lang != "" else "de", ui if ui > 0 else 100, text if text > 0 else 100, "_lang" if long else ""]


func _finish() -> void:
	var code := 0
	if audit:
		var f := FileAccess.open(out.path_join("%s_befunde.txt" % _tag()), FileAccess.WRITE)
		f.store_string("\n".join(findings) + ("\n" if not findings.is_empty() else ""))
		f.close()
		var fk := FileAccess.open(out.path_join("%s_fokus.txt" % _tag()), FileAccess.WRITE)
		fk.store_string("\n".join(focus_counts) + "\n")
		fk.close()
		print("bilder_tour: %d Bildschirme, %d Layout-Befunde (%s)" % [shots.size(), findings.size(), _tag()])
	if golden == "update":
		print("bilder_tour: %d Golden-Bilder erneuert" % shots.size())
	elif golden != "":
		var missing := Golden.missing(shots) if only.is_empty() else []
		for m in missing:
			golden_fail.append("%s: Referenz ohne Bildschirm im Rundgang" % m)
		print("GOLDEN_TEST Ergebnis: %d Bildschirme verglichen, %d abweichend" % [shots.size(), golden_fail.size()])
		for f in golden_fail:
			print("  - FEHLER: ", f)
		if not golden_fail.is_empty():
			print("  Differenzbilder: ", out)
			code = 1
	get_tree().quit(code)


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _clear_dir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
