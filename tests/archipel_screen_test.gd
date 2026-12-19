extends Node
## Testlauf des Archipel-Bildschirms ohne Fenster: eine ganze Partie nur mit Computern, danach eine
## kurze Partie mit einem Menschen an der Tastatur (würfeln, Sturm setzen, Zug beenden).
##   godot --headless --audio-driver Dummy --path . res://tests/archipel_screen_test.tscn

const AScreen = preload("res://scripts/archipel/a_screen.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const ASave = preload("res://scripts/archipel/a_save.gd")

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
	# Handel: bis der Mensch im Hauptzug ist, dann 4 Holz gegen 1 Stein tauschen.
	frames = 0
	while (s.mode != "main" or s.is_bot(s.game.current)) and s.mode != "over" and frames < 5000:
		frames += 1
		if not s.is_bot(s.game.current) and ["roll", "pick", "yield"].has(s.mode):
			_press(&"accept")
		await get_tree().process_frame
	if s.mode == "main":
		var me: int = s.game.current
		s.game.players[me].stock[0] = 8
		var before: int = s.game.players[me].stock[4]
		var rate: int = s.game.bank_rate(me)
		s.game.merchant_left = 0
		rate = s.game.bank_rate(me, 0)
		for k in range(1, 5):
			s.game.players[me].stock[k] = 0
		before = 0
		s._do_action("trade")
		ok(s.mode == "trade", "Handelsfenster offen")
		var w = s.trade.panel
		ok(w.target == w.BANK, "Bank gewählt")
		for k in 4:
			_press(&"right")
		_press(&"up")
		ok(w.give()[0] == rate and w.want()[4] == 1, "Stein gewünscht, Holz passt sich dem Kurs an")
		_press(&"accept")
		ok(s.game.players[me].stock[4] == before + 1, "Tausch bringt 1 Stein")
		ok(s.game.players[me].stock[0] == 8 - rate, "Tausch kostet %d Holz" % rate)
		ok(s.mode == "main", "Zurück im Hauptzug (Modus %s)" % s.mode)
		# Händler da: steht vorn, ist gewählt, und das Fenster bleibt für den zweiten Tausch offen.
		s.game.merchant_left = 2
		s.game.players[me].stock[0] = 5
		s.show_main()
		ok(s.hud._badges.any(func(b): return b.visible and b.text == "2:1 ×2"), "Abzeichen am Knopf „Handeln“")
		s._do_action("trade")
		ok(s.trade.panel.target == s.trade.panel.TRADER, "Händler gewählt")
		_press(&"right")
		_press(&"up")
		_press(&"accept")
		# Nur wenn sein Kurs besser ist als der eigene, verbraucht der Tausch eine Marke.
		var left := 1 if s.game.base_rate(me, 0) > 2 else 2
		ok(s.mode == "trade" and s.game.merchant_left == left and s.game.players[me].stock[1] == 1, "Tausch beim Händler, danach wieder sein Fenster")
		_press(&"back")
		ok(s.mode == "main", "B schließt das Handelsfenster")
		s.game.merchant_left = 0
		# Computer: ein gutes Angebot nimmt er an, ein schlechtes lehnt er ab und bleibt sichtbar.
		s.game.players[me].stock = [6, 6, 6, 6, 6, 0, 0, 0, 0, 0]
		for k in range(1, 4):
			s.game.players[k].stock = [0, 0, 0, 3, 0, 0, 0, 0, 0, 0]
		s.trade._state = {"net": [-1, 0, 0, 3, 0, 0, 0, 0, 0, 0], "target": -1}
		s._do_action("trade")
		_press(&"accept")
		for k in 60:
			if s.mode == "trade":
				break
			await get_tree().process_frame
		ok(s.mode == "trade" and s.trade.panel._answers.size() == 3, "Alle drei Computer lehnen 1 gegen 3 ab")
		s.trade._refusals = {}
		s.trade._state = {"net": [-2, -2, 0, 1, -2, 0, 0, 0, 0, 0], "target": -1}
		s.trade.open()
		_press(&"accept")
		for k in 60:
			if s.mode == "main":
				break
			await get_tree().process_frame
		ok(s.mode == "main" and s.game.players[me].stock[3] == 7, "Gutes Angebot angenommen (Modus %s)" % s.mode)
		# Mensch als Empfänger: Angebotstafel, annehmen mit A.
		s.seats[1].bot = false
		s.seats[1].device = InputRouter.KEYBOARD
		s.game.players[1].stock = [0, 0, 0, 0, 2, 1, 0, 0, 0, 0]
		s.game.players[me].stock = [3, 0, 0, 0, 0, 0, 0, 0, 0, 0]
		s.trade._state = {"net": [-2, 0, 0, 0, 0, 1, 0, 0, 0, 0], "target": 1}
		s._do_action("trade")
		_press(&"accept")
		ok(s.mode == "offer" and s.trade.asked == 1, "Mensch wird gefragt")
		_press(&"accept")
		ok(s.mode == "main" and s.game.players[me].stock[5] == 1 and s.game.players[1].stock[0] == 2, "Ware gegen Rohstoffe getauscht")
		s.seats[1].bot = true
		# Speichern und Fortsetzen.
		ASave.dir = "user://archipel_test_saves"
		ok(s.save_now() == "", "Speichern klappt")
		ok(ASave.exists(), "Spielstand liegt vor")
		var doc: Dictionary = ASave.read()
		ok(not doc.is_empty(), "Spielstand lesbar")
		var s2 = AScreen.new()
		s2.bot_delay = 0.0
		add_child(s2)
		s2.start_loaded(doc, InputRouter.KEYBOARD)
		ok(s2.game != null and s2.game.round_no == s.game.round_no and s2.game.current == me, "Geladene Partie steht an derselben Stelle")
		ok(s2.game.players[me].stock == s.game.players[me].stock, "Lager gleich")
		ok(s2.mode == "main", "Geladene Partie ist im Hauptzug (Modus %s)" % s2.mode)
		s2.queue_free()
		ASave.delete()
		ok(not ASave.exists(), "Spielstand gelöscht")
		ASave.dir = ""
	# Anleitung öffnen und schließen.
	if s.mode == "main":
		s._do_action("help")
		ok(s.mode == "help" and s.hud.help_open(), "Anleitung offen")
		_press(&"accept")
		ok(s.mode == "main" and not s.hud.help_open(), "Anleitung zu, zurück im Hauptzug")
	# Pause öffnen und schließen.
	_press(&"start")
	ok(s.is_paused(), "Pause offen")
	s.close_pause()
	ok(not s.is_paused(), "Pause zu")
	s.queue_free()
	await get_tree().process_frame
	print("Archipel-Bildschirm: %d Prüfungen, %d Fehler" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)
