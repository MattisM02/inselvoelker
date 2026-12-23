extends Node
## Spielt Lektion 1 und 2 der Anleitung nur mit echten Mausereignissen durch und meldet, wo es hängt (MAUS FEHLER).
## Aufruf: godot --path . --resolution 1280x720 --audio-driver Dummy --screen 1 res://tools/anleitung_maus.tscn -- --lesson=2
var _lesson := 1
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lesson="): _lesson = int(a.get_slice("=", 1))
	var main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	add_child(main)
	for i in 10: await get_tree().process_frame
	main._start_tutorial(_lesson)
	for i in 30: await get_tree().process_frame
	var tut = main.get("_tutorial")
	tut.bot_delay = 0.0
	var seen := []
	var stuck := 0
	var last := ""
	for i in 3000:
		if not is_instance_valid(tut):
			print("MAUS Ende: Anleitung geschlossen, Schritte ", seen)
			break
		if tut.step != last:
			last = tut.step; seen.append(last); stuck = 0; print("MAUS Schritt ", last, " | ", tut._shown_text().left(60))
		stuck += 1
		if stuck > 150:
			print("MAUS FEHLER hängt in ", last, " widget=", tut._widget)
			break
		if last.ends_with("done"):
			# Menü „Zum Hauptmenü“ per Maus
			var p = _find_top(tut._widget.get_global_rect()) if tut._widget != null else null
			print("MAUS done, Klickpunkt ", p)
			if p != null: await _click(p)
			for f in 10: await get_tree().process_frame
			print("MAUS nach Klick gültig=", is_instance_valid(tut) and tut.is_inside_tree(), " Schritte ", seen)
			break
		var w = tut._widget
		var pos = null
		if tut._rolling.is_valid():
			if not tut._throwing: pos = Vector2(640, 300)
		elif tut._board_kind != "":
			for id in tut._board_ids:
				var sp: Vector2 = tut.view.screen_pos(tut._board_kind, id)
				if _cmd(sp) == &"accept" and tut.view.target_at(sp) == id:
					pos = sp; break
			if pos == null: print("MAUS FEHLER kein Brettziel klickbar in ", last)
		elif w != null and w.get("mode") == "counts":
			if w._valid():
				pos = _find(tut, w.get_global_rect())
				if pos == null: print("MAUS FEHLER Abwerfen nicht bestätigbar")
			else:
				for k in 5:
					if w._counts[k] < w._max[k]:
						pos = (w._row.get_child(k) as Control).get_global_rect().get_center()
						break
		elif w != null:
			if w is ActionBar:
				var on: Array = w._items.filter(func(it): return it.get("enabled", true))
				pos = w.cell_rect(on[0].id).get_center()
				if _cmd(pos) != &"accept": print("MAUS FEHLER Knopf nicht klickbar ", last, " ", _cmd(pos))
			else:
				pos = _find_top(w.get_global_rect()) if w is MenuList else _find(tut, w.get_global_rect())
				if pos == null:
					print("MAUS FEHLER kein Klickziel in ", last, " ", w)
		if pos != null:
			await _click(pos)
		for f in 4: await get_tree().process_frame
	get_tree().quit()

const MenuList = preload("res://scripts/ui/menu_list.gd")
const ActionBar = preload("res://scripts/ui/action_bar.gd")
func _find_top(r: Rect2):
	var y := r.position.y + 4
	while y < r.end.y:
		var x := r.position.x + 20
		while x < r.end.x:
			if _cmd(Vector2(x, y)) == &"accept": return Vector2(x, y)
			x += 12
		y += 8
	return null

func _cmd(p: Vector2) -> StringName:
	InputRouter._pointer_cmd = &""
	InputRouter.pointer_moved.emit(p)
	return InputRouter._pointer_cmd

## Sucht im Rechteck einen Punkt, an dem ein Linksklick „accept“ auslöst; bevorzugt Knöpfe rechts unten (Bestätigen).
func _find(tut, r: Rect2):
	var y := r.end.y - 4
	while y > r.position.y:
		var x := r.end.x - 4
		while x > r.position.x:
			if _cmd(Vector2(x, y)) == &"accept": return Vector2(x, y)
			x -= 12
		y -= 8
	return null

func _click(p: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = p; m.global_position = p
	Input.parse_input_event(m)
	await get_tree().process_frame
	var b := InputEventMouseButton.new(); b.button_index = MOUSE_BUTTON_LEFT; b.pressed = true; b.position = p; b.global_position = p
	Input.parse_input_event(b)
	await get_tree().process_frame
	await get_tree().process_frame
	var u := InputEventMouseButton.new(); u.button_index = MOUSE_BUTTON_LEFT; u.pressed = false; u.position = p; u.global_position = p
	Input.parse_input_event(u)
	await get_tree().process_frame
