extends Node
## Bilder zu den QoL-Verbesserungen (24.12.2026): Hauptmenü mit „Fortsetzen“, Abwurf bei 7 mit Vorschlag,
## „Online beitreten“ mit dem kopierten Code. Eigener Speicherordner, echte Spielstände bleiben unberührt.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 --resolution 1280x720 res://tools/qol_shots.tscn -- --out=<ordner>

const SaveSlots = preload("res://scripts/core/save_slots.gd")
const Game = preload("res://scripts/core/game.gd")
const CodeEntry = preload("res://scripts/ui/code_entry.gd")
const KB := -1

var _out := ""
var _main: Node
var _dir := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("qol_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_dir = "user://qol_shots_%d" % OS.get_process_id()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	_main.saves_dir = _dir
	_main.game_seed = 7
	add_child(_main)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(screen: String) -> void:
	for i in 900:
		if _main.screen() == screen:
			return
		await get_tree().process_frame


func _run() -> void:
	await _frames(40)
	_main.settings["bot_speed"] = "very_fast"
	_main.start_quick_game(KB)
	await _wait("game")
	await _frames(30)
	var gs = _main.get("_game")
	gs.save_now()
	_main._show_menu()
	await _frames(50)
	_shot("1_hauptmenue_fortsetzen")
	InputRouter.pressed.emit(KB, &"accept")  # Fortsetzen: ein Druck, ohne Platzwahl
	await _wait("game")
	await _frames(60)
	_shot("2_fortsetzen_direkt_in_der_partie")
	# Abwurf bei 7: Vorschlag ist schon eingestellt.
	gs = _main.get("_game")
	for k in 4:
		if gs.mode in ["intro", "cover", "summary", "start_wait"]:
			InputRouter.pressed.emit(KB, &"accept")
		await _frames(30)
	var g = gs.game
	var me: int = gs.single_human()
	g.players[me].res = [5, 2, 1, 1, 0]
	g.active = me
	g.phase = Game.Phase.DISCARD
	g.discard_needed = {me: 4}
	g.discard_queue = [me]
	g.return_phase = Game.Phase.MAIN
	gs.hud.hide_overlay()
	gs._set_widget(null)
	gs._advance()
	await _frames(40)
	_shot("3_abwurf_vorschlag")
	# Online beitreten: Der kopierte Code steht schon da.
	CodeEntry.test_clipboard = "Komm rein: K7P-2QX"
	_main._show_menu()
	await _frames(40)
	_main.get("_menu_layer").get_child(0).show_join()
	await _frames(40)
	_shot("4_beitreten_code_steht_da")
	for s in range(1, SaveSlots.SLOTS + 1):
		SaveSlots.delete(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_dir))
	get_tree().quit()


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s.png" % name)
	img.save_png(path)
	print("qol_shots: ", path)
