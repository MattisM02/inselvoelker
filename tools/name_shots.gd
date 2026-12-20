extends Node
## Aufnahme der Namenseingabe (mit Fenster): vier Spieler, zwei tippen gleichzeitig, einer wählt sein Volk, einer ist bereit.
## Aufruf: godot --path . --resolution 1280x720 --audio-driver Dummy res://tools/name_shots.tscn -- --out=<datei.png>
##   [--lang=en] [--scale=1.3] (Schriftgröße) [--laden] (Platzwahl beim Laden statt Lobby)

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SeatAssign = preload("res://scripts/ui/seat_assign.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")


func _ready() -> void:
	var out := "user://namen.png"
	var lang := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
		elif a.begins_with("--lang="):
			lang = a.get_slice("=", 1)
	var main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	add_child(main)
	if lang != "":
		preload("res://scripts/core/i18n.gd").apply(lang)
	await _frames(20)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scale="):
			UITheme.text_scale = float(a.get_slice("=", 1))
	# Zuletzt benutzte Namen nur für die Aufnahme; die Datei des Spielers bleibt unberührt.
	PlayerNames.path = "user://namen_aufnahme.json"
	for n in ["Ben", "Maximiliane M", "Anna"]:
		PlayerNames.remember(n)
	main._show_lobby()
	await _frames(20)
	if "--laden" in OS.get_cmdline_user_args():
		for c in main._lobby_layer.get_children():
			c.queue_free()
		var sa := SeatAssign.new()
		main._lobby_layer.add_child(sa)
		sa.setup(["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"].map(func(p): return {"people": p, "bot": false, "name": ""}))
		await _frames(4)
		for d in [0, 1, 2]:
			_press(d, &"accept")
		_press(2, &"accept")
		for d in [0, 1]:
			_press(d, &"y")
	else:
		for d in [0, InputRouter.KEYBOARD, 1, 2]:
			_press(d, &"accept")
		_press(2, &"accept")
		_press(0, &"up")
		_press(InputRouter.KEYBOARD, &"up")
		_press(1, &"right")
	await _frames(4)
	for cmd in [&"accept", &"right", &"accept"]:
		_press(0, cmd)
	for ch in "Mia":
		var e := InputEventKey.new()
		e.keycode = OS.find_keycode_from_string(ch.to_upper())
		e.unicode = ch.unicode_at(0)
		e.pressed = true
		Input.parse_input_event(e)
		await _frames(2)
	await _frames(60)
	get_viewport().get_texture().get_image().save_png(out)
	print("NAME_SHOT ", out)
	Audio.quit_game(0)


func _press(device: int, cmd: StringName) -> void:
	InputRouter.pressed.emit(device, cmd)
	InputRouter.released.emit(device, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
