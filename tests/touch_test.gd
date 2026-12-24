extends Node
## Touch mit echten Autoloads: Fingerereignisse (InputEventScreenTouch/-Drag) gehen über Input.parse_input_event
## durch Godot (Maus-Emulation inklusive) in den InputRouter, wie im Browser am Handy.
## T1: Geräteart Touch (Hinweise als Knöpfe ohne Tastenbilder, „Tippen“-Texte, Wechsel zurück zu Taste/Maus/Pad).
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/touch_test.tscn

const GameScreen = preload("res://scripts/game/game_screen.gd")
const Game = preload("res://scripts/core/game.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const DiceInput = preload("res://scripts/game/dice_input.gd")
const LobbyScript = preload("res://scripts/ui/lobby.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const P := Game.Phase

var passed := 0
var failed := 0
var router: Node


func _ready() -> void:
	var saves := TestSaves.isolate("touch_test_saves")
	router = get_tree().root.get_node_or_null("InputRouter")
	if check(router != null, "InputRouter vorhanden"):
		await test_kind_switch()
		await test_hint_rows()
		await test_lobby_prompt()
		await test_game_hints()
	router.set_touch_mode(false)
	TestSaves.clear(saves)
	print("TOUCH_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  - FEHLER: ", msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


func frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


## Bildpunkt im Spiel (Canvas, wie screen_pos und Control-Lagen) -> Fensterpunkt, wie ihn ein Finger meldet.
func win(pos: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * pos


## Finger index auf pos (Canvas) legen bzw. heben (durch Input, mit Godots Maus-Emulation für Finger 0).
func touch(pos: Vector2, down: bool, index := 0) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = win(pos)
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func drag(pos: Vector2, rel: Vector2, index := 0) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = win(pos)
	ev.relative = win(rel) - win(Vector2.ZERO)
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


## Kurzes Tippen (ab, auf) an pos.
func tap(pos: Vector2) -> void:
	touch(pos, true)
	await frames(1)
	touch(pos, false)
	await frames(1)


func mouse_move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	router._input(ev)


func center(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


## Alle Texte einer Zeile (Labels) und ob noch ein Tastenbild Platz einnimmt.
func row_texts(row: Control) -> Array:
	var out: Array = []
	for c in row.find_children("*", "Label", true, false):
		out.append(String((c as Label).text))
	return out


func row_has_glyph(row: Control) -> bool:
	for c in row.find_children("*", "Control", true, false):
		if c.get_script() == ButtonGlyph and c.visible and (c as Control).get_combined_minimum_size().x > 0.0:
			return true
	return false


## T1: Ein Finger schaltet die Geräteart auf Touch; echte Maus, Taste und Controller schalten zurück,
## die Maus-Emulation des Fingers nicht.
func test_kind_switch() -> void:
	router.set_touch_mode(false)
	mouse_move(Vector2(20, 20))
	check(not router.touch_mode, "Start: keine Touch-Art")
	var seen := []
	var cb := func(on: bool): seen.append(on)
	router.touch_mode_changed.connect(cb)
	await tap(Vector2(30, 30))
	check(router.touch_mode and ControllerType.touch, "Tippen schaltet auf Touch")
	eq(ControllerType.eff("keyboard"), "touch", "Tastatur-Gerät zeigt Touch")
	eq(ControllerType.eff("xbox"), "xbox", "Controller bleiben, wie sie sind")
	var emu := InputEventMouseMotion.new()
	emu.device = InputEvent.DEVICE_ID_EMULATION
	emu.position = Vector2(40, 40)
	router._input(emu)
	check(router.touch_mode, "emulierte Mausbewegung des Fingers bleibt Touch")
	mouse_move(Vector2(50, 50))
	check(not router.touch_mode, "echte Maus schaltet zurück")
	await tap(Vector2(30, 30))
	var k := InputEventKey.new()
	k.physical_keycode = KEY_LEFT
	k.pressed = true
	router._input(k)
	k = k.duplicate()
	k.pressed = false
	router._input(k)
	check(not router.touch_mode, "Taste schaltet zurück")
	await tap(Vector2(30, 30))
	var jb := InputEventJoypadButton.new()
	jb.device = 0
	jb.button_index = JOY_BUTTON_A
	jb.pressed = true
	router._input(jb)
	jb = jb.duplicate()
	jb.pressed = false
	router._input(jb)
	check(not router.touch_mode, "Controller-Knopf schaltet zurück")
	eq(seen, [true, false, true, false, true, false], "Wechsel werden je einmal gemeldet")
	router.touch_mode_changed.disconnect(cb)


## T1: Hinweiszeilen bei Touch: keine Tastenbilder, Knöpfe mit Text an derselben Stelle, Tasten-Hinweise entfallen.
func test_hint_rows() -> void:
	var base := "Links/Rechts: Aktion wählen · A: ausführen · RT: Zug beenden · LB/RB: Zoom · +: Pause"
	router.set_touch_mode(false)
	var row := KeyHints.make("keyboard", base)
	add_child(row)
	check(row_has_glyph(row), "Tastatur: Tastenbilder in der Zeile")
	router.set_touch_mode(true)
	check(not row_has_glyph(row), "Touch: refresh_all baut die Zeile ohne Tastenbilder neu")
	var texts := row_texts(row)
	eq(texts, ["Ausführen", "Zug beenden", "Pause"], "Touch: nur Knöpfe, Richtungen und Zoom entfallen")
	var cmds := []
	for c in row.get_children():
		if c is Label:
			cmds.append(c.get_meta("cmd", &""))
			check((c as Label).has_theme_stylebox_override("normal"), "Touch-Hinweis „%s“ ist als Knopf gerahmt" % c.text)
	eq(cmds, [&"accept", &"rt", &"start"], "jeder Knopf löst seinen Befehl aus")
	var one := KeyHints.make("keyboard", "A: weiter")
	add_child(one)
	eq(row_texts(one), ["Tippen: Weiter"], "Zugwechsel/Überblendung: „Tippen: weiter“")
	eq(ControllerType.hint_text("keyboard", "A: Würfeln"), "Tippen: Würfeln", "Fließtext: Tippen statt Enter")
	eq(DiceInput.roll_call(-1, false, "keyboard"), "Tippen: Würfeln", "Würfelschild: Tippen")
	check(not ControllerType.hint_text("keyboard", "B: zurück").contains("Esc"), "Fließtext ohne Esc")
	router.set_touch_mode(false)
	check(row_has_glyph(row), "zurück zur Tastatur: Tastenbilder wieder da")
	check(DiceInput.roll_call(-1, false, "keyboard").contains("Enter"), "Würfelschild wieder mit Enter")
	row.free()
	one.free()


## T1: Freier Lobbyplatz sagt bei Touch „Zum Mitspielen tippen“ statt „Beliebige Taste drücken“.
func test_lobby_prompt() -> void:
	router.set_touch_mode(false)
	var lobby = LobbyScript.new()
	add_child(lobby)
	await frames(2)
	var c: Dictionary = lobby._cards[0]
	check(String(c.join_text.text).contains("Taste"), "Tastatur: beliebige Taste")
	router.set_touch_mode(true)
	await frames(1)
	check(String(c.join_text.text).contains("tippen"), "Touch: Zum Mitspielen tippen (ist „%s“)" % c.join_text.text)
	router.set_touch_mode(false)
	lobby.queue_free()
	await frames(2)


## T1 im Spiel: Tastenzeile mit Knöpfen, Tippen auf „Pause“ öffnet die Pause; „nur beim Halten“ wirkt bei Touch nicht.
func test_game_hints() -> void:
	router.set_touch_mode(false)
	var gs = GameScreen.new()
	add_child(gs)
	gs.start([
		{"device": router.KEYBOARD, "people": "handelsliga"},
		{"device": 0, "people": "bergvolk"},
		{"device": 1, "people": "waldlaeufer"},
	], {"start_roll": false, "hold_to_show": true}, 7)
	var first: int = gs.mode_player
	gs.seats[0].device = gs.seats[first].device
	gs.seats[first].device = router.KEYBOARD
	await frames(10)
	await tap(Vector2(5, 5))
	eq(gs.mode, "board", "Tippen bestätigt das Abdeckbild")
	await frames(3)
	check(router.touch_mode, "im Spiel: Touch-Art")
	check(not row_has_glyph(gs.hud._hint_row), "Tastenzeile ohne Tastenbilder")
	var texts := row_texts(gs.hud._hint_row)
	check(not texts.has("Esc") and not texts.has("Tab") and not texts.has("Enter"), "keine Tastennamen in der Zeile (%s)" % str(texts))
	var pause: Label = null
	for c in gs.hud._hint_row.get_children():
		if c is Label and c.get_meta("cmd", &"") == &"start":
			pause = c
	if check(pause != null, "Knopf „Pause“ in der Tastenzeile"):
		var before: Vector2 = pause.global_position
		await tap(center(pause))
		check(gs.is_paused(), "Tippen auf „Pause“ öffnet die Pause")
		router.pressed.emit(router.KEYBOARD, &"back")
		router.released.emit(router.KEYBOARD, &"back")
		await frames(2)
		check(not gs.is_paused(), "Pause wieder zu")
		eq(pause.global_position, before, "Knopf bleibt, wo er war")
	gs.revealed_for = first
	check(not gs._cards_hidden(), "„Karten nur beim Halten“ wirkt bei Touch nicht")
	mouse_move(Vector2(60, 60))
	check(gs._cards_hidden(), "mit der Maus gilt die Option wieder")
	remove_child(gs)
	gs.free()
