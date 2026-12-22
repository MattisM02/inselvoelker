extends Node
## Aufnahme (mit Fenster): Online-Lobby des Hosts mit Knopf „Kopieren“ neben dem Code, einmal ruhig, einmal mit
## Rückmeldung „Kopiert ✓“. Treffpunkt nachgebaut (tests/fake_services.gd), keine Adresse, Beispielcode.
## Aufruf: godot --path . --resolution 1920x1080 --audio-driver Dummy --screen 1 res://tools/kopieren_shot.tscn -- --out=<ordner>

const Fake = preload("res://tests/fake_services.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")

const BOARD_PORT := 24872

var _out := "user://kopieren_shot"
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
	_board.start(BOARD_PORT)
	var main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	add_child(main)
	await _frames(30)
	main._host_online(-1)
	for i in 600:
		await _frames(1)
		if main.online().meet_online() and not main.online().meet_failed():
			break
	await _frames(30)
	await _shot("kopieren")
	InputRouter.pressed.emit(InputRouter.KEYBOARD, &"lt")
	await _frames(6)
	await _shot("kopiert")
	print("KOPIEREN_SHOT fertig: ", _out)
	_board.stop()
	Audio.quit_game(0)


func _frames(n: int) -> void:
	for i in n:
		_board.poll()
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
