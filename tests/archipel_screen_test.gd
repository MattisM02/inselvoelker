extends Node
## Testlauf des Archipel-Bildschirms ohne Fenster: eine ganze Partie nur mit Computern, danach eine
## kurze Partie mit einem Menschen an der Tastatur (würfeln, Sturm setzen, Zug beenden).
##   godot --headless --audio-driver Dummy --path . res://tests/archipel_screen_test.tscn

const AScreen = preload("res://scripts/archipel/a_screen.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")

var _checks := 0
var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FEHLER: ", what)


func _seats(humans: int) -> Array:
	var out: Array = []
	var peoples := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
	for i in 4:
		var bot := i >= humans
		out.append({"device": -10 if bot else InputRouter.KEYBOARD, "people": peoples[i], "bot": bot, "name": "" if bot else "Test %d" % (i + 1)})
	return out


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _run() -> void:
	# 1) Nur Computer bis zum Sieg.
	var s = AScreen.new()
	s.bot_delay = 0.0
	add_child(s)
	s.start(_seats(0), {"mode": "archipel", "speed": "very_fast"}, 11)
	var frames := 0
	while s.mode != "over" and frames < 60000:
		frames += 1
		await get_tree().process_frame
	ok(s.mode == "over", "Computer-Partie endet (Modus %s nach %d Bildern, Runde %d)" % [s.mode, frames, s.game.round_no])
	ok(s.game.winner >= 0, "Es gibt einen Sieger")
	ok(s.victory_open(), "Siegtafel offen")
	print("Computer-Partie: Sieger %s in Runde %d" % [s.game.players[maxi(0, s.game.winner)].people, s.game.round_no])
	var done := [false]
	s.finished.connect(func(): done[0] = true)
	s._over_index = 1
	s._over_choose()
	ok(done[0], "Zur Lobby meldet finished")
	s.queue_free()
	await get_tree().process_frame
	# 2) Ein Mensch: würfeln, gegebenenfalls Sturm setzen, Zug beenden – einige Runden lang.
	s = AScreen.new()
	s.bot_delay = 0.0
	add_child(s)
	s.start(_seats(1), {"mode": "archipel"}, 5)
	ok(s.mode == "roll", "Mensch beginnt mit Würfeln (Modus %s)" % s.mode)
	frames = 0
	var turns := 0
	var built := {}
	s.game.event.connect(func(kind: String, d: Dictionary):
		if kind == "built" and int(d.player) == 0:
			built[d.what] = int(built.get(d.what, 0)) + 1)
	while s.game.round_no < 14 and s.mode != "over" and frames < 40000:
		frames += 1
		if not s.is_bot(s.game.current):
			match s.mode:
				"roll":
					_press(&"accept")
				"pick":
					_press(&"accept")
				"yield":
					_press(&"accept")
				"main":
					var any := false
					for it in s.builder.items():
						any = any or bool(it.enabled)
					if any and s.game.builds_left > 0:
						ok(s.hud.current_action() == "build" or s.hud._items[0].id == "build", "Erster Knopf ist Bauen")
						s.hud._focus = 0
						s.hud._apply_focus()
						_press(&"accept")
					else:
						s.hud._focus = s.hud._items.size() - 1
						s.hud._apply_focus()
						ok(s.hud.current_action() == "end", "Letzter Knopf ist Zug beenden")
						_press(&"accept")
						turns += 1
				"list":
					var pick := -1
					for i in s.hud._list_items.size():
						if bool(s.hud._list_items[i].get("enabled", true)):
							pick = i
							break
					if pick < 0:
						_press(&"back")
					else:
						s.hud._list_index = pick
						_press(&"accept")
				"slot":
					ok(s._field_hex >= 0, "Feld-Ansicht aktiv")
					_press(&"right")
					_press(&"accept")
		await get_tree().process_frame
	ok(s.game.round_no >= 14 or s.mode == "over", "14 Runden mit Mensch gespielt (Runde %d, Modus %s)" % [s.game.round_no, s.mode])
	print("Mensch hat gebaut: ", built)
	ok(built.size() >= 3, "Mensch hat verschiedene Dinge gebaut: %s" % str(built))
	ok(int(built.get("prod", 0)) > 0 and int(built.get("workshop", 0)) > 0, "Ertragsgebäude und Werkstatt über die Feld-Ansicht gebaut")
	ok(turns >= 5, "Mensch hat Züge beendet (%d)" % turns)
	# Pause öffnen und schließen.
	_press(&"start")
	ok(s.is_paused(), "Pause offen")
	s.close_pause()
	ok(not s.is_paused(), "Pause zu")
	s.queue_free()
	await get_tree().process_frame
	print("Archipel-Bildschirm: %d Prüfungen, %d Fehler" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)
