extends Node
## Bilder des Handels unter Spielern im Aufbau (ein Mensch, drei Computer). Aufruf mit Fenster: -- --out=<ordner>
const BScreen = preload("res://scripts/aufbau/b_screen.gd")
const BSave = preload("res://scripts/aufbau/b_save.gd")
const Res = preload("res://scripts/core/res.gd")

func _ready() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	BSave.dir = ""
	var scr = BScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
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
	# Die Computer ruhen, damit die Angebote der Bilder feststehen.
	scr.bots.clear()
	for p in 4:
		g.command(p, "withdraw", [])
		g.players[p].res = [3, 2, 1, 2, 1]
	g.command(1, "offer", [Res.BRICK, Res.WOOD])
	g.command(3, "offer", [Res.WOOL, Res.ORE])
	await _shot(out, "handel_angebote")
	InputRouter.pressed.emit(-1, &"lt")
	scr.hud.trade_give = Res.WOOD
	scr.hud.trade_get = Res.GRAIN
	scr.hud.trade_row = 2
	scr.hud.trade_slot = 0
	await _shot(out, "handel_tafel")
	InputRouter.pressed.emit(-1, &"accept")
	await _shot(out, "handel_eigenes_angebot")
	InputRouter.pressed.emit(-1, &"right")
	InputRouter.pressed.emit(-1, &"accept")
	await _shot(out, "handel_flug", 4)
	get_tree().quit()


func _shot(out: String, name: String, wait := 20) -> void:
	for i in wait:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
