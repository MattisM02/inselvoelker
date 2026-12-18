extends Node
## Bild des Handelshafens auf der Hauptinsel im Testmodus Archipel (braucht ein Fenster, nicht --headless):
##   godot --path . --resolution 1280x720 res://tools/hafen_shot.tscn --audio-driver Dummy -- --out=../entwuerfe [--seed=7]
## Deckt die Hauptinsel auf, fährt die Kamera an den Hafen und speichert archipel_hafen.png
## und archipel_hafen_handel.png (Dorf am Hafen, Handelsfenster).

var _out := "entwuerfe"
var _seed := 7
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = _seed
	_main.settings_path = ""
	_main.saves_dir = "user://hafen_shot_saves"
	add_child(_main)
	await _frames(30)
	var seats := [
		{"device": InputRouter.KEYBOARD, "people": "bergvolk", "bot": false, "name": "Mattis"},
		{"device": -10, "people": "handelsliga", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "seefahrerbund", "bot": true, "name": "", "level": "medium"},
	]
	_main._start_game(seats, {"mode": "archipel", "speed": "normal"})
	await _frames(60)
	var screen = _main._game
	var g = screen.game
	var tp: Dictionary = g.board.trade_port
	print("Hafen: Kante %d, Rohstoff %d, Kurs %d:1" % [tp.edge, tp.resource, tp.rate])
	# Hauptinsel aufdecken (wie ein Schiff, das dort ankommt); die Meldung nennt den Hafen.
	g._reveal(0, int(tp.vertices[0]), true, 1)
	screen._refresh()
	var a: Vector2 = g.board.vertices[int(tp.vertices[0])].pos
	var b: Vector2 = g.board.vertices[int(tp.vertices[1])].pos
	var mid := (a + b) * 0.5
	screen.view.zoom_by(0.4 - screen.view.zoom())
	screen.view.set_focus(Vector3(mid.x, 0.0, mid.y))
	await _frames(90)
	await _shot("archipel_hafen")
	# Dorf am Hafen und Handelsfenster mit dem Hafenkurs.
	g.village[int(tp.vertices[0])] = 0
	g.current = 0
	g.phase = g.Phase.MAIN
	for r in g.RAW:
		g.players[0].stock[r] = 5
	screen._refresh()
	screen._open_trade()
	await _frames(40)
	await _shot("archipel_hafen_handel")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("Bild: ", path)
