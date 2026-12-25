extends Node
## Nachweis „Zurück auf der Apple-Tastatur“: Kartenansicht öffnen und mit echten Eingaben schließen
## (⌘., ⌘⌫, Klick daneben, Tippen daneben; Windows: Esc, Win+. schließt nicht). Bilder der Ansicht mit Apple-Hinweis (⌘.)
## und am Touch (Knopf „zurück“). Gibt je Fall OK/FEHLER aus, Exit-Code 1 bei Fehlern.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 res://tools/apple_zurueck_shots.tscn -- --out=<ordner>

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const DevCardsView = preload("res://scripts/ui/dev_cards_view.gd")

var _out := ""
var _main: Node
var _gs
var _fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("apple_zurueck_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	seed(7)
	load("res://scripts/ui/main_menu.gd").force_dev = true
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	add_child(_main)
	await _frames(30)
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast"})
	await _frames(30)
	_gs = _main.get("_game")
	_gs.bot_delay = 0.0
	var me := Bot.new(3)
	for i in 20000:
		await get_tree().process_frame
		var g = _gs.game
		if g.turn_number >= 4 and g.active == 0 and g.phase == Game.Phase.MAIN and _gs.mode == "widget" and _gs._widget_bar:
			break
		match _gs.mode:
			"intro":
				InputRouter.pressed.emit(_gs.intro_device(), &"accept")
				InputRouter.released.emit(_gs.intro_device(), &"accept")
			"board", "rolling", "cover":
				if _gs.mode == "board" and _gs._board_sel < 0:
					me.step(g)
					_gs._advance()
				else:
					_press(&"accept")
			"offer":
				_press(&"back")
			"widget":
				me.step(g)
				_gs._advance()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	# Neben der Ansicht (sie steht rechts): freies Meer links unterhalb der Mitte.
	var beside := Vector2(vp.x * 0.36, vp.y * 0.72)

	ControllerType.apple_override = true
	await _open()
	await _shot("apple_tastenhinweis")
	await _key(KEY_PERIOD, true)
	_expect_closed("Apple: ⌘. schließt die Kartenansicht")
	await _open()
	await _key(KEY_BACKSPACE, true)
	_expect_closed("Apple: ⌘⌫ schließt die Kartenansicht")
	await _open()
	await _key(KEY_ESCAPE, false)
	_expect_closed("Apple: Esc geht weiter")
	await _open()
	await _key(KEY_BACKSPACE, false)
	_expect_open("Apple: Rücktaste allein schließt nicht")
	await _click(beside)
	_expect_closed("Klick neben die Ansicht schließt sie")
	# Nur ein Siegpunkt (nicht ausspielbar): Tippen auf die Karte darf weder ausspielen noch schließen.
	await _open([{"type": "victory_point", "turn": 0}])
	await _tap(_gs._widget.get_global_transform_with_canvas() * (_gs._widget.size * 0.5))
	_expect_open("Tippen auf die Karte schließt nicht")
	await _shot("touch_zurueck_knopf")
	await _tap(beside)
	_expect_closed("Tippen neben die Ansicht schließt sie")

	ControllerType.apple_override = false
	await _open()
	await _shot("windows_tastenhinweis")
	await _key(KEY_PERIOD, true)
	_expect_open("Windows: Win+. schließt nicht")
	await _key(KEY_ESCAPE, false)
	_expect_closed("Windows: Esc schließt")
	ControllerType.apple_override = null
	print("apple_zurueck_shots: ", "alles OK" if _fails == 0 else "%d FEHLER" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _view_open() -> bool:
	return _gs.mode == "widget" and is_instance_valid(_gs._widget) and _gs._widget.get_script() == DevCardsView


func _expect_closed(what: String) -> void:
	_report(not _view_open(), what)


func _expect_open(what: String) -> void:
	_report(_view_open(), what)


func _report(good: bool, what: String) -> void:
	print("apple_zurueck_shots: ", "OK      " if good else "FEHLER  ", what)
	if not good:
		_fails += 1


func _open(cards: Array = [{"type": "guard", "turn": 0}, {"type": "monopoly", "turn": 0}]) -> void:
	var pl = _gs.game.players[0]
	pl.dev_cards = cards.duplicate(true)
	pl.dev_played_this_turn = false
	_gs._play_dev_flow(0)
	await _frames(20)
	if not _view_open():
		_report(false, "Kartenansicht öffnet sich")


func _key(code: int, meta: bool) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.meta_pressed = meta
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(3)
	await _frames(10)


func _click(pos: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = pos
	m.global_position = pos
	Input.parse_input_event(m)
	await _frames(5)
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.position = pos
		b.global_position = pos
		b.pressed = down
		Input.parse_input_event(b)
		await _frames(3)
	await _frames(10)


func _tap(pos: Vector2) -> void:
	for down in [true, false]:
		var t := InputEventScreenTouch.new()
		t.index = 0
		t.position = pos
		t.pressed = down
		Input.parse_input_event(t)
		await _frames(4)
	await _frames(10)


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("apple_zurueck_%s.png" % name)
	img.save_png(path)
	print("apple_zurueck_shots: ", path)
