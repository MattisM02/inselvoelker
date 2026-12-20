extends Node
## Screenshots der kleinen Erklärung im Archipel-Modus (braucht ein Fenster, nicht --headless):
##   godot --path . --resolution 1280x720 res://tools/erklaerung_shots.tscn --audio-driver Dummy -- --out=../entwuerfe/erklaerung_2012 [--lang=en] [--text=130] [--kind=playstation] [--all] [--abreissen]
## Ohne --all nur leiste.png (Kachel) und karte.png (Gebäude auf der Karte).

const I18n = preload("res://scripts/core/i18n.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

var _out := "entwuerfe/erklaerung_2012"
var _lang := ""
var _kind := "playstation"
var _text := 1.0
var _all := false
var _demolish := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--lang="):
			_lang = a.trim_prefix("--lang=")
		elif a.begins_with("--kind="):
			_kind = a.trim_prefix("--kind=")
		elif a.begins_with("--text="):
			_text = float(a.trim_prefix("--text=")) / 100.0
		elif a == "--abreissen":
			_demolish = true
		elif a == "--all":
			_all = true
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.game_seed = 7
	main.settings_path = ""
	main.saves_dir = "user://erklaerung_shots_saves"
	add_child(main)
	if _lang != "":
		I18n.apply(_lang)
	await _wait(0.7)
	UITheme.text_scale = _text
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(1280, 720)
	var pad := 7
	InputRouter._kinds[pad] = _kind
	var seats := [{"device": InputRouter.KEYBOARD if _kind == "keyboard" else pad, "people": "handelsliga", "bot": false, "name": "Mattis"}]
	for p in ["bergvolk", "waldlaeufer", "seefahrerbund"]:
		seats.append({"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
	main._start_game(seats, {"mode": "archipel", "speed": "normal", "test": true})
	await _wait(1.0)
	var s = main._game
	var g: AGame = s.game
	g.roll_with(2, 3)
	s.view.set_dice(2, 3)
	s.hud.base.hide_dice_call()
	g.builds_left = 2
	g.players[0].stock = [8, 8, 8, 8, 8, 1, 2, 0, 0, 1]
	var b: Dictionary = g.buildings_of(0)[0]
	g.slots[b.hex][b.slot].level = 2
	g.slots[b.hex][g.free_slot(0, b.hex)] = {"owner": 0, "kind": "work", "level": 1, "ware": b.ware, "paused": false, "used": 0, "bonus_used": false}
	for v in g.villages_of(0):
		if g.board.vertices[v].coastal:
			g.harbor[v] = true
			g.players[0].ships_free = 1
			break
	g.players[0].posts[int(g.players[1].home)] = true
	s._token += 1
	s._bar_last = "prod"
	s.show_main()
	await _wait(2.5)
	if _demolish:
		# Bedienung: Feld-Ansicht, Karte, Knopf halb gehalten, dann die Staubwolke.
		s.bar.select("upgrade")
		s._do_action("upgrade")
		s._pick_input(&"accept", int(seats[0].device))
		await _wait(1.5)
		s.explain.toggle(int(seats[0].device))
		s.explain.press(int(seats[0].device))
		await _wait(0.55)
		await _shot("halten")
		await _wait(0.6)
		await _shot("staub")
		await _wait(1.5)
		await _shot("danach")
		print("FERTIG")
		get_tree().quit()
		return
	s.explain.toggle(int(seats[0].device))
	await _shot("leiste")
	if _all:
		for id in s.builder.ORDER:
			s.bar.select(id)
			await _shot("leiste_" + id)
		s.bar.select("trade")
		await _shot("leiste_ohne")
	s.bar.select("prod")
	s.explain.close()
	var done := {}
	for t in s.explain.on_map():
		if int(t.p) != 0 or done.has(t.id) or (not _all and t.id != "prod"):
			continue
		done[t.id] = true
		var at: Vector3 = t.at
		s.view.glide_to(Vector3(at.x, 0, at.z), 0.5, 0.0)
		await _wait(0.8)
		s.explain.close()
		s.explain.device = InputRouter.KEYBOARD
		t["mouse"] = true
		s.explain.hovered = t
		s.explain.toggle(InputRouter.KEYBOARD)
		await _shot("karte" if t.id == "prod" else "karte_" + t.id)
	print("FERTIG")
	get_tree().quit()


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func _shot(shot_name: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, shot_name])
