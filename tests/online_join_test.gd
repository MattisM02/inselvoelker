extends Node
## Beitreten wie ein Mensch: zwei echte Instanzen des Spiels auf diesem Rechner. Der Gast öffnet
## „Online beitreten“ und gibt den Code über echte Tastendrücke ein (klein, mit Strichen und Leerzeichen,
## Einfügen aus einer Nachricht mit Strg+V, langer Ersatzcode), verbindet mit Enter. Der Host nimmt an und
## startet die Partie (klassisch oder Archipel), beide Seiten sehen den Spielbildschirm.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/online_join_test.tscn [-- --archipel]
## Mit Fenster: godot --screen 1 --audio-driver Dummy --path . res://tests/online_join_test.tscn -- --shots=ORDNER

const Lobby = preload("res://scripts/ui/lobby.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const CodeEntry = preload("res://scripts/ui/code_entry.gd")
const NameEntry = preload("res://scripts/ui/name_entry.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const AScreen = preload("res://scripts/archipel/a_screen.gd")

const KEYBOARD := -1

var passed := 0
var failed := 0
var router: Node
var main
var _code := ""
var _long := ""
var _out := ""
var _saves := ""
var _shots := ""
var _archipel := false


const ErrorGuard = preload("res://tests/error_guard.gd")


func _ready() -> void:
	ErrorGuard.install()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--guest="):
			_code = a.get_slice("=", 1)
		elif a.begins_with("--long="):
			_long = a.get_slice("=", 1)
		elif a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--shots="):
			_shots = a.get_slice("=", 1)
		elif a == "--archipel":
			_archipel = true
	var guest := _code != ""
	_saves = TestSaves.isolate("online_join_guest_saves" if guest else "online_join_host_saves")
	OnlineSession.internet_enabled = false
	OnlineSession.bind_address = "127.0.0.1"
	MainMenu.online_enabled = true
	PlayerNames.path = ""
	router = get_tree().root.get_node_or_null("InputRouter")
	main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	main.saves_dir = _saves
	main.game_seed = 5
	add_child(main)
	await frames(5)
	if guest:
		await run_guest()
	else:
		await run_host()
	main.queue_free()
	await frames(3)
	TestSaves.clear(_saves)
	if guest and _out != "":
		var f := FileAccess.open(_out, FileAccess.WRITE)
		f.store_string(JSON.stringify({"passed": passed, "failed": failed}))
		f.close()
	say("ONLINE_JOIN_TEST%s Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [" (Gast)" if guest else (" Archipel" if _archipel else ""), passed, failed])
	get_tree().quit(ErrorGuard.code(failed == 0))


func say(a = "", b = "") -> void:
	var text := str(a) + str(b)
	print(text)
	if _out != "":
		var f := FileAccess.open(_out + ".log", FileAccess.READ_WRITE if FileAccess.file_exists(_out + ".log") else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(text)
			f.close()


func shot(name: String) -> void:
	if _shots == "":
		return
	await frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		say("  - FEHLER: ", msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


func frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func wait_for(cond: Callable, ms := 8000) -> bool:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func press(cmd: StringName) -> void:
	router.pressed.emit(KEYBOARD, cmd)
	router.released.emit(KEYBOARD, cmd)


func lobby():
	return main._lobby_layer.get_child(0) if is_instance_valid(main._lobby_layer) and main._lobby_layer.get_child_count() > 0 else null


# --- Echte Tastendrücke ------------------------------------------------------------

func _key(keycode: int, unicode: int, ctrl := false) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = keycode as Key
		e.physical_keycode = keycode as Key
		e.unicode = unicode if down else 0
		e.pressed = down
		e.ctrl_pressed = ctrl
		Input.parse_input_event(e)
		await frames(1)


## Text Zeichen für Zeichen tippen, wie auf einer echten Tastatur.
func type_keys(s: String) -> void:
	for ch in s:
		var kc := OS.find_keycode_from_string(ch.to_upper())
		if ch == " ":
			kc = KEY_SPACE
		elif ch == "-":
			kc = KEY_MINUS
		await _key(kc, ch.unicode_at(0))


func clear_entry(e) -> void:
	for i in 20:
		await _key(KEY_BACKSPACE, 0)
	eq(e.text, "", "Rücktaste leert das Feld")


func paste_keys(clip: String) -> void:
	# Ohne Fenster gibt es keine Zwischenablage: dort die Ersatz-Ablage der Code-Eingabe füllen.
	if DisplayServer.get_name() == "headless":
		CodeEntry.test_clipboard = clip
	else:
		DisplayServer.clipboard_set(clip)
	await _key(KEY_V, "v".unicode_at(0), true)


func entry():
	var w = main._menu_layer.get_child(0)._widget if is_instance_valid(main._menu_layer) and main._menu_layer.get_child_count() > 0 else null
	return w if w is CodeEntry else null


## Angezeigter Code: nur Dreiergruppen, nie zwei Striche hintereinander.
func shown_ok(e, want: String, msg: String) -> void:
	var t: String = e._text_l.text.replace("▏", "")
	eq(t, NetCode.pretty(want), msg + ": Anzeige")
	check(not t.contains("--") and not t.begins_with("-") and not t.ends_with("-"), msg + ": keine doppelten Striche")


# --- Host -------------------------------------------------------------------------

func run_host() -> void:
	main._host_online(KEYBOARD)
	await frames(3)
	var s: OnlineSession = main.online()
	if not check(s != null and s.role == "host" and lobby() != null, "Host: Lobby offen"):
		return
	var long := NetCode.encode("127.0.0.1", s.port, s.code_text)
	var out := ProjectSettings.globalize_path("user://online_join_guest_%d.json" % OS.get_process_id())
	var args: Array = ["--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"res://tests/online_join_test.tscn", "--", "--guest=" + s.code(), "--long=" + long, "--out=" + out]
	if _archipel:
		args.append("--archipel")
	if _shots == "" and DisplayServer.get_name() == "headless":
		args.push_front("--headless")
	else:
		args.push_front("1")
		args.push_front("--screen")
		if _shots != "":
			args.append("--shots=" + _shots)
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not check(pid > 0, "zweite Instanz (Gast) gestartet"):
		return
	check(await wait_for(func(): return lobby() != null and lobby().asking() != "", 60000), "Anfrage des Gastes beim Gastgeber")
	await shot("join_host_anfrage" + ("_archipel" if _archipel else ""))
	press(&"accept")
	var lb: Lobby = lobby()
	check(await wait_for(func(): return lb._seats.size() == 2, 30000), "Gast sitzt in der Lobby des Hosts")
	press(&"accept")
	if _archipel:
		for k in 8:
			if lb.archipel:
				break
			press(&"right")
			await frames(2)
		check(lb.archipel, "Host hat Archipel gewählt")
	press(&"x")
	press(&"x")
	check(await wait_for(func(): return is_instance_valid(main._game) or (lb._seats.size() == 4 and lb._humans_ready()), 30000), "alle vier Plätze bereit")
	if not is_instance_valid(main._game):
		press(&"start")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null, 30000), "Host: Partie gestartet")
	if _archipel:
		check(main._game is AScreen, "Host: Archipel-Bildschirm")
	check(await wait_for(func(): return FileAccess.file_exists(out), 90000), "Gast meldet sein Ergebnis")
	await frames(5)
	var data = JSON.parse_string(FileAccess.get_file_as_string(out)) if FileAccess.file_exists(out) else null
	if check(data is Dictionary, "Ergebnis des Gastes lesbar"):
		eq(int(data.failed), 0, "Prüfungen beim Gast bestanden (%d)" % int(data.passed))
		DirAccess.remove_absolute(out)
	else:
		OS.kill(pid)
	if FileAccess.file_exists(out + ".log"):
		for line in FileAccess.get_file_as_string(out + ".log").split("\n"):
			if line.contains("FEHLER"):
				say("    Gast:", line)
		DirAccess.remove_absolute(out + ".log")


# --- Gast -------------------------------------------------------------------------

func run_guest() -> void:
	var short := NetCode.normalize(_code)
	main._show_menu()
	await frames(3)
	main._menu_layer.get_child(0).show_join()
	await frames(3)
	var e = entry()
	if not check(e != null, "Gast: Code-Eingabe offen"):
		return
	# 1) Klein getippt, mit Strich.
	var low := NetCode.pretty(short).to_lower()
	await type_keys(low)
	eq(e.text, short, "klein getippt mit Strich")
	shown_ok(e, short, "klein getippt mit Strich")
	await shot("join_gast_getippt")
	await clear_entry(e)
	# 2) Mit Leerzeichen und doppelten Strichen, groß.
	await type_keys(short.left(3) + " -- " + short.substr(3))
	eq(e.text, short, "mit Leerzeichen und Strichen")
	shown_ok(e, short, "mit Leerzeichen und Strichen")
	# Weiter tippen nach vollem Code: nichts geht verloren, nichts kommt doppelt.
	await _key(KEY_BACKSPACE, 0)
	eq(e.text, short.left(5), "Rücktaste löscht ein Zeichen")
	await type_keys("-" + short.right(1).to_lower())
	eq(e.text, short, "Strich nach Rücktaste wird ignoriert")
	await clear_entry(e)
	# 3) Ohne Strich.
	await type_keys(short)
	eq(e.text, short, "ohne Strich getippt")
	await clear_entry(e)
	# 4) Einfügen aus einer Nachricht (Strg+V), auch klein und ohne Strich.
	for clip in ["Komm rein! Code: %s – bis gleich" % NetCode.pretty(short), "code %s" % short.to_lower(), " %s \n" % NetCode.pretty(short).to_lower()]:
		await paste_keys(clip)
		eq(e.text, short, "eingefügt: " + clip.strip_edges())
		shown_ok(e, short, "eingefügt")
	# Einfügen ersetzt, statt anzuhängen.
	await paste_keys(NetCode.pretty(short))
	eq(e.text, short, "zweites Einfügen ersetzt den Code")
	# 5) Der lange Ersatzcode, getippt und eingefügt.
	await clear_entry(e)
	await type_keys(NetCode.pretty(_long).to_lower())
	eq(e.text, NetCode.normalize(_long), "langer Code getippt")
	shown_ok(e, _long, "langer Code")
	check(bool(NetCode.decode(e.text).ok), "langer Code gültig")
	await paste_keys("Falls es hakt: " + NetCode.pretty(_long))
	eq(e.text, NetCode.normalize(_long), "langer Code eingefügt")
	# 6) Jede Taste der Bildschirmtastatur tippt ihr Zeichen; jedes Code-Zeichen hat eine Taste.
	await clear_entry(e)
	var on_screen := ""
	for r in CodeEntry.KEY_ROWS:
		for k in r:
			if str(k).length() == 1:
				on_screen += str(k)
	for ch in NetCode.ALPHABET:
		check(on_screen.contains(ch), "Bildschirmtastatur hat " + ch)
	# Verwechselbare Zeichen: nichts getippt, kein Befehl (I = Infos), dafür ein Hinweis.
	await type_keys("oil0u1")
	eq(e.text, "", "0/O/1/I/L/U werden nicht getippt")
	check(e._note.text.contains("kommen im Code nicht vor"), "Hinweis zu verwechselbaren Zeichen")
	check(entry() == e, "Eingabe bleibt offen")
	# Namens-Tastaturen (groß und in der Lobby-Karte): alle Buchstaben, Umlaute, ß und Ziffern.
	for rows in [NameEntry.KEY_ROWS, NameEntry.COMPACT_ROWS]:
		var keys := ""
		for r in rows:
			for k in r:
				if str(k).length() == 1:
					keys += str(k)
		for ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÜß0123456789-":
			check(keys.contains(ch), "Namens-Tastatur hat " + ch)
	# Verbinden: klassisch mit getipptem kurzem Code, Archipel mit eingefügtem langem Code.
	if _archipel:
		await paste_keys("Hier: " + NetCode.pretty(_long).to_lower())
	else:
		await type_keys(NetCode.pretty(short).to_lower())
	await shot("join_gast_vor_verbinden" + ("_archipel" if _archipel else ""))
	await _key(KEY_ENTER, 0)
	check(await wait_for(func(): return main.online() != null and main.online().role == "guest", 5000), "Gast: Verbindung wird aufgebaut")
	check(await wait_for(func(): return lobby() != null, 60000), "Gast: in der Lobby des Hosts angekommen (Host hat angenommen)")
	if lobby() == null:
		var n = e._note.text if is_instance_valid(e) else "?"
		say("  Meldung beim Gast: ", n)
		return
	var lb: Lobby = lobby()
	check(await wait_for(func(): return lb._net_seat_mine() >= 0, 20000), "Gast: eigener Platz bekannt")
	await shot("join_gast_lobby" + ("_archipel" if _archipel else ""))
	# Bereit melden mit Enter (echte Taste).
	await _key(KEY_ENTER, 0)
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null, 90000), "Gast: Partie gestartet")
	if _archipel and is_instance_valid(main._game):
		check(main._game is AScreen, "Gast: Archipel-Bildschirm")
	await frames(30)
	await shot("join_gast_partie" + ("_archipel" if _archipel else ""))
