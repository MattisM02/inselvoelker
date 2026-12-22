extends Node
## Bildfolge „Würfeln durch Gedrückthalten“ (K-04): schwebend, in der Hand geschüttelt (kurz und lange gehalten),
## dann ein kräftiger Wurf im Flug.
## Aufruf (mit Fenster): godot --path . --resolution 1280x720 --screen 1 res://tools/wuerfel_shots.tscn -- --out=<ordner>

const GameScreen = preload("res://scripts/game/game_screen.gd")
const Game = preload("res://scripts/core/game.gd")

var _out := ""
var _gs


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("wuerfel_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_gs = GameScreen.new()
	add_child(_gs)
	var seats: Array = []
	for i in 4:
		seats.append({"device": 100 + i, "people": ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"][i]})
	_gs.start(seats, {"board": "standard", "start_roll": false}, 7)
	_run.call_deferred()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out.path_join("%s.png" % name)
	get_viewport().get_texture().get_image().save_png(path)
	print("wuerfel_shots: ", path)


func _run() -> void:
	var g = _gs.game
	await _wait(0.6)
	while g.phase == Game.Phase.SETUP_SETTLEMENT or g.phase == Game.Phase.SETUP_ROAD:
		if g.phase == Game.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
		else:
			g.place_setup_road(g.valid_road_spots(g.active)[0])
	_gs.revealed_for = g.active
	_gs._advance()
	for i in 600:
		if _gs.mode == "rolling":
			break
		await get_tree().process_frame
	await _wait(1.5)
	await _shot("1_vorher_schweben")
	_gs._hand.grab(100 + g.active)
	await _wait(0.25)
	await _shot("2_halten_kurz")
	await _wait(1.1)
	await _shot("3_halten_kraeftig")
	_gs._throw(_gs._hand.release(100 + g.active, &"accept"))
	await _wait(0.22)
	await _shot("4_kraeftiger_wurf_flug")
	await _wait(0.25)
	await _shot("5_kraeftiger_wurf_sprung")
	await _wait(1.2)
	await _shot("6_gelandet")
	get_tree().quit()
