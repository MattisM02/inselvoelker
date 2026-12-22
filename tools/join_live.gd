extends Node
## Online-Beitritt wie bei echten Spielern: zwei Instanzen des Spiels mit Fenster auf diesem Rechner.
## Der Host hostet über das Menü, der Gast gibt den Code über die echte Code-Eingabe ein – getippt (Kleinbuchstaben
## mit Strich), aus einer Nachricht eingefügt (Strg+V, Gedankenstrich) oder mit der Bildschirmtastatur (Steuerkreuz
## + A) –, der Host nimmt ihn an und startet; beide warten auf die erste Runde.
## Aufruf: godot --path . --audio-driver Dummy --screen 1 res://tools/join_live.tscn -- --how=type|paste|keys
##   --kind=classic|archipel --out=<ordner> [--lan]   (--lan: ohne Internet-Treffpunkt)

const OnlineSession = preload("res://scripts/net/online_session.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const CodeEntry = preload("res://scripts/ui/code_entry.gd")
const TestSaves = preload("res://tests/test_saves.gd")

const KEYBOARD := -1
var _how := "type"
var _kind := "classic"
var _out := ""
var _code := ""
var _role := "host"
var _log: Array = []
var main
var router: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--how="): _how = v
		elif a.begins_with("--kind="): _kind = v
		elif a.begins_with("--out="): _out = v
		elif a.begins_with("--code="):
			_code = v
			_role = "guest"
		elif a == "--lan": OnlineSession.internet_enabled = false
	DirAccess.make_dir_recursive_absolute(_out)
	MainMenu.online_enabled = true
	router = get_tree().root.get_node_or_null("InputRouter")
	main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	main.saves_dir = TestSaves.isolate("join_live_%s_%d" % [_role, OS.get_process_id()])
	add_child(main)
	await frames(10)
	var ok: bool = (await run_host()) if _role == "host" else (await run_guest())
	say("ERGEBNIS ", _role, " ", _how, " ", _kind, ": ", "OK" if ok else "FEHLER")
	var f := FileAccess.open(_out.path_join("%s_%s_%s.log" % [_role, _how, _kind]), FileAccess.WRITE)
	f.store_string("\n".join(_log))
	f.close()
	await frames(5)
	get_tree().quit(0 if ok else 1)


func run_host() -> bool:
	main._host_online(KEYBOARD)
	var s = main.online()
	if s == null or lobby() == null:
		return fail("Host: keine Lobby")
	if not await wait_for(func(): return s.code() != "", 15000):
		return fail("Host: kein Code")
	say("Host-Code ", s.code(), " Treffpunkt online: ", s.meet_online())
	var args: Array = ["--screen", "1", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"res://tools/join_live.tscn", "--", "--code=" + s.code(), "--how=" + _how, "--kind=" + _kind, "--out=" + _out]
	if not OnlineSession.internet_enabled:
		args.append("--lan")
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not await wait_for(func(): return lobby() != null and lobby().asking() != "", 60000):
		return fail("Host: keine Anfrage des Gastes")
	await shot("host_anfrage")
	press(&"accept")
	var lb = lobby()
	if not await wait_for(func(): return lb._seats.size() == 2, 30000):
		return fail("Host: Gast sitzt nicht in der Lobby")
	press(&"accept")
	if _kind == "archipel":
		for k in 8:
			if lb.archipel:
				break
			press(&"right")
			await frames(2)
		if not lb.archipel:
			return fail("Host: Archipel nicht wählbar")
	press(&"x")
	press(&"x")
	await wait_for(func(): return is_instance_valid(main._game) or (lb._seats.size() == 4 and lb._humans_ready()), 60000)
	await shot("host_lobby")
	if not is_instance_valid(main._game):
		press(&"start")
	if not await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null, 30000):
		return fail("Host: Partie startet nicht")
	await wait_for(func(): return false, 4000)
	await shot("host_erste_runde")
	say("Host: Partie läuft (", main._game.get_class(), ")")
	var done := await wait_for(func(): return FileAccess.file_exists(_out.path_join("guest_%s_%s.log" % [_how, _kind])), 60000)
	OS.kill(pid)
	return done and FileAccess.get_file_as_string(_out.path_join("guest_%s_%s.log" % [_how, _kind])).contains("Gast: Partie läuft")


func run_guest() -> bool:
	var m = menu()
	m._on_main_choice("online")
	await frames(2)
	press(&"down")
	press(&"accept")
	await frames(2)
	if m.page != "join":
		return fail("Gast: Code-Eingabe nicht offen")
	var e: CodeEntry = m._widget
	match _how:
		"type":
			for ch in _code.to_lower():
				await key(ch)
		"paste":
			var old := DisplayServer.clipboard_get()
			DisplayServer.clipboard_set("Hier der Code: %s – bis gleich!" % _code.replace("-", "–").to_lower())
			await key("v", true)
			DisplayServer.clipboard_set(old)
		"keys":
			for ch in NetCode.normalize(_code):
				var r: int = CodeEntry.KEY_ROWS.find_custom(func(line): return ch in line)
				var c: int = CodeEntry.KEY_ROWS[r].find(ch)
				while e.row != r:
					press(&"down" if e.row < r else &"up")
				while e.col != c:
					press(&"right" if e.col < c else &"left")
				press(&"accept")
				await frames(1)
	await frames(3)
	say("Gast: eingegeben ", e._text_l.text, " (", _how, ")")
	await shot("gast_code")
	if NetCode.normalize(e.text) != NetCode.normalize(_code):
		return fail("Gast: Code falsch angekommen: %s statt %s" % [e.text, _code])
	if _how == "keys":
		press(&"start")
	else:
		await key("\n")
	if not await wait_for(func(): return lobby() != null and lobby().net_role == "guest", 60000):
		return fail("Gast: keine Lobby (%s)" % (m._widget._note.text if is_instance_valid(m._widget) and m.page == "join" else ""))
	var lb = lobby()
	await wait_for(func(): return lb._net_seat_mine() >= 0, 10000)
	if _kind == "archipel":
		await wait_for(func(): return lb.archipel, 30000)
	press(&"accept")
	await shot("gast_lobby")
	if not await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null, 60000):
		return fail("Gast: Partie startet nicht")
	await wait_for(func(): return false, 4000)
	await shot("gast_erste_runde")
	say("Gast: Partie läuft (", main._game.get_script().resource_path.get_file(), ")")
	return true


func key(ch: String, ctrl := false) -> void:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.ctrl_pressed = ctrl
	if ch == "\n":
		ev.keycode = KEY_ENTER
	else:
		ev.unicode = 0 if ctrl else ch.unicode_at(0)
		ev.keycode = KEY_MINUS if ch == "-" else OS.find_keycode_from_string(ch.to_upper())
	ev.physical_keycode = ev.keycode
	Input.parse_input_event(ev)
	await frames(1)
	var up: InputEventKey = ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await frames(1)


func press(cmd: StringName) -> void:
	router.pressed.emit(KEYBOARD, cmd)


func menu():
	return main._menu_layer.get_child(0)


func lobby():
	var l = main.get("_lobby_layer")
	return l.get_child(0) if l != null and l.get_child_count() > 0 else null


func fail(msg: String) -> bool:
	say("FEHLER: ", msg)
	return false


func say(a = "", b = "", c = "", d = "", e = "", f = "", g = "", h = "") -> void:
	var t := "%s%s%s%s%s%s%s%s" % [a, b, c, d, e, f, g, h]
	print(t)
	_log.append(t)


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


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("%s_%s_%s.png" % [name, _how, _kind]))
