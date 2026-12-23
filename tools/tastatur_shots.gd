extends Node
## Bilder der Code-Eingabe „Online beitreten“ bei vielen Fenstergrößen, UI-Größen und Textgrößen.
## Prüft dazu, ob jede Taste ganz im sichtbaren Bild liegt, und schreibt das Ergebnis in die Konsole.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 res://tools/tastatur_shots.tscn --
##   --out=<ordner> [--prefix=vorher] [--sizes=1280x720,1920x1080] [--ui=100,125] [--text=100,130]

const Settings = preload("res://scripts/core/settings.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

var _out := ""
var _prefix := "tastatur"
var _sizes: Array = ["1280x720", "1366x768", "1600x900", "1920x1080", "2560x1440"]
var _uis: Array = [100, 125]
var _texts: Array = [100, 130]
var _bad := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--prefix="):
			_prefix = v
		elif a.begins_with("--sizes="):
			_sizes = Array(v.split(","))
		elif a.begins_with("--ui="):
			_uis = Array(v.split(",")).map(func(x): return int(x))
		elif a.begins_with("--text="):
			_texts = Array(v.split(",")).map(func(x): return int(x))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("tastatur_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	add_child(main)
	await _frames(20)
	for s in _sizes:
		var size := Vector2i(int(s.get_slice("x", 0)), int(s.get_slice("x", 1)))
		for ui in _uis:
			for tx in _texts:
				var w := get_window()
				w.mode = Window.MODE_WINDOWED
				w.size = size
				w.position = Vector2i.ZERO
				w.content_scale_factor = ui / 100.0
				UITheme.text_scale = tx / 100.0
				var menu = main.get("_menu_layer").get_child(0)
				menu.show_join("K7P")
				await _frames(40)
				var e: Control = menu._widget
				var problems := _check(e)
				var tag := "%s_%s_ui%d_text%d" % [_prefix, s, ui, tx]
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(_out.path_join(tag + ".png"))
				print("tastatur_shots: %s %s" % [tag, "OK" if problems.is_empty() else "ABGESCHNITTEN " + ", ".join(problems)])
	print("tastatur_shots: fertig, %d Ansichten mit Problemen" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)


## Tasten (und Hinweiszeile), die nicht ganz im sichtbaren Bild liegen.
func _check(e: Control) -> Array:
	var view := get_viewport().get_visible_rect()
	var out: Array = []
	for line in e._rows:
		for b in line:
			var r: Rect2 = b.get_global_rect()
			if not view.encloses(r):
				out.append(b.get_child(0).text)
	if out.size() > 0:
		_bad += 1
	return out


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
