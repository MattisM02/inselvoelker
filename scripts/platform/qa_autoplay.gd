extends Node
## Release-Prüfung (nur mit der Startoption --qa-autoplay, sonst nie aktiv): spielt im exportierten Spiel eine
## komplette Partie „Schnelles Spiel“ gegen 3 Computer (Mittel). Den Menschen steuert ein Bot über dieselben
## Wege wie ein Spieler (Brett-Auswahl, Aktionsleiste, Fenster). Nach Runde --save-at (Standard 20) wird
## gespeichert, ins Hauptmenü gewechselt, über „Spiel laden“ geladen und bis zum Sieg weitergespielt.
## Alles in user://qa_release (eigene Optionen, Spielstände, Erfolge): echte Daten bleiben unberührt.
## (Release-Vorlagen kennen kein -s, darum steckt die Prüfung im Spiel.)
##   builds\windows\Inselvoelker.exe --headless --audio-driver Dummy -- --qa-autoplay [--seed=N] [--save-at=20]
## Ausgabe: „RELEASE_AUTOPLAY OK …“ (Exit 0) oder „RELEASE_AUTOPLAY FEHLER …“ (Exit 1).

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const SaveSlots = preload("res://scripts/core/save_slots.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const SteamLayer = preload("res://scripts/platform/steam.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const PlayerStats = preload("res://scripts/core/player_stats.gd")

const DIR := "user://qa_release"
const KEYBOARD := -1
## Höchstens so viele Bilder je Partieabschnitt (Schutz gegen Hänger).
const MAX_FRAMES := 400000

var _main: Node
var _router: Node


## Startoption gesetzt?
static func wanted() -> bool:
	return "--qa-autoplay" in OS.get_cmdline_user_args()


## Vor dem Laden der Optionen (main._ready): eigene Ordner, fester Seed.
static func isolate(main: Node) -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "/saves")
	for f in DirAccess.get_files_at(DIR + "/saves"):
		DirAccess.remove_absolute(DIR + "/saves/" + f)
	main.settings_path = DIR + "/settings.cfg"
	main.saves_dir = DIR + "/saves"
	main.game_seed = 11
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			main.game_seed = int(a.get_slice("=", 1))


## Nach main._ready: Erfolge und Namen nicht in die echten Dateien.
static func redirect_files() -> void:
	SteamLayer.path = DIR + "/achievements.cfg"
	SteamLayer.reset()
	PlayerStats.path = DIR + "/statistik.cfg"
	PlayerStats.reset()
	PlayerNames.path = ""
var _seed := 11
var _save_at := 20


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.get_slice("=", 1))
		elif a.begins_with("--save-at="):
			_save_at = int(a.get_slice("=", 1))
	_run.call_deferred()


func _fail(msg: String) -> void:
	print("RELEASE_AUTOPLAY FEHLER: ", msg)
	get_tree().quit(1)


