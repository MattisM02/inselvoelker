extends Node
## Bilder aller Menüs und Bestätigungsdialoge nebeneinander (Hauptmenü, Willkommen, Neues Spiel, Online,
## Optionen, Laden, Beenden, Pause samt Unterseiten, Siegtafel), zum Vergleich vorher/nachher.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 --resolution 1280x720
##   res://tools/menues_shots.tscn -- --out=<ordner>   (--kurz: nur bis zur Code-Eingabe, ohne Partie)

## Echte 1080er Bilder: nach „--“ zusätzlich --size=1920x1080 (siehe tools/shot_size.gd).
## Mit --finger (zusammen mit --size, z. B. --size=844x390): Bilder wie mit Finger am Handy.
const ShotSize = preload("res://tools/shot_size.gd")

const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")

var _out := ""
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("menues_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	InputRouter._kinds[0] = "xbox"
	if "--finger" in OS.get_cmdline_user_args():
		# Wie am Handy oder Tablet: Fingergröße der UI für die mit --size gewählte Bildgröße (z. B. 844x390).
		var TouchScale = load("res://scripts/ui/touch_scale.gd")
		TouchScale.force = 1
		TouchScale.window_override = Vector2(ShotSize.wanted())
		InputRouter.set_touch_mode(true)
	_run.call_deferred()


func _menu():
	return _main.get("_menu_layer").get_child(0)


func _run() -> void:
	seed(7)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	var saves := OS.get_user_data_dir().path_join("menues_shots_saves")
	_clear_dir(saves)
	_main.saves_dir = saves
	add_child(_main)
	ShotSize.apply(get_window(), ShotSize.wanted())
	await _frames(45)
	await _shot("01_hauptmenue")
	_menu()._show_welcome()
	await _frames(20)
	await _shot("02_willkommen")
	_menu()._show_main()
	await _frames(10)
	# „Neues Spiel“ öffnet die Modus-Karten; die Tafel dahinter eigens.
	for p in [["new", "03_modus"], ["setup", "03_neues_spiel"], ["online", "04_online"], ["options", "06_optionen"], ["quit", "07_beenden"]]:
		if p[0] == "setup":
			_menu()._show_new()
		else:
			_menu()._on_main_choice(p[0])
		await _frames(40 if p[0] in ["new", "setup"] else 20)
		await _shot(p[1])
		if p[0] == "options":
			# Jeder Bereich der Optionen einmal.
			var o = _menu()._widget
			for g in range(1, o._groups.size()):
				o.handle(&"rb")
				await _frames(6)
				await _shot("06_optionen_%s" % o._groups[g].id)
		_menu()._show_main()
		await _frames(10)
	_menu()._show_online()
	await _frames(5)
	_menu()._show_host()
	await _frames(20)
	await _shot("05a_online_hosten")
	_menu().show_join()
	await _frames(20)
	await _shot("05b_online_beitreten")
	# Code halb und ganz getippt: Felder, nächstes Feld, „Verbinden“ als Hauptknopf.
	_menu()._widget.type("K7P")
	await _frames(5)
	await _shot("05c_online_beitreten_halb")
	_menu()._widget.type("2QX")
	await _frames(5)
	await _shot("05d_online_beitreten_voll")
	if "--kurz" in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	_menu()._show_main()
	await _frames(10)
	# Partie mit drei Computern: Pause und ihre Unterseiten.
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast"})
	await _frames(30)
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	var me := Bot.new(3)
	for i in 20000:
		await get_tree().process_frame
		var g = gs.game
		if g.turn_number >= 6 and g.active == 0 and g.phase == Game.Phase.MAIN and gs.mode == "widget" and gs._widget_bar:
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
	await _frames(60)
	_press(&"start")
	await _frames(30)
	await _shot("10_pause")
	var pm = gs.pause_menu
	if pm != null:
		pm.show_confirm()
		await _frames(20)
		await _shot("11_pause_hauptmenue")
		if not pm.resign_seats.is_empty():
			pm.show_resign_confirm(int(pm.resign_seats[0].seat))
			await _frames(20)
			await _shot("12_pause_aufgeben")
		pm.leave_choice = true
		pm.resign_seats = [{"seat": 0, "name": "Spieler 1"}]
		pm.show_resign_confirm(0)
		await _frames(20)
		await _shot("13_pause_verlaesst")
		pm.show_options()
		await _frames(20)
		await _shot("14_pause_optionen")
		pm.show_main()
		await _frames(5)
		_press(&"start")
		await _frames(20)
	# Siegtafel (nur Anzeige).
	var full := _simulate(gs.game)
	var opts := {"humans": [full[0].winner], "choices": ["rematch", "lobby", "menu"], "unlocked": []}
	gs.hud.show_victory(full[0], full[0].winner, "", full[1], opts)
	gs.hud.overlay_keys(gs._kind_for(), "Links/Rechts: wählen · A: bestätigen")
	await _frames(60)
	await _shot("15_sieg")
	print("menues_shots: speichern ", gs.save_now())
	_main._show_menu()
	await _frames(40)
	_menu()._on_main_choice("load")
	await _frames(30)
	await _shot("08_laden")
	_menu()._widget.handle(&"x")
	await _frames(20)
	await _shot("09_laden_loeschen")
	_clear_dir(saves)
	get_tree().quit()


func _simulate(g) -> Array:
	var s := Game.new()
	s.setup(Game.load_config("res://data/balance.json"), g.players.map(func(p): return p.people_id), 5)
	for i in 4:
		s.players[i].player_name = "Spieler 1" if i == 0 else "Computer"
	var st := {"rolls": range(13).map(func(_i): return 0), "gained": [0, 0, 0, 0], "vp": []}
	s.event.connect(func(kind, d):
		if kind == "rolled":
			st.rolls[int(d.sum)] += 1
		elif kind in ["turn", "win"]:
			st.vp.append([s.turn_number] + range(4).map(func(i): return s.total_vp(i))))
	var b := Bot.new(5, Bot.load_weights())
	for i in 100000:
		if s.phase == Game.Phase.GAME_OVER:
			break
		b.step(s)
	return [s, st]


func _clear_dir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	if ShotSize.apply(get_window(), ShotSize.wanted()):
		for i in 3:
			await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s.png" % name)
	img.save_png(path)
	print("menues_shots: ", path)
