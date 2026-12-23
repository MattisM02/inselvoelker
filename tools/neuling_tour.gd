extends Node
## Neuling-Rundgang: startet die echte Hauptszene und spielt eine Schrittliste mit echten Eingabe-Ereignissen
## (Tastatur, Maus, Controller) ab, macht Bilder und schreibt auf, was gerade den Fokus hat. Für einen echten
## Erststart APPDATA auf einen leeren Ordner setzen, dann ist user:// leer.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 --resolution 1920x1080
##   res://tools/neuling_tour.tscn -- --out=<ordner> --steps=<datei>
## Schritte, je Zeile: w <Bilder> | k <Taste> | j <Gerät> <Knopf> | a <Gerät> <Achse> <Wert> | m <x> <y> |
##   c <x> <y> | r <x> <y> | s <name> | d | # Kommentar

var _out := ""
var _steps: PackedStringArray = []
var _i := 0
var _wait := 60


func _ready() -> void:
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--steps="):
			path = a.get_slice("=", 1)
	if _out == "" or path == "" or DisplayServer.get_name() == "headless":
		push_error("neuling_tour: --out=, --steps= und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_steps = FileAccess.get_file_as_string(path).split("\n")
	print("neuling_tour: user:// = ", OS.get_user_data_dir())
	add_child(load("res://scenes/main.tscn").instantiate())


func _process(_delta: float) -> void:
	if _wait > 0:
		_wait -= 1
		return
	while _i < _steps.size():
		var line := _steps[_i].strip_edges()
		_i += 1
		if line == "" or line.begins_with("#"):
			continue
		var p := line.split(" ", false)
		match p[0]:
			"w":
				_wait = int(p[1])
				return
			"k":
				_key(OS.find_keycode_from_string(p[1]))
				_wait = 6
				return
			"j":
				_joy(int(p[1]), int(p[2]))
				_wait = 6
				return
			"a":
				var ev := InputEventJoypadMotion.new()
				ev.device = int(p[1])
				ev.axis = int(p[2]) as JoyAxis
				ev.axis_value = float(p[3])
				Input.parse_input_event(ev)
			"m":
				_move(Vector2(float(p[1]), float(p[2])))
				_wait = 4
				return
			"c", "r":
				_click(Vector2(float(p[1]), float(p[2])), MOUSE_BUTTON_LEFT if p[0] == "c" else MOUSE_BUTTON_RIGHT)
				_wait = 6
				return
			"s":
				var img := get_viewport().get_texture().get_image()
				img.save_png(_out.path_join(p[1] + ".png"))
				print("neuling_tour: Bild ", p[1])
			"d":
				_dump(" ".join(p.slice(1)))
			"x":
				# Gleichstand im Startwurf nachstellen (Band „würfelt um die Reihenfolge“ + Schild „noch einmal“).
				var gs := _find(get_tree().root, "game_screen.gd")
				if gs:
					gs.fx.start_seq.on_event("start_tie", {"groups": [[0, 1]]})
					gs.fx.stage.show_who(0, false, true)
			"q":
				_brief(p[1] if p.size() > 1 else "coach.gd")
	print("neuling_tour: fertig")
	get_tree().quit()


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		# Buchstaben und Ziffern tragen ein Zeichen wie echte Tasten (Codeeingabe, Namen).
		var s := OS.get_keycode_string(code)
		if s.length() == 1:
			ev.unicode = s.unicode_at(0)
		ev.pressed = down
		Input.parse_input_event(ev)


func _joy(device: int, button: int) -> void:
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.device = device
		ev.button_index = button as JoyButton
		ev.pressed = down
		Input.parse_input_event(ev)


func _move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = Vector2(3, 3)
	Input.parse_input_event(ev)
	Input.warp_mouse(pos)


func _click(pos: Vector2, button: MouseButton) -> void:
	_move(pos)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = pos
		ev.global_position = pos
		ev.button_index = button
		ev.pressed = down
		Input.parse_input_event(ev)


## Schreibt Fokus und sichtbare Knöpfe/Texte auf.
func _dump(tag: String) -> void:
	var f := get_viewport().gui_get_focus_owner()
	print("== ", tag, " | Fokus: ", (str(f.get_path()).get_slice("/", -1) + " '" + str(f.get("text")) + "'") if f else "-")
	var seen := 0
	for n in _visible(get_tree().root, []):
		if seen > 60:
			break
		var t := str(n.get("text")).strip_edges().replace("\n", " / ")
		if t == "" or t == "<null>":
			continue
		var r: Rect2 = n.get_global_rect()
		print("   %s @%d,%d %dx%d: %s" % [n.get_class(), r.position.x, r.position.y, r.size.x, r.size.y, t.left(90)])
		seen += 1


## Kurz: Fokus und die Texte unter Knoten mit diesem Skript (z. B. der Hinweistafel).
func _brief(script_name: String) -> void:
	var f := get_viewport().gui_get_focus_owner()
	var texts: Array = []
	for n in _visible(get_tree().root, []):
		var a: Node = n
		while a and not (a.get_script() and str(a.get_script().resource_path).ends_with(script_name)):
			a = a.get_parent()
		if a:
			texts.append(str(n.get("text")).strip_edges().replace("\n", " ").left(140))
	print("-- [%d] Fokus %s | %s" % [_i, (str(f.name) + " '" + str(f.get("text")) + "'") if f else "-", " | ".join(texts)])


func _find(n: Node, script_name: String) -> Node:
	if n.get_script() and str(n.get_script().resource_path).ends_with(script_name):
		return n
	for c in n.get_children():
		var f := _find(c, script_name)
		if f:
			return f
	return null


func _visible(n: Node, acc: Array) -> Array:
	if n is CanvasItem and not n.is_visible_in_tree():
		return acc
	if (n is Label or n is Button or n is RichTextLabel) and n.get_global_rect().intersects(get_viewport().get_visible_rect()):
		acc.append(n)
	for c in n.get_children():
		_visible(c, acc)
	return acc
