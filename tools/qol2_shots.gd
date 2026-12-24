extends Node
## Bilder für QoL Teil 2: Online-Lobby des Hosts (Häkchen am Code gleich nach dem Kopieren und danach),
## Pausemenü mit „Neu starten“ und „Spiel beenden“ samt beiden Sicherheitsfragen.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 res://tools/qol2_shots.tscn --
##   --out=<ordner> [--prefix=qol2] [--size=1280x720] [--lang=en]

const OnlineSession = preload("res://scripts/net/online_session.gd")

var _out := ""
var _prefix := "qol2"
var _size := Vector2i(1280, 720)
var _lang := ""
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--prefix="):
			_prefix = v
		elif a.begins_with("--lang="):
			_lang = v
		elif a.begins_with("--size="):
			_size = Vector2i(int(v.get_slice("x", 0)), int(v.get_slice("x", 1)))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("qol2_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	seed(7)
	OnlineSession.internet_enabled = false
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = OS.get_user_data_dir().path_join("qol2_shots_saves_%d" % Time.get_ticks_msec())
	add_child(_main)
	load("res://tools/shot_size.gd").apply(get_window(), _size)
	if _lang != "":
		preload("res://scripts/core/i18n.gd").apply(_lang)
	await _frames(45)
	# Online hosten: Tafel „Modus und Brett“, dann Weiter.
	_main.get("_menu_layer").get_child(0)._on_main_choice("online")
	await _frames(5)
	_press(&"accept")
	await _frames(20)
	_press(&"accept")
	await _frames(40)
	await _shot("lobby_kopiert")
	await get_tree().create_timer(3.5).timeout
	await _shot("lobby_danach")
	_main._show_menu()
	await _frames(30)
	_main.start_quick_game(InputRouter.KEYBOARD)
	await get_tree().create_timer(6.0).timeout
	var gs = _main.get("_game")
	gs.open_pause(InputRouter.KEYBOARD)
	await _frames(30)
	await _shot("pause")
	gs.pause_menu.show_main("restart")
	await _frames(10)
	await _shot("pause_neu_starten_gewaehlt")
	gs.pause_menu.show_restart_confirm()
	await _frames(20)
	await _shot("frage_neu_starten")
	gs.pause_menu.show_exit_confirm()
	await _frames(20)
	await _shot("frage_beenden")
	get_tree().quit()


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s_%s.png" % [_prefix, name])
	img.save_png(path)
	print("qol2_shots: ", path)
