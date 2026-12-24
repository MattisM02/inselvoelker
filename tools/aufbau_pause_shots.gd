extends Node
## Bild des Pausemenüs im Aufbau (ein Mensch, drei Computer). Aufruf mit Fenster: -- --out=<ordner>
const BScreen = preload("res://scripts/aufbau/b_screen.gd")
const BSave = preload("res://scripts/aufbau/b_save.gd")

func _ready() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	BSave.dir = out.path_join("saves")
	var scr = BScreen.new()
	scr.settings = {"bot_speed": "very_fast", "reduce_motion": false}
	add_child(scr)
	scr.rematch_requested.connect(func(): pass)
	var ids := ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"]
	var seats: Array = []
	for i in 4:
		seats.append({"device": -10 if i > 0 else -1, "people": ids[i], "bot": i > 0, "name": "" if i > 0 else "Mattis"})
	scr.start(seats, {"board": "standard"}, 7)
	var g = scr.game
	var bot = load("res://scripts/aufbau/b_bot.gd").new(g, 0, "medium")
	while g.phase == "setup":
		var p: int = g.setup_player()
		var c: Array = (bot if p == 0 else scr.bots[p]).setup_choice()
		g.setup_place(p, int(c[0]), int(c[1]))
	scr.mode = "play"
	for i in 240:
		await get_tree().process_frame
	InputRouter.pressed.emit(-1, &"start")
	for i in 30:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.path_join("pause.png"))
	for n in 3:
		InputRouter.pressed.emit(-1, &"down")
	InputRouter.pressed.emit(-1, &"accept")
	for i in 30:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.path_join("pause_gespeichert.png"))
	InputRouter.pressed.emit(-1, &"up")
	InputRouter.pressed.emit(-1, &"up")
	InputRouter.pressed.emit(-1, &"accept")
	for i in 30:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.path_join("pause_regeln.png"))
	get_tree().quit()
