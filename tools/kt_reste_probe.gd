extends Node
## Kartentisch-Reste: klassische Partie oder Archipel mit Computern starten, Bilder mit Textbefund aufnehmen
## und die Bildrate messen (braucht ein Fenster, nicht --headless):
##   godot --path . --audio-driver Dummy --screen 1 res://tools/kt_reste_probe.tscn -- --out=<ordner> --mode=archipel|classic
##     [--size=1920x1080] [--lang=en] [--text=130] [--ui=125] [--fps=20] (Sekunden messen, VSync aus) [--prefix=x]
##     [--human] (Platz 1 ist ein Mensch: Aktionsleiste im Bild)
## Läuft auch auf älteren Ständen (nur main._start_game und ui_theme.text_scale), für Vorher/Nachher der Bildrate.

const ShotSize = preload("res://tools/shot_size.gd")
const TextFit = preload("res://tools/text_fit.gd")

var _out := "entwuerfe/kt_reste"
var _mode := "archipel"
var _lang := ""
var _text := 0
var _ui := 0
var _fps_secs := 0.0
var _prefix := ""
## Platz 1 ist ein Mensch an der Tastatur (Aktionsleiste im Bild); sonst spielen nur Computer.
var _human := false
var _main: Node
var _found: Array[String] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--mode="):
			_mode = v
		elif a.begins_with("--lang="):
			_lang = v
		elif a.begins_with("--text="):
			_text = int(v)
		elif a.begins_with("--ui="):
			_ui = int(v)
		elif a.begins_with("--fps="):
			_fps_secs = float(v)
		elif a.begins_with("--prefix="):
			_prefix = v
		elif a == "--human":
			_human = true
	if _prefix == "":
		_prefix = "%s_%s" % [_mode, _lang if _lang != "" else "de"]
	DirAccess.make_dir_recursive_absolute(_out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run.call_deferred()


func _run() -> void:
	seed(7)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = OS.get_user_data_dir().path_join("kt_reste_saves_%d" % int(Time.get_unix_time_from_system() * 1000.0))
	add_child(_main)
	ShotSize.apply(get_window(), ShotSize.wanted())
	if _text > 0:
		preload("res://scripts/ui/ui_theme.gd").text_scale = _text / 100.0
	if _ui > 0:
		get_tree().root.content_scale_factor = _ui / 100.0
	if _lang != "":
		preload("res://scripts/core/i18n.gd").apply(_lang)
		TextFit.german_check = _lang == "en"
	await _frames(40)
	var people := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
	var seats := []
	for i in 4:
		if i == 0 and _human:
			seats.append({"device": InputRouter.KEYBOARD, "people": people[i], "bot": false, "name": "Mattis"})
		else:
			seats.append({"device": -10 - i, "people": people[i], "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": _mode, "speed": "normal"} if _mode == "archipel" else {})
	await _frames(90)
	await _shot("start")
	if _human and _mode == "archipel":
		# Archipel: würfeln und Ertrag bestätigen, bis die Aktionsleiste des Menschen steht.
		var screen = _main._game
		for i in 3000:
			if not screen.is_bot(screen.game.current) and screen.mode == "main":
				break
			if not screen.is_bot(screen.game.current) and ["roll", "pick", "yield"].has(screen.mode):
				InputRouter.pressed.emit(InputRouter.KEYBOARD, &"accept")
				InputRouter.released.emit(InputRouter.KEYBOARD, &"accept")
			await get_tree().process_frame
		await _frames(60)
		await _shot("leiste")
		var base = screen.hud.base
		var row: Control = base._players_row
		print("MASSE vp=", base._vp_size(), " spalte=", row.position, " ", row.size, " unten=", row.position.y + row.size.y,
			" leiste_oben=", base._vp_size().y + base.BAR_TOP_ARCHIPEL, " tafeln=", row.get_children().map(func(c): return [c.position.y, c.size.y]))
	if _fps_secs > 0.0:
		await _measure()
	else:
		await _wait(12.0)
		await _shot("spaeter")
	var f := FileAccess.open(_out.path_join(_prefix + "_textfit.txt"), FileAccess.WRITE)
	f.store_string("\n".join(_found) + ("\n" if not _found.is_empty() else ""))
	f.close()
	print("Fertig: ", _out, " Befunde: ", _found.size())
	get_tree().quit()


## Bildrate über _fps_secs Sekunden, Computer spielen weiter. Ergebnis: Mittel, Median und 95. Perzentil der Bildzeit.
func _measure() -> void:
	# Die Optionen setzen beim Start VSync und Bildratenlimit: für die Messung wieder unbegrenzt.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await _wait(3.0)
	var times: Array[float] = []
	var t0 := Time.get_ticks_usec()
	var last := t0
	while (Time.get_ticks_usec() - t0) < int(_fps_secs * 1e6):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	var sorted := times.duplicate()
	sorted.sort()
	var total := 0.0
	for t in times:
		total += t
	var mean := total / times.size()
	var line := "%s %s: %d Bilder, %.1f fps im Mittel, Median %.2f ms, p95 %.2f ms, p99 %.2f ms" % [_prefix,
		str(get_window().size), times.size(), 1000.0 / mean, sorted[sorted.size() / 2],
		sorted[int(sorted.size() * 0.95)], sorted[int(sorted.size() * 0.99)]]
	print("FPS ", line)
	var f := FileAccess.open(_out.path_join(_prefix + "_fps.txt"), FileAccess.WRITE)
	f.store_string(line + "\n")
	f.close()


func _wait(secs: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0):
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	if ShotSize.apply(get_window(), ShotSize.wanted()):
		await _frames(3)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s_%s.png" % [_prefix, shot_name])
	img.save_png(path)
	for msg in TextFit.check(get_tree().root):
		_found.append("%s | %s" % [shot_name, msg])
	print("Bild: ", path)
