extends Node
## Screenshots des Tutorials (mit Fenster): spielt Lektion 1 (und 2) mit Tastendrücken durch und nimmt bei
## jedem neuen Schritt ein Bild auf – zum Prüfen, ob ein neuer Spieler ohne Erklärung zurechtkommt.
## Aufruf: godot --path . --resolution 1280x720 --audio-driver Dummy res://tools/tutorial_shots.tscn --
##   --out=<ordner> [--lesson=1] [--lang=en] [--text=130] [--ui=125]  (Schrift- und UI-Größe in Prozent)
## Lektion 1 nimmt vorher auch die Frage beim ersten Start auf (erststart.png).

const Res = preload("res://scripts/core/res.gd")

var _out := "user://tutorial_shots"
var _lesson := 1
var _lang := ""
var _text := 100
var _ui := 100


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--lesson="):
			_lesson = int(a.get_slice("=", 1))
		elif a.begins_with("--lang="):
			_lang = a.get_slice("=", 1)
		elif a.begins_with("--text="):
			_text = int(a.get_slice("=", 1))
		elif a.begins_with("--ui="):
			_ui = int(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(_out)
	# Größe aus --resolution merken: main wendet beim Start die Optionen an und setzt das Fenster auf deren Auflösung.
	var want := get_window().size
	var main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	add_child(main)
	await _frames(2)
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = want
	await _frames(5)
	print("TUT_SIZE gewünscht %s, Fenster %s" % [want, get_window().size])
	if _lang != "":
		preload("res://scripts/core/i18n.gd").apply(_lang)
	preload("res://scripts/ui/ui_theme.gd").text_scale = _text / 100.0
	get_tree().root.content_scale_factor = _ui / 100.0
	await _frames(20)
	if _lesson == 1:
		main.get("_menu_layer").get_child(0)._show_welcome()
		await _frames(40)
		get_viewport().get_texture().get_image().save_png(_out + "/erststart.png")
	main._start_tutorial(_lesson)
	await _frames(30)
	var tut = main.get("_tutorial")
	tut.bot_delay = 0.0
	var shot := 0
	var last := ""
	var shown := ""
	var words := 0
	for i in 8000:
		if not is_instance_valid(tut):
			break
		# Auch Zwischenschritte (Platz wählen, Handelsfenster …): Bild bei jedem neuen Hinweis.
		if tut.step + tut._shown_text() != shown:
			last = tut.step
			shown = last + tut._shown_text()
			words += tut._shown_text().split(" ", false).size()
			await _frames(40)  # Einblendungen fertig
			shot += 1
			var path := "%s/tutorial%d_%02d_%s.png" % [_out, _lesson, shot, last]
			get_viewport().get_texture().get_image().save_png(path)
			print("TUT_SHOT %s | %d Wörter gesamt | %s" % [path, words, tut._shown_text()])
			# Verdeckt die Hinweistafel ein Hafenschild?
			if tut.coach.visible:
				var r: Rect2 = tut.coach.panel.get_global_rect()
				for s in tut.view.sign_screen_rects():
					if r.intersects(s.grow(-4.0)):
						print("TUT_SIGN_HIDDEN %s: Tafel %s über Schild %s" % [last, r, s])
			if last.ends_with("done"):
				break
		var w = tut._widget
		if w != null and w.get("mode") == "counts":
			var before: int = Res.total(w._counts)
			_press(&"up")
			if Res.total(w._counts) == before:
				_press(&"right")
			_press(&"accept")
		elif w != null or tut._board_kind != "" or tut._rolling.is_valid():
			_press(&"accept")
		await _frames(3)
	Audio.quit_game(0)


func _press(a: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, a)
	InputRouter.released.emit(InputRouter.KEYBOARD, a)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
