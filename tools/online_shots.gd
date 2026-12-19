extends Node
## Aufnahmen zum Online-Spiel mit dem kurzen Code (mit Fenster): Lobby des Hosts mit der Code-Tafel in ihren
## Zuständen und die Code-Eingabe des Gastes. Der Treffpunkt ist nachgebaut (tests/fake_services.gd); nichts
## geht ins Internet. Der gezeigte Code ist ein Beispiel.
## Aufruf: godot --path . --resolution 1280x720 --audio-driver Dummy res://tools/online_shots.tscn -- --out=<ordner>

const Fake = preload("res://tests/fake_services.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")

const BOARD_PORT := 24871

var _out := "user://online_shots"
var _board := Fake.Board.new()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	OnlineSession.bind_address = "127.0.0.1"
	OnlineSession.upnp_enabled = false
	OnlineSession.stun_servers = []
	OnlineSession.meet_servers = ["http://127.0.0.1:%d" % BOARD_PORT]
	MainMenu.online_enabled = true
	var main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	add_child(main)
	await _frames(30)
	# Host: Der Treffpunkt antwortet noch nicht.
	main._host_online(-1)
	await _frames(40)
	await _shot("01_host_code_wird_freigeschaltet")
	# Der Treffpunkt steht: Der Code gilt.
	_board.start(BOARD_PORT)
	for i in 600:
		await _frames(1)
		if main.online().meet_online() and not main.online().meet_failed():
			break
	await _frames(20)
	await _shot("02_host_code_gilt")
	var code: String = main.online().code()
	# Der Treffpunkt fällt aus.
	_board.stop()
	for i in 900:
		await _frames(1)
		if main.online().meet_failed():
			break
	await _frames(20)
	await _shot("03_host_treffpunkt_nicht_erreichbar")
	# Gast: Code-Eingabe leer, mit Code, und die Meldung, wenn unter dem Code kein Spiel offen ist.
	main._show_menu()
	await _frames(20)
	var menu = main._menu_layer.get_child(0)
	menu.show_join("", "")
	await _frames(20)
	await _shot("04_gast_code_eingabe_leer")
	menu._widget.type(code)
	await _frames(10)
	await _shot("05_gast_code_eingegeben")
	menu.show_join(code, OnlineSession.WHY_NOBODY)
	await _frames(20)
	await _shot("06_gast_kein_spiel_unter_dem_code")
	menu.show_join(code, OnlineSession.WHY_NO_PATH)
	await _frames(20)
	await _shot("07_gast_anschluesse_passen_nicht")
	print("ONLINE_SHOTS fertig: ", _out)
	Audio.quit_game(0)


func _frames(n: int) -> void:
	for i in n:
		_board.poll()
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
