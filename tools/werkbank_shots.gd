extends Node
## Screenshots der Werkbank im Archipel-Modus (braucht ein Fenster, nicht --headless):
##   godot --path . --resolution 1280x720 res://tools/werkbank_shots.tscn --audio-driver Dummy -- --out=entwuerfe/handwerk [--lang=en] [--text=130] [--tag=720]

const I18n = preload("res://scripts/core/i18n.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

var _out := "entwuerfe/handwerk"
var _lang := ""
var _tag := ""
var _text := 1.0
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--lang="):
			_lang = a.trim_prefix("--lang=")
		elif a.begins_with("--tag="):
			_tag = a.trim_prefix("--tag=")
		elif a.begins_with("--text="):
			_text = float(a.trim_prefix("--text=")) / 100.0
	DirAccess.make_dir_recursive_absolute(_out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = "user://werkbank_shots_saves"
	add_child(_main)
	if _lang != "":
		I18n.apply(_lang)
	await _frames(40)
	UITheme.text_scale = _text
	var seats := [
		{"device": InputRouter.KEYBOARD, "people": "handelsliga", "bot": false, "name": "Mattis"},
		{"device": -10, "people": "bergvolk", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "seefahrerbund", "bot": true, "name": "", "level": "medium"},
	]
	_main._start_game(seats, {"mode": "archipel", "speed": "normal", "test": true})
	await _frames(60)
	var screen = _main._game
	var g: AGame = screen.game
	# Feste Lage: eigener Zug, drei Werkstätten (eine neben dem passenden Ertragsgebäude, eine auf Stufe 2).
	g.current = 0
	g.phase = AGame.Phase.MAIN
	g.builds_left = 3
	var made := 0
	for b in g.buildings_of(0):
		if b.kind != "prod" or made >= 3:
			continue
		var s := g.free_slot(0, b.hex)
		if s >= 0:
			g.slots[b.hex][s] = {"owner": 0, "kind": "work", "level": 2 if made == 1 else 1, "ware": b.ware, "paused": false, "used": 0, "bonus_used": false}
			made += 1
	g.players[0].stock = [6, 3, 1, 4, 2, 1, 0, 0, 0, 0]
	screen._token += 1
	screen.show_main()
	await _frames(20)
	screen.bar.select("craft")
	await _frames(6)
	await _shot("01_aktionsleiste")
	_press(&"accept")
	await _frames(12)
	await _shot("02_offen")
	# Erste Ware: läuft gerade.
	InputRouter.pressed.emit(InputRouter.KEYBOARD, &"accept")
	InputRouter.released.emit(InputRouter.KEYBOARD, &"accept")
	await _wait(0.12)
	await _shot("03_rohstoffe_wandern")
	await _wait(0.16)
	await _shot("04_werkzeug")
	await _wait(0.16)
	await _shot("05_ware_springt")
	await _wait(0.4)
	await _shot("06_danach")
	# Unmögliches: Wolle fehlt.
	for i in 5:
		if screen.workbench.focus == 2:
			break
		_press(&"right")
	await _frames(6)
	await _shot("07_gedimmt_mit_grund")
	_press(&"accept")
	await _wait(0.1)
	await _shot("08_abgelehnt")
	# Fürs Monument herstellen.
	_press(&"x")
	await _wait(1.2)
	await _shot("09_fuers_monument")
	_press(&"y")
	await _wait(0.3)
	await _shot("10_rueckgaengig")
	# Feste Werkstatt wählen.
	_press(&"down")
	_press(&"down")
	await _frames(6)
	await _shot("11_werkstatt_gewaehlt")
	# Alles verbraucht.
	for i in 12:
		for r in 5:
			screen.workbench.focus = r
			_press(&"accept")
	await _wait(0.8)
	await _shot("12_keine_kraft")
	_press(&"back")
	await _frames(12)
	await _shot("13_zurueck")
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
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var suffix := ("" if _tag == "" else "_" + _tag) + ("" if _lang == "" else "_" + _lang)
	var path := _out.path_join("werkbank_%s%s.png" % [shot_name, suffix])
	img.save_png(path)
	print("Bild: ", path)
