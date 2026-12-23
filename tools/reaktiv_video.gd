extends Node
## Nimmt eine kurze Maus-Sitzung im Hauptmenü und in den Optionen Bild für Bild auf (Vorher/Nachher-Vergleich
## „Maus-Reaktion“, nur für Videos, nicht im Spiel). Braucht ein Fenster:
##   godot --path . res://tools/reaktiv_video.tscn --screen 1 --audio-driver Dummy --fixed-fps 30 -- --out=ORDNER --label=Nachher
## Ablauf: über die Knöpfe fahren → „Optionen“ klicken, Zeiger ruht → dreimal schnell auf „Vibration“ →
## Rechtsklick zurück, Zeiger ruht. Der Mauszeiger ist eingezeichnet. Schreibt ORDNER/f_0000.png … (1280 x 720).

const SIZE := Vector2i(1280, 720)

var _out := ""
var _label := ""
var _main: Node
var _pos := Vector2(1000, 600)
var _cursor: Control
var _frame := 0


class Cursor extends Control:
	var at := Vector2.ZERO
	var caption := ""

	func _draw() -> void:
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(0, 26), Vector2(7, 20), Vector2(12, 31), Vector2(17, 29),
			Vector2(12, 18), Vector2(21, 18)])
		var moved := PackedVector2Array()
		for p in pts:
			moved.append(at + p)
		draw_colored_polygon(moved, Color("#f1e4c6"))
		moved.append(moved[0])
		draw_polyline(moved, Color("#24170f"), 2.0, true)
		if caption != "":
			var f := ThemeDB.fallback_font
			draw_rect(Rect2(16, 16, 190, 46), Color(0.14, 0.09, 0.06, 0.85))
			draw_string(f, Vector2(30, 50), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("#ffeeb8"))


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--label="):
			_label = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _shot() -> void:
	_cursor.at = _pos
	_cursor.queue_redraw()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("f_%04d.png" % _frame))
	_frame += 1


func _hold(n: int) -> void:
	for i in n:
		await _shot()


func _motion() -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = _pos
	ev.global_position = _pos
	get_viewport().push_input(ev)


func _move_to(target: Vector2, n := 12) -> void:
	var from := _pos
	for i in n:
		var t := float(i + 1) / n
		_pos = from.lerp(target, 1.0 - (1.0 - t) * (1.0 - t))
		_motion()
		await _shot()


func _button(b: MouseButton, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.position = _pos
	ev.global_position = _pos
	ev.pressed = down
	get_viewport().push_input(ev)


func _click(b := MOUSE_BUTTON_LEFT) -> void:
	_button(b, true)
	await _hold(3)
	_button(b, false)


func _center(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


func _menu() -> Node:
	for layer in _main.get_children():
		if layer is CanvasLayer:
			for c in layer.get_children():
				if c.get("_buttons") != null:
					return c
	return null


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(SIZE)
	DisplayServer.window_set_position(DisplayServer.screen_get_position(DisplayServer.window_get_current_screen()))
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	_main.saves_dir = "user://reaktiv_video_%d" % int(Time.get_unix_time_from_system())
	add_child(_main)
	var layer := CanvasLayer.new()
	layer.layer = 128
	add_child(layer)
	_cursor = Cursor.new()
	_cursor.caption = _label
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_cursor)
	for i in 40:
		await get_tree().process_frame
	var menu = _menu()
	var buttons: Array = menu._buttons
	await _hold(15)
	# Über die Knöpfe fahren.
	for i in range(buttons.size()):
		await _move_to(_center(buttons[i]) + Vector2(40, 4), 9)
		await _hold(5)
	# „Optionen“ klicken; der Zeiger ruht danach.
	var opt: Control = null
	for b in buttons:
		if b.id == "options":
			opt = b
	await _move_to(_center(opt) + Vector2(30, 2), 10)
	await _hold(6)
	await _click()
	await _hold(30)
	# Dreimal schnell auf „Vibration“.
	var o = menu._widget
	var live: Array = []
	for c in o._list.get_children():
		if not c.is_queued_for_deletion():
			live.append(c)
	var row: Control = live[o.rows.find("vibration") - o._first]
	await _move_to(_center(row) + Vector2(-60, 0), 12)
	await _hold(8)
	for k in 3:
		await _click()
		await _hold(3)
	await _hold(18)
	# Rechtsklick: zurück ins Hauptmenü, der Zeiger ruht.
	await _click(MOUSE_BUTTON_RIGHT)
	await _hold(36)
	print("FERTIG %d Bilder" % _frame)
	get_tree().quit()
