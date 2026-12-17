extends Node
## Screenshots für die Steam-Grundlagen: Hauptmenü (Versionsnummer), Optionen, Anzeige-Seite, Abspann.
## Aufruf (mit Fenster): godot --path . res://tools/steam_shots.tscn --audio-driver Dummy --
##   --out=<ordner> [--lang=de|en] [--size=1280x720]

const MainMenu = preload("res://scripts/ui/main_menu.gd")
const I18n = preload("res://scripts/core/i18n.gd")

var _out := ""
var _lang := ""
var _size := Vector2i(1280, 720)
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--lang="):
			_lang = v
		elif a.begins_with("--size="):
			_size = Vector2i(int(v.get_slice("x", 0)), int(v.get_slice("x", 1)))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("steam_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = _size
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	add_child(_main)
	if _lang != "":
		I18n.apply(_lang)
	await _frames(45)
	var menu = _main._menu_layer.get_child(0)
	await _shot("hauptmenue")
	_open(menu, "options")
	await _frames(30)
	await _shot("optionen")
	var o = menu._widget
	o._index = o.rows.find("display")
	_press(&"accept")
	await _frames(20)
	await _shot("anzeige")
	_press(&"back")
	_press(&"back")
	await _frames(20)
	_open(menu, "credits")
	await _frames(30)
	await _shot("abspann")
	await _frames(150)
	await _shot("abspann_lauf")
	# „Regeln kurz“ aus dem Pausemenü (mit dem Hinweis auf Remote Play Together).
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var pm = load("res://scripts/ui/pause_menu.gd").new()
	pm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(pm)
	pm.cfg = load("res://scripts/core/game.gd").load_config("res://data/balance.json", "")
	pm.show_rules()
	await _frames(30)
	await _shot("regeln")
	get_tree().quit()


func _open(menu, id: String) -> void:
	var ids: Array = MainMenu.items().map(func(it): return it.id)
	menu._index = ids.find(id)
	_press(&"accept")


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var tag := ("_" + _lang) if _lang != "" else ""
	var path := _out.path_join("%s%s_%dx%d.png" % [name, tag, img.get_width(), img.get_height()])
	img.save_png(path)
	print("steam_shots: ", path)
