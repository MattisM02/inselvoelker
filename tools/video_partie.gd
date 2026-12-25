extends "res://tools/maus_partie.gd"
## Aufnahme für ein Vorführvideo (Movie Maker, mit Ton): Hauptmenü → „Neues Spiel“ → Lobby (Völker
## durchblättern) → Kameraflug ins Spiel → Partie per Maus bis zum Sieg mit Siegfeier.
## Für ein kurzes Video bekommt der Mensch ab seinem 2. Zug Rohstoffe geschenkt, sein 2. Wurf ist eine 7;
## Computerzüge laufen beschleunigt. Schnittmarken: Zeilen „VIDEO_MARK <name> <bild>“ (Bildnummer im Film).
## Start (mit Ton, ohne --audio-driver Dummy):
##   Godot --path . --resolution 1920x1080 --fixed-fps 30 --write-movie <datei.avi> res://tools/video_partie.tscn --
##     [--seed=N] [--ai_speed=4.0]

const InputRouterC = preload("res://scripts/autoload/input_router.gd")
const TestSetupC = preload("res://scripts/ui/test_setup.gd")

var _ai_speed := 4.0
var _gift_turn := -1
var _seven_done := false
var _marked := {}
var _over_frame := -1
var _my_turns := 0
var _my_turn_seen := -1


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--seed="):
			_seed = int(v)
		elif a.begins_with("--ai_speed="):
			_ai_speed = float(v)
	_out = OS.get_user_data_dir().path_join("video_partie")
	DirAccess.make_dir_recursive_absolute(_out)
	_tag = "video"
	_run.call_deferred()


func _mark(name: String) -> void:
	if _marked.has(name):
		return
	_marked[name] = true
	print("VIDEO_MARK %s %d" % [name, Engine.get_process_frames()])


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = _seed
	_main.settings_path = ""
	_main.fly_in = 1
	add_child(_main)
	for i in 600:
		if _main.screen() == "menu":
			break
		await frames(1)
	_mark("menu")
	await frames(150)
	var menu = _main.get("_menu_layer").get_child(0)
	var MainMenu = load("res://scripts/ui/main_menu.gd")
	var ids: Array = MainMenu.items().map(func(it): return it.id)
	await click(center(menu._buttons[ids.find("new")]))
	await frames(40)
	_mark("new")
	if menu.page == "mode":
		# Modus-Karten: die erste Karte (Klassisch) anklicken.
		await click(center(menu._widget._cards[0]))
		await frames(40)
	if menu.page == "new":
		var page = menu._widget
		await click(center(page._list.get_child(page.rows.find("start"))))
	for i in 120:
		if _main.get("_lobby_layer") != null and is_instance_valid(_main.get("_lobby_layer")):
			break
		await frames(1)
	await frames(30)
	_mark("lobby")
	var lobby = _main.get("_lobby_layer").get_child(0)
	await frames(75)
	# Völker durchblättern: jedes Volk mit seiner Beschreibung kurz zeigen.
	for k in 3:
		lobby.handle_pressed(InputRouterC.KEYBOARD, &"right")
		await frames(60)
	var people := ""
	if lobby._seats.size() > 0:
		people = str(lobby._people_ids[lobby._seats[0].idx])
	var built: Array = TestSetupC.build(InputRouterC.KEYBOARD, {"mode": "bots", "opponents": 3, "people": people, "board": "standard", "name": "Mattis"})
	for s in built[0]:
		if s.bot:
			s["level"] = "medium"
	var options: Dictionary = built[1]
	options.test = false
	options.speed = "fast"
	options.hold_to_show = false
	_main._start_game(built[0], options)
	for i in 600:
		if _main.screen() == "game":
			break
		await frames(1)
	_mark("game")
	_gs = _main.get("_game")
	var frame := 0
	while frame < 60000:
		frame += 1
		await frames(1)
		var g = _gs.game
		if g.phase == P.GAME_OVER:
			Engine.time_scale = 1.0
			if _over_frame < 0:
				_over_frame = frame
				_mark("sieg")
			if frame - _over_frame > 600:
				break
			continue
		_pace()
		await _step()
	Engine.time_scale = 1.0
	var g2 = _gs.game
	_finish("OK: Sieger %s nach %d Zügen, Mensch %d SP, Befunde %d" % [g2.players[g2.winner].display_name() if g2.winner >= 0 else "-", g2.turn_number, g2.total_vp(0), _errors.size()])


## Tempo: Computerzüge schnell, eigene Züge in Echtzeit; Geschenk und erzwungene 7 im eigenen Zug.
func _pace() -> void:
	var g = _gs.game
	var mine: bool = not _gs.is_ai(g.active)
	Engine.time_scale = 1.0 if mine else _ai_speed
	if not mine or g.phase != P.ROLL:
		return
	if g.turn_number != _my_turn_seen:
		_my_turn_seen = g.turn_number
		_my_turns += 1
		_mark("eigener_zug_%d" % _my_turns)
	if _gs.mode == "rolling" and _my_turns >= 2 and not _seven_done:
		_gs.forced_roll = 7
		_seven_done = true
		_mark("sieben")
	elif _gs.mode == "rolling" and _my_turns >= 3 and _gift_turn != g.turn_number:
		_gift_turn = g.turn_number
		var p = g.players[g.active]
		for r in 5:
			p.res[r] += 3
		_gs._refresh()


## Siegfeier ungestört laufen lassen: auf der Siegtafel nicht klicken.
func _step() -> void:
	if _gs.mode == "gameover":
		return
	if _gs.mode == "widget" and is_instance_valid(_gs._widget) and _gs._widget.get_script().resource_path.get_file() == "trade_panel.gd":
		_mark("handel_%d" % _my_turns)
		await frames(20)
	await super._step()


## Movie Maker rendert langsamer als Echtzeit: die Hänger-Erkennung (Wanduhr) würde grundlos zurückklicken.
func _watch() -> bool:
	return false
