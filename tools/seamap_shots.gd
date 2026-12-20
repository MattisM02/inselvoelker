extends Node
## Bilder der Seekarte im Archipel-Modus (braucht ein Fenster, nicht --headless):
##   godot --path . --resolution 1280x720 --audio-driver Dummy res://tools/seamap_shots.tscn -- --out=<Ordner>
##     [--people=seefahrerbund] [--lang=en] [--text=130] [--tag=_en]
## Als Video (nur Ablauf, ohne Bilder): vor der Szene --write-movie <Datei>.avi --fixed-fps 30, dahinter --film.

const I18n = preload("res://scripts/core/i18n.gd")
const AScreen = preload("res://scripts/archipel/a_screen.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

var _out := "entwuerfe/seekarte"
var _people := "seefahrerbund"
var _tag := ""
var _film := false
var _screen


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--people="):
			_people = a.trim_prefix("--people=")
		elif a.begins_with("--tag="):
			_tag = a.trim_prefix("--tag=")
		elif a.begins_with("--lang="):
			I18n.apply(a.trim_prefix("--lang="))
		elif a.begins_with("--text="):
			UITheme.text_scale = float(a.trim_prefix("--text=")) / 100.0
		elif a == "--film":
			_film = true
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var seats: Array = [{"device": InputRouter.KEYBOARD, "people": _people, "bot": false, "name": "Mattis"}]
	for people in ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]:
		if people != _people:
			seats.append({"device": -10, "people": people, "bot": true, "name": "", "level": "medium"})
	_screen = AScreen.new()
	add_child(_screen)
	_screen.start(seats, {"mode": "archipel", "test": true}, 7)
	var g: AGame = _screen.game
	var pl: Dictionary = g.players[0]
	# Ausgangslage: eigener Hafen, zwei freie Schiffe, etwas Vorrat, die Ferne teils entdeckt.
	for vi in g.villages_of(0):
		if g.board.vertices[vi].coastal and g.harbors_of(0).is_empty():
			g.harbor[vi] = true
	g._reveal(0, g.harbors_of(0)[0], false)
	pl.ships_free = 2
	pl.stock = [6, 4, 3, 5, 2, 4, 0, 1, 0, 0]
	g._start_main()
	_screen.hud.base.hide_dice_call()
	_screen.show_main()
	await _wait(2.2)
	await _shot("0_vorher")
	_screen.bar.select("ships")
	await _wait(0.8)
	await _shot("1_leiste")
	_press(&"accept")
	if not _film:
		await _wait(0.3)
		await _shot("2_kamerafahrt")
	await _wait(1.6)
	await _shot("3_seekarte")
	for i in 2:
		_press(&"rb")
		await _wait(0.8)
	_press(&"right")
	await _wait(0.6)
	await _shot("4_andere_wahl")
	_press(&"accept")
	await _wait(1.3)
	await _shot("5_schiff_faehrt_los")
	await _wait(3.0)
	for island in pl.routes:
		pl.depots[island] = [3, 0, 2, 0, 0, 0, 0, 0, 0, 0]
	_screen.seamap.rebuild()
	await _wait(0.8)
	await _shot("6_seeweg")
	_press(&"accept")
	await _wait(3.0)
	_press(&"x")
	await _wait(1.0)
	for t in _screen.seamap.targets:
		if t.kind == "cross":
			_screen.seamap.select(int(t.v))
			break
	await _wait(0.8)
	_press(&"accept")
	await _wait(4.5)
	await _shot("7_zwei_seewege")
	pl.stock[AGame.BREAD] = 2
	_screen._refresh()
	await _wait(0.6)
	await _shot("7b_proviant_moeglich")
	_press(&"y")
	await _wait(5.0)
	await _shot("proviant")
	pl.stock[AGame.CLOTH] = 2
	_screen._refresh()
	await _wait(0.6)
	await _shot("7c_segel_moeglich")
	_press(&"lt")
	await _wait(1.5)
	await _shot("7d_segel_gesetzt")
	# Nichts mehr möglich.
	pl.ships_free = 0
	pl.stock = [1, 0, 0, 2, 0, 1, 0, 0, 0, 0]
	_screen._refresh()
	_screen.seamap.rebuild()
	await _wait(1.2)
	await _shot("8_nichts_moeglich")
	_press(&"back")
	await _wait(1.2)
	_press(&"back")
	await _wait(1.2)
	await _shot("9_nachher")
	get_tree().quit()


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func _shot(shot_name: String) -> void:
	if _film:
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(shot_name + _tag + ".png"))