func _run() -> void:
	print("RELEASE_AUTOPLAY Start: debug_build=%s, seed=%d, Speichern nach Runde %d" % [OS.is_debug_build(), _seed, _save_at])
	_router = get_tree().root.get_node("InputRouter")
	_main = get_parent()
	await _frames(30)
	if _main.screen() != "menu":
		return _fail("Start nicht im Hauptmenü, sondern %s" % _main.screen())
	_main.start_quick_game(KEYBOARD)
	await _frames(10)
	var gs = _main.get("_game")
	if gs == null:
		return _fail("Schnelles Spiel startet keine Partie")
	print("RELEASE_AUTOPLAY Partie gestartet, Speicherplatz %d, Völker %s" % [gs.save_slot, gs.game.players.map(func(p): return p.people_id)])
	var ok: bool = await _drive(gs, _save_at)
	if not ok:
		return
	var g = gs.game
	if g.phase == Game.Phase.GAME_OVER:
		return _fail("Partie schon vor dem Speichern zu Ende (Runde %d)" % g.turn_number)
	var err: String = gs.save_now()
	if err != "":
		return _fail("Speichern: " + err)
	var hash_before: String = SaveGame.state_hash(g)
	var slot: int = gs.save_slot
	print("RELEASE_AUTOPLAY gespeichert in Runde %d auf Platz %d" % [g.turn_number, slot])
	_main._show_menu()
	await _frames(30)
	if SaveSlots.latest() != slot:
		return _fail("Hauptmenü kennt den Spielstand nicht (latest=%d)" % SaveSlots.latest())
	var menu = _main.get("_menu_layer").get_child(0)
	# „Spiel laden“: Auswahl steht auf dem jüngsten Spielstand; das erste A unten lädt ihn.
	menu._on_main_choice("load")
	await _frames(20)
	if menu.page != "load":
		return _fail("Spiel laden öffnet sich nicht (Seite %s)" % menu.page)
	# „Wer spielt welches Volk?“: Tastatur übernimmt den Menschen.
	for i in 40:
		if _main.screen() == "game":
			break
		_press(&"accept")
		await _frames(5)
	if _main.screen() != "game":
		return _fail("Laden: Partie startet nicht (Bildschirm %s)" % _main.screen())
	gs = _main.get("_game")
	await _frames(10)
	if SaveGame.state_hash(gs.game) != hash_before:
		return _fail("Geladener Stand weicht vom gespeicherten ab")
	print("RELEASE_AUTOPLAY geladen: Runde %d, Stand identisch" % gs.game.turn_number)
	ok = await _drive(gs, 100000)
	if not ok:
		return
	g = gs.game
	if g.phase != Game.Phase.GAME_OVER:
		return _fail("keine Siegerin/kein Sieger nach Runde %d" % g.turn_number)
	var w = g.players[g.winner]
	print("RELEASE_AUTOPLAY OK: Sieg %s (%s) in Runde %d, Punkte %s" % [w.display_name(), "Mensch" if g.winner == 0 else "Computer",
		g.turn_number, range(g.players.size()).map(func(p): return g.total_vp(p))])
	# Nach dem Sieg wie ein Spieler: Siegpause (Brett, „A: Siegtafel“) -> A zeigt die Siegtafel -> A führt zurück.
	if not gs.in_finale():
		return _fail("keine Siegpause nach dem Sieg")
	_press(&"accept")
	await _frames(10)
	if gs.in_finale() or gs.mode != "gameover":
		return _fail("A in der Siegpause zeigt keine Siegtafel")
	# Vorauswahl ist „Revanche“; der letzte Knopf ist „Hauptmenü“. Kurz warten (Sperre gegen versehentliches A).
	await get_tree().create_timer(0.6).timeout
	_press(&"left")
	_press(&"accept")
	for i in 120:
		if _main.screen() in ["lobby", "menu"]:
			break
		await _frames(1)
	# Schnelles Spiel kommt aus dem Hauptmenü und kehrt dorthin zurück (menu_return), sonst die Lobby.
	if _main.screen() not in ["lobby", "menu"]:
		return _fail("A auf der Siegtafel führt nicht zurück (Bildschirm %s)" % _main.screen())
	print("RELEASE_AUTOPLAY Siegpause -> Siegtafel -> %s über den Knopf Hauptmenü" % _main.screen())
	get_tree().quit(0)


## Spielt, bis die Partie vorbei ist oder Runde until_turn erreicht ist (dann im Hauptzug des Menschen).
func _drive(gs, until_turn: int) -> bool:
	gs.bot_delay = 0.0
	var me := Bot.new(_seed)
	var stuck := 0
	var last_sig := ""
	for i in MAX_FRAMES:
		await get_tree().process_frame
		var g = gs.game
		if g.phase == Game.Phase.GAME_OVER:
			return true
		if g.turn_number >= until_turn and g.active == 0 and g.phase == Game.Phase.MAIN and gs.mode == "widget" and gs._widget_bar:
			return true
		match gs.mode:
			"intro":
				_router.pressed.emit(gs.intro_device(), &"accept")
				_router.released.emit(gs.intro_device(), &"accept")
			"board", "rolling", "cover":
				if gs.mode == "board" and gs._board_sel < 0:
					me.step(g)
					gs._advance()
				else:
					_press(&"accept")
			"offer":
				_press(&"back" if i % 3 else &"accept")
			"widget":
				if not gs.is_bot(g.active) or g.phase == Game.Phase.DISCARD:
					me.step(g)
					gs._advance()
		# Hänger erkennen: 30 s Spielzeit ohne jede Änderung am Zustand.
		var sig := "%d|%d|%s|%s" % [g.turn_number, g.phase, gs.mode, SaveGame.state_hash(g)]
		stuck = stuck + 1 if sig == last_sig else 0
		last_sig = sig
		if stuck > 1800 and Engine.get_frames_per_second() > 0:
			_fail("Hänger in Runde %d, Phase %d, Modus %s" % [g.turn_number, g.phase, gs.mode])
			return false
	_fail("Partie nach %d Bildern nicht fertig" % MAX_FRAMES)
	return false


func _press(cmd: StringName) -> void:
	_router.pressed.emit(KEYBOARD, cmd)
	_router.released.emit(KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
