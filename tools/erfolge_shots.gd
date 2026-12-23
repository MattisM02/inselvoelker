extends "res://tools/ui_shots.gd"
## Erfolge prüfen: Liste (oben und ganz unten gescrollt) und die Meldung beim Freischalten mitten in einer
## Partie, klassisch und im Archipel. Aufruf wie ui_shots (mit Fenster, --screen 1):
##   godot --path . res://tools/erfolge_shots.tscn --audio-driver Dummy --screen 1 -- --out=<ordner> [--size=1280x720]


func _run() -> void:
	seed(7)
	load("res://scripts/ui/main_menu.gd").force_dev = true
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	add_child(_main)
	_apply_size()
	await _frames(45)
	var SL = load("res://scripts/platform/steam.gd")
	SL.reset()
	for id in ["FINISH_GAME", "FIRST_WIN", "TUTORIAL", "WIN_BERGVOLK", "FIRST_CITY", "MONOPOLY_BIG", "FAST_WIN"]:
		SL.unlock(id)
	_main.toast.queue.clear()
	var menu = _main.get("_menu_layer").get_child(0)
	menu._show_achievements()
	await _frames(30)
	await _shot("erfolge_oben")
	for k in 30:
		menu._widget.handle(&"down")
	await _frames(30)
	await _shot("erfolge_unten")
	_press(&"back")
	_press(&"back")
	await _frames(20)
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast"})
	await _frames(120)
	await _shot("partie_wer_spielt_mit")
	SL.unlock("LONGEST_ROAD")
	await _frames(40)
	await _shot("meldung_ueber_tafel")
	await _frames(300)
	_press(&"accept")
	# Bis Spieler 1 am Zug ist und würfeln kann (Computer ziehen schnell).
	var gs = _main.get("_game")
	for i in 1200:
		await _frames(5)
		if gs.game != null and gs.game.active == 0 and int(gs.game.phase) == int(gs.game.Phase.ROLL) and gs.game.turn_number > 0:
			break
		_press(&"accept")
	await _frames(60)
	await _shot("partie_ohne_meldung")
	SL.unlock("STORM")
	await _frames(40)
	await _shot("meldung_wartet_auf_tafel")
	_press(&"accept")
	await _frames(50)
	await _shot("meldung_wartet_auf_band")
	# Würfeln: Das Band „würfelt“ geht, die Meldung erscheint.
	_press(&"accept")
	var i := 0
	while i < 400 and _main.toast.current == "":
		await _frames(2)
		i += 1
	print("erfolge_shots: Meldung nach %d Bildern: %s" % [i * 2, _main.toast.current])
	await _frames(25)
	await _shot("meldung_klassisch")
	SL.reset()
	get_tree().quit()
