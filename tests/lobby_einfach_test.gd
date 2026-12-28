extends Node
## Lobby „einfach“ (Mattis 24.12.2026): Spieler und Computer hinzufügen und entfernen, mehrere Spieler an einem
## Gerät, Computer-Stufe je Karte, Start erst, wenn genug bereit sind. Je Eingabeart: Controller (Tasten),
## Tastatur und Maus/Finger (Knopf-Befehle „slot:<Karte>:<Aktion>“, die handle_pointer auslöst).
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/lobby_einfach_test.tscn

const LobbyScript = preload("res://scripts/ui/lobby.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const KB := -1

var passed := 0
var failed := 0
var router: Node


func _ready() -> void:
	ErrorGuard.install()
	var saves := TestSaves.isolate("lobby_einfach_saves")
	router = get_tree().root.get_node_or_null("InputRouter")
	if check(router != null, "InputRouter vorhanden"):
		await test_free_cards()
		await test_bot_card()
		await test_people_names_fit()
		await test_two_on_one_controller()
		await test_remove()
		await test_computer_cards()
		await test_slot_commands()
		await test_start_needs_ready()
		await test_mixed_devices()
		await test_cards_show_buttons()
	TestSaves.clear(saves)
	print("LOBBY_EINFACH_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	get_tree().quit(ErrorGuard.code(failed == 0))


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  - FEHLER: ", msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


func _lobby() -> Control:
	var lobby = LobbyScript.new()
	add_child(lobby)
	return lobby


func _press(device: int, cmd: StringName) -> void:
	router.pressed.emit(device, cmd)
	router.released.emit(device, cmd)


func _devices(lobby) -> Array:
	return lobby._seats.map(func(s): return "B" if s.get("bot", false) else int(s.device))


## Freie Karten: Der Hinweis zum Mitspielen steht nur einmal, und die Knöpfe bleiben beim Beitreten auf ihrer Höhe.
func test_free_cards() -> void:
	var lobby := _lobby()
	for i in 3:
		await get_tree().process_frame
	var heights: Array = []
	for n in 3:
		var hints: Array = lobby._cards.filter(func(c): return c.empty.is_visible_in_tree() and c.join_text.visible)
		eq(hints.size(), 1, "%d Spieler: Hinweis nur auf einer freien Karte" % n)
		eq(lobby._cards[n].device.text, "", "%d Spieler: kein „frei“ neben den Knöpfen" % n)
		heights.append(roundi(lobby._cards[n].empty_btns.get_global_rect().position.y))
		_press(n, &"accept")
		for i in 3:
			await get_tree().process_frame
	check(heights.all(func(y): return y == heights[0]), "Knöpfe der freien Karte bleiben auf gleicher Höhe (%s)" % [heights])
	lobby.queue_free()
	await get_tree().process_frame


## Computer-Karte: Die Stufe steht nur auf ihrem Knopf, kein „i“, das nichts öffnet; der Volksname steht wie beim Menschen.
func test_bot_card() -> void:
	var lobby := _lobby()
	await get_tree().process_frame
	_press(0, &"accept")
	_press(0, &"x")
	for i in 3:
		await get_tree().process_frame
	var human: Dictionary = lobby._cards[0]
	var bot: Dictionary = lobby._cards[1]
	eq(bot.device.text, "", "keine Stufe in der Kopfzeile")
	var level: String = LobbyScript.Bot.level_name(str(lobby._seats[1].level))
	var shown: Array = bot.keys.find_children("*", "Label", true, false).filter(func(l): return not l.is_queued_for_deletion() and l.text == level)
	eq(shown.size(), 1, "Stufe „%s“ steht einmal auf dem Knopf" % level)
	eq([human.info_btn.modulate.a, bot.info_btn.modulate.a], [1.0, 0.0], "„i“ nur beim Menschen")
	var dx := func(c): return roundi(c.info_btn.global_position.x - c.panel.global_position.x)
	eq(dx.call(bot), dx.call(human), "Platz des „i“ bleibt frei")
	lobby.queue_free()
	await get_tree().process_frame


## Volksnamen stehen immer ganz auf der Karte (kein „Seefahrerbu…“): jedes Volk, deutsch und englisch, auch mit großer Schrift.
func test_people_names_fit() -> void:
	var UITheme = load("res://scripts/ui/ui_theme.gd")
	var I18n = load("res://scripts/core/i18n.gd")
	var old_scale: float = UITheme.text_scale
	for lang in ["de", "en"]:
		I18n.apply(lang)
		for scale in [1.0, 1.3]:
			UITheme.text_scale = scale
			var lobby := _lobby()
			await get_tree().process_frame
			_press(0, &"accept")
			var width := -1.0
			for k in lobby._people_ids.size():
				for i in 3:
					await get_tree().process_frame
				var l: Label = lobby._cards[0].name
				var shown := l.atr(l.text).to_upper()
				var need := l.get_theme_font("font").get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				check(need <= l.size.x, "%s %d %%: „%s“ passt (%d von %d)" % [lang, roundi(scale * 100.0), shown, ceili(need), floori(l.size.x)])
				if width < 0.0:
					width = lobby._cards[0].panel.size.x
				eq(lobby._cards[0].panel.size.x, width, "Karte bleibt gleich breit")
				_press(0, &"right")
			lobby.queue_free()
			await get_tree().process_frame
	UITheme.text_scale = old_scale
	I18n.apply("de")


## Zwei (und mehr) an einem Controller: RB fügt einen weiteren Spieler am selben Gerät hinzu, ohne Umweg.
func test_two_on_one_controller() -> void:
	var lobby := _lobby()
	await get_tree().process_frame
	_press(0, &"accept")
	eq(_devices(lobby), [0], "Controller 0 tritt bei")
	_press(0, &"rb")
	eq(_devices(lobby), [0, 0], "RB: zweiter Spieler am selben Controller")
	eq(lobby.editing_seat(0), 1, "der Rahmen springt auf den neuen Platz")
	check(lobby._cards[1].focused, "neue Karte eingerahmt")
	_press(0, &"right")
	check(lobby._seats[1].idx != lobby._seats[0].idx, "⯈ stellt das Volk des neuen Platzes ein")
	_press(0, &"accept")
	check(lobby._seats[1].locked and not lobby._seats[0].locked, "A: der neue Platz ist bereit, der erste nicht")
	eq(lobby.editing_seat(0), 0, "danach stellt der erste Platz ein")
	_press(0, &"rb")
	_press(0, &"rb")
	eq(_devices(lobby), [0, 0, 0, 0], "vier Spieler an einem Controller")
	_press(0, &"rb")
	eq(lobby._seats.size(), 4, "kein fünfter Platz")
	# Der alte Weg (⯆ bis zum freien Platz, A) bleibt, solange ein Platz frei ist.
	lobby._seats.remove_at(3)
	lobby._focus.clear()
	_press(0, &"down")
	_press(0, &"down")
	_press(0, &"down")
	eq(lobby.editing_seat(0), -2, "⯆ erreicht den freien Platz")
	_press(0, &"accept")
	eq(lobby._seats.size(), 4, "A auf dem freien Platz fügt einen Spieler hinzu")
	remove_child(lobby)
	lobby.free()


## Entfernen: B löst „Bereit“, noch einmal B verlässt den Platz; ein Platz mittendrin schließt die Lücke.
func test_remove() -> void:
	var lobby := _lobby()
	await get_tree().process_frame
	_press(0, &"accept")
	_press(1, &"accept")
	_press(2, &"accept")
	eq(_devices(lobby), [0, 1, 2], "drei Controller")
	_press(1, &"accept")
	_press(1, &"back")
	check(not lobby._seats[1].locked and lobby._seats.size() == 3, "B löst Bereit")
	_press(1, &"back")
	eq(_devices(lobby), [0, 2], "B noch einmal: Platz verlassen, die Karten rücken auf")
	_press(3, &"x")
	eq(_devices(lobby), [0, 2, 3], "ein neues Gerät tritt mit jeder Taste bei, auch X")
	# Letzten Platz verlassen und wieder beitreten.
	lobby.reset()
	_press(0, &"rb")
	eq(_devices(lobby), [0], "RB tritt wie jede Taste bei")
	_press(0, &"back")
	eq(lobby._seats.size(), 0, "B: leer")
	remove_child(lobby)
	lobby.free()


## Computer: X holt einen (sofort bereit), die Karte hat die Stufe, B (Rahmen auf dem Computer) entfernt ihn.
func test_computer_cards() -> void:
	var lobby := _lobby()
	await get_tree().process_frame
	_press(0, &"accept")
	_press(0, &"x")
	eq(_devices(lobby), [0, "B"], "X: Computer auf der nächsten freien Karte")
	check(lobby._seats[1].locked, "Computer sind sofort bereit")
	eq(lobby.editing_bot(0), 1, "der Rahmen steht auf dem Computer")
	eq(str(lobby._seats[1].level), "medium", "Stufe Mittel")
	_press(0, &"up")
	eq(str(lobby._seats[1].level), "hard", "⯅: Stufe Schwer")
	_press(0, &"up")
	eq(str(lobby._seats[1].level), "easy", "⯅: wieder Leicht")
	_press(0, &"x")
	_press(0, &"x")
	eq(lobby._seats.size(), 4, "bis zu vier Plätze")
	_press(0, &"x")
	eq(lobby._seats.size(), 4, "kein fünfter")
	_press(0, &"down")
	eq(lobby.editing_seat(0), 0, "⯆ führt vom letzten Computer zurück zum eigenen Platz (volle Runde: kein freier)")
	_press(0, &"down")
	eq(lobby.editing_bot(0), 1, "⯆: erster Computer")
	_press(0, &"back")
	eq(_devices(lobby), [0, "B", "B"], "B entfernt genau diesen Computer")
	check(str(lobby._seats[1].level) != "", "die anderen bleiben")
	# Computer ohne Mensch zählen nicht.
	lobby.reset()
	lobby.add_bot()
	lobby.add_bot()
	lobby.add_bot()
	check(not lobby.all_ready(), "ohne Mensch kein Start")
	remove_child(lobby)
	lobby.free()


## Maus und Finger: jede Karte hat ihre Knöpfe; der Befehl nennt die Karte.
func test_slot_commands() -> void:
	var lobby := _lobby()
	await get_tree().process_frame
	_press(KB, &"slot:0:human")
	eq(_devices(lobby), [KB], "„+ Spieler“: die Maus tritt bei")
	_press(KB, &"slot:1:human")
	eq(_devices(lobby), [KB, KB], "„+ Spieler“ noch einmal: zweiter Spieler an der Maus")
	_press(KB, &"slot:2:bot")
	eq(_devices(lobby), [KB, KB, "B"], "„+ Computer“")
	eq(str(lobby._seats[2].level), "medium", "Stufe Mittel")
	_press(KB, &"slot:2:lvl+")
	eq(str(lobby._seats[2].level), "hard", "Pfeil rechts: Schwer")
	_press(KB, &"slot:2:lvl+")
	eq(str(lobby._seats[2].level), "easy", "Pfeil rechts: Leicht (umlaufend)")
	_press(KB, &"slot:2:lvl-")
	eq(str(lobby._seats[2].level), "hard", "Pfeil links: Schwer")
	var idx: int = lobby._seats[2].idx
	_press(KB, &"slot:2:volk+")
	check(lobby._seats[2].idx != idx, "Volk des Computers wechseln")
	idx = lobby._seats[0].idx
	_press(KB, &"slot:0:volk+")
	check(lobby._seats[0].idx != idx, "Volk des Spielers wechseln")
	_press(KB, &"slot:0:ready")
	check(lobby._seats[0].locked, "Bereit-Knopf")
	idx = lobby._seats[0].idx
	_press(KB, &"slot:0:volk+")
	eq(lobby._seats[0].idx, idx, "bereit: das Volk bleibt")
	_press(KB, &"slot:0:ready")
	check(not lobby._seats[0].locked, "Bereit-Knopf löst Bereit wieder")
	_press(KB, &"slot:1:x")
	eq(_devices(lobby), [KB, "B"], "✕ entfernt den Spieler")
	_press(KB, &"slot:1:x")
	eq(_devices(lobby), [KB], "✕ entfernt den Computer")
	_press(KB, &"slot:7:x")
	_press(KB, &"slot:x")
	_press(KB, &"slot:0:unsinn")
	eq(lobby._seats.size(), 1, "Unsinn und falsche Karten ändern nichts")
	# Ohne Mensch: „+ Computer“ setzt erst die Maus dazu, dann den Computer.
	lobby.reset()
	_press(KB, &"slot:0:bot")
	eq(_devices(lobby), [KB, "B"], "„+ Computer“ ohne Spieler: Maus und Computer")
	# Füllt die Runde: weitere Knöpfe tun nichts.
	_press(KB, &"slot:2:human")
	_press(KB, &"slot:3:bot")
	_press(KB, &"slot:4:human")
	eq(lobby._seats.size(), 4, "höchstens vier Plätze")
	remove_child(lobby)
	lobby.free()


## Start erst, wenn genug da sind und alle bereit; Computer zählen mit, mindestens ein Mensch.
func test_start_needs_ready() -> void:
	var lobby := _lobby()
	await get_tree().process_frame
	var started := []
	lobby.start_requested.connect(func(seats, _o): started.append(seats))
	_press(0, &"accept")
	_press(0, &"rb")
	_press(0, &"x")
	eq(lobby._seats.size(), 3, "zwei Spieler und ein Computer")
	check(not lobby.all_ready(), "noch nicht bereit")
	_press(0, &"start")
	eq(started.size(), 0, "Start ohne Bereit startet nicht")
	_press(0, &"accept")
	check(lobby._seats[0].locked and not lobby._seats[1].locked, "A auf dem Computer meldet den ersten eigenen Platz bereit")
	_press(0, &"accept")
	check(lobby.all_ready(), "beide bereit: Start frei")
	lobby._process(lobby.COUNTDOWN + 0.1)
	lobby._process(lobby.COUNTDOWN + 0.1)
	eq(started.size(), 1, "der Balken startet die Partie")
	if started.size() == 1:
		eq(started[0].size(), 3, "drei Plätze")
		eq(started[0].filter(func(s): return s.bot).size(), 1, "ein Computer")
		eq(started[0].filter(func(s): return not s.bot and int(s.device) == 0).size(), 2, "zwei Spieler am Controller")
	remove_child(lobby)
	lobby.free()


## Mehrere Geräte: jedes hat seinen eigenen Rahmen und kommt mit seinen Karten zurecht.
func test_mixed_devices() -> void:
	var lobby := _lobby()
	await get_tree().process_frame
	_press(0, &"accept")
	_press(KB, &"accept")
	_press(0, &"rb")
	_press(KB, &"slot:3:bot")
	eq(_devices(lobby), [0, KB, 0, "B"], "Controller 0 mit zwei Spielern, Maus, Computer")
	eq(lobby.editing_seat(0), 2, "Controller 0 hat den Rahmen auf seinem zweiten Platz")
	eq(lobby.editing_bot(KB), 3, "die Maus hat den Rahmen auf dem Computer")
	_press(0, &"left")
	_press(KB, &"up")
	eq(str(lobby._seats[3].level), "hard", "die Maus (⯅) stellt die Stufe, der Controller nicht")
	_press(KB, &"down")
	eq(lobby.editing_seat(KB), 1, "⯆ der Maus: zurück zum eigenen Platz")
	remove_child(lobby)
	lobby.free()


## Die Karten tragen die Knöpfe, die Maus und Finger brauchen: freie Karte (+ Spieler, + Computer),
## belegte Karte (✕, Bereit), Computer (Stufe links/rechts, ✕). Mindestens 44 hoch.
func test_cards_show_buttons() -> void:
	var lobby := _lobby()
	await get_tree().process_frame
	var cmds := func(card: Dictionary) -> Array:
		var out: Array = []
		for part in [card.remove_slot, card.empty_btns, card.keys]:
			_collect(part, out)
		return out
	check(lobby._cards[0].empty_btns.visible, "freie Karte: Knöpfe")
	check(not lobby._cards[1].empty_btns.visible, "nur die erste freie Karte trägt die Knöpfe")
	eq(cmds.call(lobby._cards[0]).map(func(c): return c[0]), ["slot:0:human", "slot:0:bot"], "„+ Spieler“, „+ Computer“")
	for c in cmds.call(lobby._cards[0]):
		check(c[1] >= 44.0, "Knopf %s mindestens 44 hoch" % c[0])
	_press(0, &"accept")
	_press(0, &"x")
	await get_tree().process_frame
	var human: Array = cmds.call(lobby._cards[0]).map(func(c): return c[0])
	check(human.has("slot:0:x") and human.has("slot:0:ready") and human.has("slot:0:name") and human.has("slot:0:info"), "Spieler: ✕, Bereit, Name, Infos (%s)" % str(human))
	var bot: Array = cmds.call(lobby._cards[1]).map(func(c): return c[0])
	check(bot.has("slot:1:x") and bot.has("slot:1:lvl-") and bot.has("slot:1:lvl+"), "Computer: ✕, Stufe links und rechts (%s)" % str(bot))
	check(not bot.has("slot:1:ready"), "Computer brauchen kein Bereit")
	for c in cmds.call(lobby._cards[0]) + cmds.call(lobby._cards[1]):
		check(c[1] >= 44.0, "Knopf %s mindestens 44 hoch" % c[0])
	eq(cmds.call(lobby._cards[2]).map(func(c): return c[0]), ["slot:2:human", "slot:2:bot"], "die nächste freie Karte trägt die Knöpfe")
	remove_child(lobby)
	lobby.free()


func _collect(node: Node, out: Array) -> void:
	for ch in node.get_children():
		if ch.is_queued_for_deletion():
			continue
		if ch is Control and ch.has_meta("cmd"):
			out.append([str(ch.get_meta("cmd")), (ch as Control).custom_minimum_size.y])
		_collect(ch, out)
