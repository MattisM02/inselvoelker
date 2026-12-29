extends Node
## Screenshots der Aktionsleiste im Archipel-Modus (braucht ein Fenster, nicht --headless):
##   godot --path . --resolution 1280x720 res://tools/leiste_shots.tscn --audio-driver Dummy -- --out=entwuerfe/baumenue [--people=bergvolk] [--lang=en] [--text=130] [--size=1920x1080] [--tag=720] [--only=01,02]

const I18n = preload("res://scripts/core/i18n.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Bar = preload("res://scripts/archipel/a_action_bar.gd")

var _out := "entwuerfe/baumenue"
var _people := "seefahrerbund"
var _lang := ""
var _tag := ""
var _text := 1.0
var _only: Array = []
var _main: Node


var _size := Vector2i(1280, 720)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var wh := a.trim_prefix("--size=").split("x")
			_size = Vector2i(int(wh[0]), int(wh[1]))
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--people="):
			_people = a.trim_prefix("--people=")
		elif a.begins_with("--lang="):
			_lang = a.trim_prefix("--lang=")
		elif a.begins_with("--tag="):
			_tag = a.trim_prefix("--tag=")
		elif a.begins_with("--text="):
			_text = float(a.trim_prefix("--text=")) / 100.0
		elif a.begins_with("--only="):
			_only = Array(a.trim_prefix("--only=").split(","))
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = "user://leiste_shots_saves"
	add_child(_main)
	if _lang != "":
		I18n.apply(_lang)
	await _frames(40)
	UITheme.text_scale = _text
	# Die Einstellungen stellen das Fenster beim Start um: Größe aus --size danach setzen.
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = _size
	var seats := [{"device": InputRouter.KEYBOARD, "people": _people, "bot": false, "name": "Mattis"}]
	for p in Bar.PEOPLES:
		if p != _people:
			seats.append({"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": "normal", "test": true})
	await _frames(60)
	var screen = _main._game
	var g: AGame = screen.game
	g.current = 0
	g.phase = AGame.Phase.MAIN
	g.builds_left = 2
	g.players[0].stock = [8, 8, 8, 8, 8, 1, 2, 0, 0, 1]
	screen._token += 1
	screen.show_main()
	await _wait(2.5)
	await _shot("01_offen")
	for i in 4:
		_press(&"right")
	await _frames(4)
	await _shot("02_nicht_moeglich")
	_press(&"accept")
	await _frames(3)
	await _shot("03_abgelehnt")
	if screen.mode != "main":
		_press(&"back")
	# Alles bezahlbar, erste Stufe fertig, Werkstatt mit freier Kraft, Händler da.
	g.players[0].stock = [9, 9, 9, 9, 9, 9, 9, 9, 9, 9]
	g.players[0].monument = 1
	g.builds_left = 3
	g.merchant_left = 2
	# Werkstätten stehen auf dem Heimatfeld, Platz = Ware (seit #270): eine weitere auf Stufe 2.
	var hf: int = g.home_field(0)
	for w in AGame.RAW:
		if g.slots[hf][w] == null:
			g.slots[hf][w] = {"owner": 0, "kind": "work", "level": 2, "ware": w, "paused": false, "used": 0, "bonus_used": false}
			break
	g.players[0].routes = {1: {"home_v": -1, "far_v": -1}}
	screen._bar_last = "monument"
	screen.show_main()
	await _frames(6)
	await _shot("04_reich_monument")
	# Feldwahl und zurück zur selben Kachel.
	screen._bar_last = "work"
	screen.show_main()
	_press(&"accept")
	await _wait(1.0)
	await _shot("05_feldwahl")
	_press(&"back")
	await _wait(1.0)
	await _shot("06_zurueck")
	screen._bar_last = "ships"
	screen.show_main()
	_press(&"accept")
	await _frames(6)
	await _shot("08_schiffe")
	_press(&"back")
	# Keine Rohstoffe, keine Bauaktion.
	g.players[0].stock = AGame.empty()
	g.builds_left = 0
	screen._bar_last = "end"
	screen.show_main()
	await _frames(6)
	await _shot("07_arm")
	# Nur Rohstoffe fehlen: kein Text, die fehlenden stehen rot auf der Kachel.
	g.builds_left = 3
	screen.show_main()
	screen.bar.select("road")
	await _frames(6)
	await _shot("09_zu_teuer")
	print("FERTIG")
	get_tree().quit()


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func _shot(shot_name: String) -> void:
	if not _only.is_empty() and not _only.has(shot_name.left(2)):
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s%s.png" % [shot_name, "" if _tag == "" else "_" + _tag])
	img.save_png(path)
	print("Bild: ", path)
