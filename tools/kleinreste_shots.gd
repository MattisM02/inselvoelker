extends Node
## Bilder und Messwerte für drei kleine Reste: Archipel-Infozeile bei UI 125 %, Siegtafel-Titel (DE/EN) und
## das Ausblenden geschlossener Fenster.
##   godot --path . --audio-driver Dummy --screen 1 res://tools/kleinreste_shots.tscn -- --out=<ordner> [--prefix=nachher]

const Game = preload("res://scripts/core/game.gd")
const GameScreen = preload("res://scripts/game/game_screen.gd")
const ShotSize = preload("res://tools/shot_size.gd")
const I18n = preload("res://scripts/core/i18n.gd")
const KB := -1

var _out := ""
var _prefix := "shot"
var _log: Array[String] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--prefix="):
			_prefix = v
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("kleinreste_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_run.call_deferred()


func _run() -> void:
	seed(7)
	if not OS.get_cmdline_user_args().has("--nur-archipel"):
		await _victory()
		await _fade()
	await _archipel()
	var rep := FileAccess.open(_out.path_join("%s_werte.txt" % _prefix), FileAccess.WRITE)
	rep.store_string("\n".join(_log) + "\n")
	print("\n".join(_log))
	print("kleinreste_shots: fertig")
	get_tree().quit(0)


func _classic() -> Node:
	var gs = GameScreen.new()
	add_child(gs)
	gs.start([{"device": KB, "people": "handelsliga"}, {"device": 0, "people": "bergvolk"},
		{"device": 1, "people": "waldlaeufer"}, {"device": 2, "people": "seefahrerbund"}], {"start_roll": false}, 5)
	await _frames(4)
	var g = gs.game
	g.setup_step = g.setup_order.size()
	g.active = 0
	g.turn_number = 3
	g.phase = Game.Phase.MAIN
	gs.revealed_for = 0
	gs._advance()
	await _frames(20)
	return gs


## Siegtafel mit dem längsten Volksnamen als Sieger, Deutsch und Englisch, 720p und 1080p.
func _victory() -> void:
	for lang in ["de", "en"]:
		I18n.apply(lang)
		var gs = await _classic()
		var g = gs.game
		# Längster übliche Titel: ein Computer gewinnt („Computer – Seefahrerbund gewinnt!“).
		g.players[3].player_name = "Computer"
		for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			ShotSize.apply(get_window(), sz)
			gs.hud.show_victory(g, 3, "A: weiter", {}, {"humans": [3], "choices": ["rematch", "lobby", "menu"]})
			await _frames(20)
			await _shot("sieg_%s" % lang, sz)
			var t: Label = gs.hud._overlay_title
			_log.append("sieg %s %dx%d | Titel \"%s\" | Zeilen %d | Schrift %d | Breite Text %.0f / Label %.0f" % [lang, sz.x, sz.y,
				t.text, t.get_line_count(), t.get_theme_font_size("font_size"),
				t.get_theme_font("font").get_string_size(t.atr(t.text), HORIZONTAL_ALIGNMENT_LEFT, -1, t.get_theme_font_size("font_size")).x, t.size.x])
			gs.hud.hide_overlay()
		gs.queue_free()
		await _frames(4)
	I18n.apply("de")
	ShotSize.apply(get_window(), Vector2i(1280, 720))


## Handel öffnen und schließen: Deckkraft des alten Fensters je Bild, Eingabe frei.
func _fade() -> void:
	var gs = await _classic()
	gs._player_trade_flow(0)
	await _frames(20)
	await _shot("fenster_offen", Vector2i(1280, 720))
	var box: Control = gs.hud._action_area.get_child(0) if gs.hud._action_area.get_child_count() > 0 else null
	gs.hud.set_action(null)
	var t0 := Time.get_ticks_msec()
	_log.append("fenster zu | im Fensterplatz danach: %d (0 = Eingabe frei)" % gs.hud._action_area.get_child_count())
	var steps: Array[String] = []
	var shot_done := false
	while is_instance_valid(box) and Time.get_ticks_msec() - t0 < 1000:
		steps.append("%d ms: %.2f" % [Time.get_ticks_msec() - t0, box.modulate.a])
		if not shot_done and box.modulate.a < 0.6:
			shot_done = true
			await _shot("fenster_blendet_aus", Vector2i(1280, 720))
		await get_tree().process_frame
	_log.append("fenster zu | Deckkraft: " + ", ".join(steps))
	_log.append("fenster zu | frei nach %d ms" % (Time.get_ticks_msec() - t0))
	gs.queue_free()
	await _frames(4)


## Archipel bei UI 125 %: Feldwahl mit Infozeile, dazu ein langer Text.
func _archipel() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.game_seed = 7
	main.settings_path = ""
	main.saves_dir = "user://kleinreste_shots_saves"
	add_child(main)
	await _frames(30)
	main._start_game([
		{"device": KB, "people": "handelsliga", "bot": false, "name": "Spieler 1"},
		{"device": -10, "people": "bergvolk", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "seefahrerbund", "bot": true, "name": "", "level": "medium"}],
		{"mode": "archipel", "speed": "normal"})
	await _frames(60)
	var screen = main._game
	_press(&"accept")
	for i in 900:
		if screen.mode == "pick":
			_press(&"accept")
		if screen.mode == "yield" or screen.mode == "main":
			break
		await get_tree().process_frame
	for i in 600:
		if screen.mode == "main":
			break
		await get_tree().process_frame
	await _frames(20)
	screen.pick_board("hex", [0, 1, 2], "Wähle das Feld, auf dem du ein Dorf gründest",
		func(_id): pass, func(): pass)
	get_tree().root.content_scale_factor = 1.25
	await _frames(30)
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1280, 800), Vector2i(1920, 1200)]:
		await _shot("archipel_feldwahl", sz)
		_info_rect(screen, sz)
	screen.hud.set_info("Wähle das Feld, auf dem du ein Dorf gründest  ·  Feld von Bergvolk: 2 von 3 Plätzen belegt, Stufe 2")
	await _frames(5)
	for sz in [Vector2i(1280, 720), Vector2i(1280, 800)]:
		await _shot("archipel_lang", sz)
		_info_rect(screen, sz)
	get_tree().root.content_scale_factor = 1.0


func _info_rect(screen, sz: Vector2i) -> void:
	var l: Label = screen.hud._info
	var vp := get_viewport().get_visible_rect().size
	var r := l.get_global_rect()
	var font := l.get_theme_font("font")
	var tw := font.get_string_size(l.atr(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
	# Der Text steht mittig in der Zeile; ganz sichtbar, solange er in Zeile und Bild passt.
	var cx := r.get_center().x
	var room := 2.0 * minf(minf(cx, vp.x - cx), r.size.x * 0.5)
	_log.append("archipel %dx%d (logisch %.0fx%.0f) | Infozeile x %.0f–%.0f | Text %.0f breit, %s, Platz für %.0f" % [sz.x, sz.y,
		vp.x, vp.y, r.position.x, r.end.x, tw, "ganz" if tw <= room else "ABGESCHNITTEN", room])


func _shot(name: String, sz: Vector2i) -> void:
	ShotSize.apply(get_window(), sz)
	await _frames(12)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_out.path_join("%s_%s_%dx%d.png" % [_prefix, name, img.get_width(), img.get_height()]))


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
