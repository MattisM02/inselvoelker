extends Node
## Bildfolge Klau-Minispiel (K-05): Gegner wählen, verdeckter Fächer, Karte wählen, Karte wird gezogen, Ergebnis.
## Aufruf (mit Fenster): godot --path . --resolution 1280x720 --screen 1 res://tools/klau_shots.tscn -- --out=<ordner>

const GameScreen = preload("res://scripts/game/game_screen.gd")
const Game = preload("res://scripts/core/game.gd")

var _out := ""
var _gs


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("klau_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_gs = GameScreen.new()
	add_child(_gs)
	var seats: Array = []
	for i in 4:
		seats.append({"device": 100 + i, "people": ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"][i], "bot": i > 0})
	_gs.start(seats, {"board": "standard", "start_roll": false}, 7)
	_run.call_deferred()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out.path_join("%s.png" % name)
	get_viewport().get_texture().get_image().save_png(path)
	print("klau_shots: ", path)


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(100, cmd)
	InputRouter.released.emit(100, cmd)


func _run() -> void:
	var g = _gs.game
	await _wait(0.6)
	while g.phase == Game.Phase.SETUP_SETTLEMENT or g.phase == Game.Phase.SETUP_ROAD:
		if g.phase == Game.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
		else:
			g.place_setup_road(g.valid_road_spots(g.active)[0])
	g.players[1].res = [2, 1, 3, 0, 1]
	g.players[2].res = [1, 0, 1, 2, 0]
	g.active = 0
	g.turn_number = 5
	g.return_phase = Game.Phase.MAIN
	g.steal_candidates = [1, 2]
	g.phase = Game.Phase.STEAL
	_gs.revealed_for = 0
	_gs._advance()
	await _wait(1.0)
	await _shot("1_gegner_waehlen")
	_press(&"accept")
	await _wait(0.6)
	await _shot("2_faecher")
	_press(&"right")
	_press(&"right")
	await _wait(0.3)
	await _shot("3_karte_gewaehlt")
	_press(&"accept")
	await _wait(0.25)
	await _shot("4_karte_wird_gezogen")
	await _wait(1.0)
	await _shot("5_ergebnis")
	get_tree().quit()
