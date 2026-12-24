extends Node
## Stresstest für den Neustart-Pfad: Testpartie → Sieg (Testhilfe) → Siegtafel → Revanche, Lobby oder Hauptmenü,
## danach die Hauptszene nach zufällig vielen Bildern abbauen (wie testpartie_test) oder in der neuen Partie weiter.
## Sucht Abstürze beim Abbau der alten Partie (Denker, Tweens, Signale, Texturen).
## Aufruf: godot --headless --audio-driver Dummy --path . res://tools/revanche_stress.tscn -- [--runden=200] [--seed=N]
## Ausgabe je Runde eine Zeile „RUNDE n …“, am Ende „REVANCHE_STRESS fertig: n Runden“.

const TestSaves = preload("res://tests/test_saves.gd")
const KB := -1

var _main: Node
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	TestSaves.isolate("revanche_stress_saves")
	load("res://scripts/ui/main_menu.gd").force_dev = true
	load("res://scripts/core/player_names.gd").path = ""
	var rounds := 200
	_rng.seed = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runden="):
			rounds = int(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			_rng.seed = int(a.get_slice("=", 1))
	_run.call_deferred(rounds)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(KB, cmd)
	InputRouter.released.emit(KB, cmd)


func _new_main() -> void:
	if is_instance_valid(_main):
		_main.queue_free()
		await _frames(_rng.randi_range(0, 2))
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = -1
	_main.settings_path = ""
	add_child(_main)
	await _frames(2)


func _game():
	return _main.get("_game") if is_instance_valid(_main) else null


## Sieg auslösen und bis zur Siegtafel durchdrücken; false, wenn sie nicht kommt.
func _to_victory(gs) -> bool:
	# Wie die Testhilfe „Sieg auslösen“ (game_screen._debug_pick „win“ → close_debug → _advance).
	gs.game.debug_win(0)
	gs._advance()
	for i in 600:
		if gs.in_finale():
			break
		await get_tree().process_frame
	await _frames(_rng.randi_range(0, 20))
	_press(&"accept")
	for i in 120:
		if gs.victory_open():
			break
		await get_tree().process_frame
	if not gs.victory_open():
		return false
	await _frames(_rng.randi_range(0, 10))
	gs._victory_from = 0
	return true


func _run(rounds: int) -> void:
	for r in rounds:
		await _new_main()
		var speed: String = ["very_fast", "fast", "normal"][_rng.randi_range(0, 2)]
		_main.start_test_game(KB, {"mode": "bots", "opponents": _rng.randi_range(1, 3), "speed": speed})
		var gs = _game()
		# Die Bots ein wenig spielen lassen (Denker, Tweens, Münzflüge unterwegs).
		await _frames(_rng.randi_range(1, 240))
		var chain := _rng.randi_range(1, 3)
		var path := ""
		for c in chain:
			gs = _game()
			if gs == null or not await _to_victory(gs):
				print("RUNDE %d: keine Siegtafel" % r)
				break
			path = ["rematch", "rematch", "lobby", "menu"][_rng.randi_range(0, 3)]
			var buttons: Array = gs._victory.buttons.map(func(b): return b.id)
			var idx := buttons.find(path)
			if idx < 0:
				path = "rematch"
				idx = 0
			for k in idx:
				_press(&"right")
			_press(&"accept")
			if path != "rematch":
				break
			# Revanche: kurz laufen lassen, dann weiter (nächster Sieg oder Abbau).
			for i in 30:
				if _game() != gs and _game() != null:
					break
				await get_tree().process_frame
			await _frames(_rng.randi_range(0, 60))
		print("RUNDE %d: %s (%d)" % [r, path, chain])
		await _frames(_rng.randi_range(0, 30))
	if is_instance_valid(_main):
		_main.queue_free()
		await _frames(3)
	print("REVANCHE_STRESS fertig: %d Runden" % rounds)
	get_tree().quit(0)
