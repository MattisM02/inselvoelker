extends Node
## Live-Probe Online-Zeiger: zwei Instanzen mit Fenster (Host und Gast, zwei Computer), klassisches Spiel.
## Sobald ein Mensch einen Bauplatz wählt, fährt er über ein paar Ecken; die andere Instanz fotografiert ihr
## Brett mit seinem Zeiger (Volksfarbe, durchsichtig, Namensschild) nach <out>/gegner_zeiger.png.
## Aufruf: godot --path . --audio-driver Dummy --screen 1 res://tools/zeiger_live.tscn -- --out=<ordner>

const OnlineSession = preload("res://scripts/net/online_session.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const TestSaves = preload("res://tests/test_saves.gd")

const KEYBOARD := -1
var _out := ""
var _code := ""
var _role := "host"
var main
var router: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="): _out = v
		elif a.begins_with("--code="):
			_code = v
			_role = "guest"
	OnlineSession.internet_enabled = false
	DirAccess.make_dir_recursive_absolute(_out)
	MainMenu.online_enabled = true
	Engine.time_scale = 3.0
	router = get_tree().root.get_node_or_null("InputRouter")
	main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	main.saves_dir = TestSaves.isolate("zeiger_live_%s_%d" % [_role, OS.get_process_id()])
	add_child(main)
	await frames(10)
	var ok: bool = (await run_host()) if _role == "host" else (await run_guest())
	print("ERGEBNIS ", _role, ": ", "OK" if ok else "FEHLER")
	await frames(5)
	get_tree().quit(0 if ok else 1)


func run_host() -> bool:
	main._host_online(KEYBOARD)
	var s = main.online()
	if s == null or not await wait_for(func(): return s.code() != "", 15000):
		return false
	var pid := OS.create_process(OS.get_executable_path(), ["--screen", "1", "--audio-driver", "Dummy", "--path",
		ProjectSettings.globalize_path("res://"), "res://tools/zeiger_live.tscn", "--", "--code=" + s.code(), "--out=" + _out])
	if not await wait_for(func(): return lobby() != null and lobby().asking() != "", 60000):
		return false
	press(&"accept")
	var lb = lobby()
	if not await wait_for(func(): return lb._seats.size() == 2, 30000):
		return false
	press(&"accept")
	press(&"x")
	press(&"x")
	await wait_for(func(): return is_instance_valid(main._game) or (lb._seats.size() == 4 and lb._humans_ready()), 60000)
	if not is_instance_valid(main._game):
		press(&"start")
	if not await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null, 30000):
		return false
	var ok := await play(main._game)
	await wait_for(func(): return false, 3000)
	OS.kill(pid)
	return ok


func run_guest() -> bool:
	main._show_menu()
	await frames(3)
	main._join_online(KEYBOARD, _code)
	if not await wait_for(func(): return lobby() != null and lobby().net_role == "guest", 30000):
		return false
	var lb = lobby()
	await wait_for(func(): return lb._net_seat_mine() >= 0, 10000)
	press(&"accept")
	if not await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null, 60000):
		return false
	return await play(main._game)


## Bedienen bis zur ersten Platzwahl eines Menschen: Wer wählt, fährt über Ecken; wer zusieht, fotografiert.
func play(gs) -> bool:
	var flag := _out.path_join("zeiger_fertig.txt")
	var until := Time.get_ticks_msec() + 180000
	var pointed := false
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		if not is_instance_valid(gs):
			return false
		if FileAccess.file_exists(flag):
			return true
		var marks: Dictionary = gs.view.peer_marks() if gs.view != null else {}
		if not marks.is_empty():
			await wait_for(func(): return false, 900)
			get_viewport().get_texture().get_image().save_png(_out.path_join("gegner_zeiger.png"))
			var f := FileAccess.open(flag, FileAccess.WRITE)
			f.store_string("%s sieht Platz %s" % [_role, str(gs.view.peer_marks())])
			f.close()
			print(_role, ": Zeiger gesehen ", gs.view.peer_marks())
			return true
		var local: bool = gs.mode_player >= 0 and not gs.is_bot(gs.mode_player) and (gs.net_client == null or gs.mode_player == gs.net_seat)
		match gs.mode:
			"intro":
				router.pressed.emit(gs.intro_device(), &"accept")
				router.released.emit(gs.intro_device(), &"accept")
			"rolling", "cover":
				if local:
					press(&"accept")
			"board":
				if local and not pointed:
					pointed = true
					for k in 4:
						press(&"right" if k % 2 == 0 else &"down")
						await wait_for(func(): return false, 500)
	return false


func press(cmd: StringName) -> void:
	router.pressed.emit(KEYBOARD, cmd)
	router.released.emit(KEYBOARD, cmd)


func lobby():
	var l = main.get("_lobby_layer")
	return l.get_child(0) if l != null and l.get_child_count() > 0 else null


func frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func wait_for(cond: Callable, ms := 5000) -> bool:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()
