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
const AScreen = preload("res://scripts/archipel/a_screen.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const TouchScale = preload("res://scripts/ui/touch_scale.gd")
const OptionsList = preload("res://scripts/ui/options_list.gd")
const CodeEntry = preload("res://scripts/ui/code_entry.gd")
const P := Game.Phase

var passed := 0
var failed := 0
var router: Node


func _ready() -> void:
	var saves := TestSaves.isolate("touch_test_saves")
	router = get_tree().root.get_node_or_null("InputRouter")
	# T1/T2-Prüfungen in fester UI-Größe; die Anhebung für Finger prüft test_touch_scale.
	TouchScale.force = 0
	print("touch_test: Fenster %s, UI-Größe %.2f, Pixeldichte %.2f" % [get_tree().root.size, get_tree().root.content_scale_factor, DisplayServer.screen_get_scale()])
	if check(router != null, "InputRouter vorhanden"):
		await test_kind_switch()
		await test_hint_rows()
		await test_lobby_prompt()
		await test_game_hints()
		await test_board_taps()
		await test_board_gestures()
		await test_archipel_pick()
		await test_touch_scale()
		await test_finger_tip()
		test_touch_options()
		await test_touch_options_live()
		await test_touch_keyboards()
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


## Kurzes Tippen (ab, auf) an pos; danach eine Pause, damit das nächste Tippen kein Doppeltippen ist.
func tap(pos: Vector2, pause := true) -> void:
	touch(pos, true)
	await frames(1)
	touch(pos, false)
	await frames(1)
	if pause:
		await get_tree().create_timer(0.45).timeout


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


## Klassisches Spiel mit der Tastatur (Finger) als Startspieler, im Aufbau auf dem Brett.
func _board_game():
	router.set_touch_mode(false)
	var gs = GameScreen.new()
	add_child(gs)
	gs.start([
		{"device": router.KEYBOARD, "people": "handelsliga"},
		{"device": 0, "people": "bergvolk"},
		{"device": 1, "people": "waldlaeufer"},
	], {"start_roll": false}, 7)
	var first: int = gs.mode_player
	gs.seats[0].device = gs.seats[first].device
	gs.seats[first].device = router.KEYBOARD
	await frames(10)
	await tap(Vector2(5, 5))
	await settle(gs.view)
	return gs


## Kamera fährt weich nach: warten, bis sie steht (Bildpositionen sind dann verlässlich).
func settle(view, n := 120) -> void:
	await frames(n)


## T2: Tippen markiert (Vorschau), zweites Tippen auf denselben Platz baut, Tippen daneben wechselt die Markierung;
## Ziehen, das auf einem Bauplatz beginnt, baut nichts; Trefferradius für Finger mindestens 44 px.
func test_board_taps() -> void:
	var gs = await _board_game()
	eq(gs.mode, "board", "Aufbau: auf dem Brett")
	var first: int = gs.mode_player
	var ids: Array = gs.game.valid_settlement_spots(first)
	var center_px := get_viewport().get_visible_rect().size * 0.5
	# Zwei Plätze nahe der Bildmitte (sicher im Bild, nicht unter HUD-Leisten).
	ids.sort_custom(func(a, b): return gs.view.screen_pos("vertex", a).distance_to(center_px) < gs.view.screen_pos("vertex", b).distance_to(center_px))
	var a: int = ids[0]
	var b: int = ids[1]
	var pa: Vector2 = gs.view.screen_pos("vertex", a)
	var pb: Vector2 = gs.view.screen_pos("vertex", b)
	await tap(pa)
	check(not gs.game.buildings.has(a), "erstes Tippen baut nicht")
	eq(gs._board_sel, a, "erstes Tippen markiert den Platz (Vorschau)")
	await tap(pb)
	check(not gs.game.buildings.has(a) and not gs.game.buildings.has(b), "Tippen daneben baut nicht")
	eq(gs._board_sel, b, "Tippen daneben wechselt die Markierung")
	# Ziehen über das Brett, beginnend auf dem markierten Platz: verschiebt, baut nicht.
	var pan0: Vector3 = gs.view.pan()
	touch(pb, true)
	await frames(1)
	for k in 6:
		drag(pb + Vector2(0, 12 * (k + 1)), Vector2(0, 12))
		await frames(1)
	touch(pb + Vector2(0, 72), false)
	await frames(2)
	check(not gs.game.buildings.has(b), "Ziehen ab dem markierten Platz baut nicht")
	check(gs.view.pan() != pan0, "ein Finger ziehen verschiebt das Brett")
	gs.view.reset_view()
	await settle(gs.view)
	pa = gs.view.screen_pos("vertex", a)
	pb = gs.view.screen_pos("vertex", b)
	await tap(pa)
	eq(gs._board_sel, a, "Markierung zurück auf den ersten Platz")
	# Trefferradius: knapp neben dem Platz (außerhalb der Mausreichweite) trifft der Finger noch.
	var r: float = 0.0
	router.touch_pointer = true
	r = router.touch_radius()
	var k: float = 1.0 if DisplayServer.get_name() == "headless" else get_tree().root.get_final_transform().get_scale().x
	var dpx: float = r * k / DisplayServer.screen_get_scale()
	check(dpx >= 21.9, "Trefferradius für Finger ≥ 22 Geräte-px, also ≥ 44 px Ziel (ist %.1f)" % dpx)
	router.touch_pointer = false
	var nearest_other := INF
	for v in ids:
		if v != b:
			nearest_other = minf(nearest_other, gs.view.screen_pos("vertex", v).distance_to(pb))
	var off := Vector2(minf(r * 0.9, nearest_other * 0.45), 0)
	check(gs.view.target_at(pb + off, r) == b, "neben dem Platz (%.0f px) trifft der Finger ihn noch" % off.x)
	await tap(pb + off)
	eq(gs._board_sel, b, "Tippen knapp daneben markiert den nächsten Platz")
	check(not gs.game.buildings.has(b), "noch nicht gebaut (erst markiert)")
	await tap(pb)
	check(gs.game.buildings.has(b), "zweites Tippen auf denselben Platz baut die Siedlung")
	eq(gs.game.phase, P.SETUP_ROAD, "weiter zur Straße")
	await frames(3)
	# Straße: Tippen markiert, Knopf in der Tastenzeile bestätigt die Markierung.
	var roads: Array = gs.game.valid_road_spots(first)
	var pr: Vector2 = gs.view.screen_pos("edge", roads[0])
	await tap(pr)
	check(not gs.game.roads.has(roads[0]), "Straße: erstes Tippen baut nicht")
	eq(gs.game.phase, P.SETUP_ROAD, "Straße noch offen")
	var ok_btn: Label = null
	for c in gs.hud._hint_row.get_children():
		if c is Label and c.get_meta("cmd", &"") == &"accept":
			ok_btn = c
	if check(ok_btn != null, "Knopf zum Bestätigen in der Tastenzeile"):
		await tap(center(ok_btn))
		check(gs.game.roads.has(gs._board_sel) or gs.game.roads.has(roads[0]), "Knopf baut die markierte Straße")
	remove_child(gs)
	gs.free()


## Bildwinkel eines Bretteckpunkts um die Bildmitte.
func _screen_angle(view, v: int, c: Vector2) -> float:
	return (view.screen_pos("vertex", v) - c).angle()


## T2: Zwei Finger spreizen zoomt heran, zusammen weg; Drehen dreht die Insel mit den Fingern; Doppeltippen auf
## freie Fläche = Gesamtansicht. Gleichzeitig baut nichts.
func test_board_gestures() -> void:
	var gs = await _board_game()
	var view = gs.view
	var c := get_viewport().get_visible_rect().size * 0.5
	var z0: float = view.zoom()
	var built0: int = gs.game.buildings.size()
	# Spreizen: Finger 0 links, Finger 1 rechts, auseinander.
	touch(c - Vector2(60, 0), true, 0)
	await frames(1)
	touch(c + Vector2(60, 0), true, 1)
	await frames(1)
	for k in 8:
		drag(c - Vector2(60 + 10 * (k + 1), 0), Vector2(-10, 0), 0)
		drag(c + Vector2(60 + 10 * (k + 1), 0), Vector2(10, 0), 1)
		await frames(1)
	touch(c - Vector2(140, 0), false, 0)
	touch(c + Vector2(140, 0), false, 1)
	await frames(2)
	var z1: float = view.zoom()
	check(z1 < z0 - 0.1, "Spreizen zoomt heran (Zoom %.2f -> %.2f)" % [z0, z1])
	eq(gs.game.buildings.size(), built0, "Spreizen baut nichts")
	# Zusammenführen: wieder weg.
	touch(c - Vector2(140, 0), true, 0)
	touch(c + Vector2(140, 0), true, 1)
	await frames(1)
	for k in 6:
		drag(c - Vector2(140 - 12 * (k + 1), 0), Vector2(12, 0), 0)
		drag(c + Vector2(140 - 12 * (k + 1), 0), Vector2(-12, 0), 1)
		await frames(1)
	touch(c - Vector2(68, 0), false, 0)
	touch(c + Vector2(68, 0), false, 1)
	await frames(2)
	check(view.zoom() > z1 + 0.05, "Zusammenführen zoomt weg (%.2f -> %.2f)" % [z1, view.zoom()])
	# Drehen: im Uhrzeigersinn (Bild: y nach unten) um etwa 20°.
	await settle(view)
	var v: int = 0
	var best := INF
	for id in range(gs.game.board.vertices.size()):
		var d: float = absf(view.screen_pos("vertex", id).distance_to(c) - 150.0)
		if d < best:
			best = d
			v = id
	var ang0 := _screen_angle(view, v, c)
	var yaw0: float = view.yaw()
	var r := 100.0
	touch(c + Vector2(-r, 0), true, 0)
	touch(c + Vector2(r, 0), true, 1)
	await frames(1)
	for k in 5:
		var a := deg_to_rad(4.0 * (k + 1))
		var a_prev := deg_to_rad(4.0 * k)
		drag(c + Vector2(-r, 0).rotated(a), Vector2(-r, 0).rotated(a) - Vector2(-r, 0).rotated(a_prev), 0)
		drag(c + Vector2(r, 0).rotated(a), Vector2(r, 0).rotated(a) - Vector2(r, 0).rotated(a_prev), 1)
		await frames(1)
	touch(c + Vector2(-r, 0).rotated(deg_to_rad(20)), false, 0)
	touch(c + Vector2(r, 0).rotated(deg_to_rad(20)), false, 1)
	await frames(1)
	check(absf(view.yaw() - yaw0) > deg_to_rad(10), "Zwei-Finger-Drehen dreht die Kamera (%.1f°)" % rad_to_deg(view.yaw() - yaw0))
	await settle(view)
	var turned := wrapf(_screen_angle(view, v, c) - ang0, -PI, PI)
	check(turned > deg_to_rad(5), "die Insel dreht im Bild mit den Fingern (im Uhrzeigersinn, %.1f°)" % rad_to_deg(turned))
	eq(gs.game.buildings.size(), built0, "Drehen baut nichts")
	# Doppeltippen, auch mitten aufs Brett (dort liegt überall ein Bauplatz): Gesamtansicht, baut nicht.
	var spot := c + Vector2(30, 20)
	await tap(spot, false)
	await tap(spot)
	check(is_equal_approx(view.zoom(), BoardView.default_zoom(gs.game.board.radius)) and view.yaw() == 0.0 and view.pan() == Vector3.ZERO,
		"Doppeltippen: Gesamtansicht (Zoom %.2f, Drehung %.2f)" % [view.zoom(), view.yaw()])
	eq(gs.game.buildings.size(), built0, "Doppeltippen baut nichts")
	remove_child(gs)
	gs.free()


## T2 im Archipel: Platzwahl auf der Karte – erst markieren, zweites Tippen wählt; zwei Finger zoomen.
func test_archipel_pick() -> void:
	router.set_touch_mode(false)
	var s = AScreen.new()
	add_child(s)
	s.start([{"device": router.KEYBOARD, "people": "handelsliga", "bot": false, "name": "Test 1"},
		{"device": -10, "people": "bergvolk", "bot": true, "name": ""}], {"mode": "archipel", "test": true}, 5)
	await frames(10)
	var ids: Array = range(mini(40, s.game.board.vertices.size()))
	var picked := [-1]
	s.pick_board("vertex", ids, "", func(v): picked[0] = int(v), s.show_main)
	await settle(s.view, 150)
	var c := get_viewport().get_visible_rect().size * 0.5
	ids.sort_custom(func(a, b): return s.view.screen_pos("vertex", a).distance_to(c) < s.view.screen_pos("vertex", b).distance_to(c))
	var a: int = ids[0]
	var pa: Vector2 = s.view.screen_pos("vertex", a)
	router.set_touch_mode(true)
	await tap(pa)
	eq(picked[0], -1, "Archipel: erstes Tippen wählt noch nicht")
	eq(s._sel, a, "Archipel: erstes Tippen markiert")
	await tap(pa)
	eq(picked[0], a, "Archipel: zweites Tippen auf denselben Platz wählt ihn")
	var z0: float = s.view.zoom()
	touch(c - Vector2(140, 0), true, 0)
	touch(c + Vector2(140, 0), true, 1)
	await frames(1)
	for k in 6:
		drag(c - Vector2(140 - 12 * (k + 1), 0), Vector2(12, 0), 0)
		drag(c + Vector2(140 - 12 * (k + 1), 0), Vector2(-12, 0), 1)
		await frames(1)
	touch(c - Vector2(68, 0), false, 0)
	touch(c + Vector2(68, 0), false, 1)
	await frames(2)
	check(s.view.zoom() > z0 + 0.05 or z0 >= 0.999, "Archipel: Zusammenführen zoomt weg (%.2f -> %.2f)" % [z0, s.view.zoom()])
	s.queue_free()
	await frames(2)



## T3: UI-Größe für Finger auf kleinem Bild. Handy quer (844×390, 932×430, 740×360; auch mit Pixeldichte 3)
## bekommt 125 % (logisch 576 Zeilen) und Schrift 115 %, Tablet (1180×820) und 1280×720 bleiben bei der
## eingestellten Größe; ohne Finger ändert sich nichts.
func test_touch_scale() -> void:
	var keep_user := TouchScale.user
	TouchScale.user = 1.0
	TouchScale.force = 0
	TouchScale.refresh(get_tree().root)
	for sz in [Vector2(844, 390), Vector2(932, 430), Vector2(740, 360)]:
		check(is_equal_approx(TouchScale.boost(sz, 1.0), TouchScale.MAX_FACTOR), "Handy quer %s: UI-Größe %.2f" % [sz, TouchScale.boost(sz, 1.0)])
	check(is_equal_approx(TouchScale.boost(Vector2(2532, 1170), 3.0), TouchScale.MAX_FACTOR), "Pixeldichte 3 zählt in CSS-Punkten")
	eq(TouchScale.boost(Vector2(1180, 820), 1.0), 1.0, "Tablet quer: keine Anhebung")
	eq(TouchScale.boost(Vector2(1280, 720), 1.0), 1.0, "1280×720: keine Anhebung")
	eq(TouchScale.factor_for(Vector2(844, 390), 1.0, false), 1.0, "ohne Finger: eingestellte UI-Größe")
	TouchScale.user = 1.1
	eq(TouchScale.factor_for(Vector2(844, 390), 1.0, false), 1.1, "ohne Finger: 110 % bleibt")
	TouchScale.user = 1.0
	var root := get_tree().root
	var keep_f := root.content_scale_factor
	TouchScale.window_override = Vector2(844, 390)
	TouchScale.force = 1
	TouchScale.refresh(root)
	check(is_equal_approx(root.content_scale_factor, 1.25), "mit Finger am Handy: UI-Größe 125 %% angewandt (%.2f)" % root.content_scale_factor)
	check(TouchScale.text_for(1.0, root) > 1.1, "mit Finger am Handy: Schrift 115 %")
	# 844×390 zeigt 1246×576 Canvas-Punkte: 0,677 CSS-Punkte je Canvas-Punkt, 44 + 2 Punkte = 68 Canvas-Punkte.
	var ppp := TouchScale.pt_per_px(root)
	check(absf(ppp - 844.0 / 1246.0) < 0.01, "Handy: CSS-Punkte je Canvas-Punkt %.3f (erwartet 0,677)" % ppp)
	check(TouchScale.pitch_px(root) == 68.0, "Handy: 44 Punkte samt Reserve = %d Canvas-Punkte (erwartet 68)" % int(TouchScale.pitch_px(root)))
	TouchScale.force = 0
	TouchScale.refresh(root)
	check(is_equal_approx(root.content_scale_factor, keep_f), "Finger weg (Maus): zurück auf die eingestellte Größe")
	eq(TouchScale.text_for(1.0, root), 1.0, "ohne Finger: Schrift wie eingestellt")
	TouchScale.force = 1
	TouchScale.window_override = Vector2(1920, 1080)
	TouchScale.refresh(root)
	check(is_equal_approx(root.content_scale_factor, keep_f), "Finger auf großem Bild: keine Anhebung")
	TouchScale.force = 0
	TouchScale.window_override = Vector2.ZERO
	TouchScale.refresh(root)
	TouchScale.user = keep_user
	check(is_equal_approx(root.content_scale_factor, keep_f), "Test hinterlässt die UI-Größe wie vorher")
	eq(DiceInput.can_shake(-1), false, "Finger/Tastatur: kein Schütteln zum Würfeln")


## T3: Fingerkuppe. Trifft die Fingermitte nichts, gewinnt der nächste Knopf bis 22 Punkte daneben; so ist ein
## 20 Punkte hoher Knopf für den Finger über 44 Punkte hoch, sieht aber gleich aus. Weiter weg trifft nichts.
func test_finger_tip() -> void:
	router.set_touch_mode(true)
	var rects := {&"t3_oben": Rect2(400, 300, 80, 20), &"t3_unten": Rect2(400, 360, 80, 20)}
	var on_move := func(p: Vector2):
		for k in rects:
			if (rects[k] as Rect2).has_point(p):
				router.claim_pointer(k)
	var got := []
	var on_press := func(_d: int, cmd: StringName):
		if str(cmd).begins_with("t3_"):
			got.append(cmd)
	router.pointer_moved.connect(on_move)
	router.pressed.connect(on_press)
	check(router.touch_radius() == 0.0, "ohne Finger kein Fingerradius")
	await tap(Vector2(440, 310))
	eq(got, [&"t3_oben"], "Mitte trifft den Knopf")
	got.clear()
	await tap(Vector2(440, 334))
	eq(got, [&"t3_oben"], "14 Punkte unter dem Knopf: trifft ihn noch (näher als der untere)")
	got.clear()
	await tap(Vector2(440, 348))
	eq(got, [&"t3_unten"], "näher am unteren: der untere gewinnt")
	got.clear()
	await tap(Vector2(560, 310))
	eq(got, [], "80 Punkte daneben: kein Treffer")
	got.clear()
	await tap(Vector2(400 + 80 + 18, 310))
	eq(got, [&"t3_oben"], "18 Punkte rechts daneben: trifft noch")
	router.pointer_moved.disconnect(on_move)
	router.pressed.disconnect(on_press)


## T3/Entscheidung 11: Mit Finger gibt es „Entwicklungskarten nur beim Halten“ nicht, die Optionszeile entfällt.
func test_touch_options() -> void:
	for f in [0, 1]:
		TouchScale.force = f
		var o = OptionsList.new()
		o.save_path = ""
		o.setup({})
		add_child(o)
		o._open_page("main")
		eq(o.rows.has("hold_to_show"), f == 0, "Optionen %s: Zeile „nur beim Halten“" % ("mit Finger" if f == 1 else "ohne Finger"))
		o.free()
	TouchScale.force = 0


## Der erste Finger blendet die Zeile sofort aus (nicht erst beim nächsten Aufbau der Liste), Maus/Taste wieder ein;
## die Auswahl bleibt auf derselben Zeile.
func test_touch_options_live() -> void:
	router.set_touch_mode(false)
	TouchScale.force = -1
	var o = OptionsList.new()
	o.save_path = ""
	o.setup({})
	add_child(o)
	await frames(2)
	o._index = o.rows.find("open_res")
	check(o.rows.has("hold_to_show"), "ohne Finger: Zeile „nur beim Halten“ da")
	router.set_touch_mode(true)
	await frames(2)
	check(not o.rows.has("hold_to_show"), "erster Finger: Zeile sofort weg")
	eq(o.rows[o._index], "open_res", "Auswahl bleibt auf derselben Zeile")
	router.set_touch_mode(false)
	await frames(2)
	check(o.rows.has("hold_to_show"), "zurück zur Maus: Zeile sofort wieder da")
	o.queue_free()
	await frames(1)
	TouchScale.force = 0


## Kleinste Taste (Breite, Höhe) in CSS-Punkten bei Handy quer 844×390 mit Finger (Canvas 1246×576, Maßstab 0,677).
func _min_key(rows: Array) -> Vector2:
	var m := Vector2(INF, INF)
	for line in rows:
		for b in line:
			var r: Rect2 = (b as Control).get_global_transform_with_canvas() * Rect2(Vector2.ZERO, (b as Control).size)
			m = m.min(r.size)
	return m * (390.0 / 576.0)


## Kleinster Abstand (Punkte) von Taste zu Taste in einer Reihe und von Reihe zu Reihe, Handy quer wie _min_key.
func _min_pitch(rows: Array) -> Vector2:
	var m := Vector2(INF, INF)
	for i in rows.size():
		var line: Array = rows[i]
		for j in range(1, line.size()):
			m.x = minf(m.x, (line[j] as Control).get_global_rect().position.x - (line[j - 1] as Control).get_global_rect().position.x)
		if i > 0:
			m.y = minf(m.y, (line[0] as Control).get_global_rect().position.y - (rows[i - 1][0] as Control).get_global_rect().position.y)
	return m * (390.0 / 576.0)


## T5: Namens- und Code-Tastatur mit Finger am Handy quer: große Tafel mittig, Tasten rund 44 Punkte, ganz im Bild.
func test_touch_keyboards() -> void:
	var keep_text := preload("res://scripts/ui/ui_theme.gd").text_scale
	preload("res://scripts/ui/ui_theme.gd").text_scale = TouchScale.TEXT
	for f in [0, 1]:
		TouchScale.force = f
		var vp := SubViewport.new()
		vp.size = Vector2i(1246, 576)
		add_child(vp)
		var lobby = LobbyScript.new()
		vp.add_child(lobby)
		await frames(3)
		lobby.handle_pressed(-1, &"accept")
		await frames(2)
		lobby.open_name_entry(0)
		await frames(4)
		var e = lobby.name_entry(-1)
		if check(e != null, "Namenstafel offen (%s)" % ("Finger" if f == 1 else "Maus")):
			eq(e.compact, f == 0, "Finger: große Tafel statt der kleinen in der Karte")
			var k := _min_key(e._rows.slice(e.quick_rows().size()))
			print("touch_test: Namenstasten %s: %s" % ["Finger" if f == 1 else "Maus", k])
			if f == 1:
				check(k.x >= 44.0 and k.y >= 36.0, "Finger: Namenstasten groß genug (%.0f × %.0f Punkte)" % [k.x, k.y])
				var np := _min_pitch(e._rows.slice(e.quick_rows().size()))
				print("touch_test: Namenstasten Abstand Finger: ", np)
				check(np.x >= 44.0 and np.y >= 44.0, "Finger: Namenstasten treffen 44 Punkte (%.1f × %.1f)" % [np.x, np.y])
				var view := Rect2(Vector2.ZERO, Vector2(vp.size))
				for line in e._rows:
					for b in line:
						check(view.encloses((b as Control).get_global_rect()), "Namenstaste „%s“ im Bild" % b.get_child(0).text)
				eq(e.get_parent(), lobby, "große Tafel liegt über der Lobby")
		vp.queue_free()
		await frames(2)
		vp = SubViewport.new()
		vp.size = Vector2i(1246, 576)
		add_child(vp)
		var c = CodeEntry.new()
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vp.add_child(center)
		center.add_child(c)
		await frames(4)
		var ck := _min_key(c._rows)
		if f == 1:
			check(ck.x >= 44.0 and ck.y >= 32.0, "Finger: Code-Tasten groß (%.0f × %.0f Punkte)" % [ck.x, ck.y])
			# Fingerkuppe teilt die Lücke: Abstand von Reihe zu Reihe und Taste zu Taste mindestens 44 Punkte.
			var pitch := _min_pitch(c._rows)
			check(pitch.x >= 44.0 and pitch.y >= 44.0, "Finger: Code-Tasten treffen 44 Punkte (%.1f × %.1f)" % [pitch.x, pitch.y])
			eq(c.key_rows.size(), 4, "Finger: Code-Tastatur in vier Reihen")
			var all_keys: Array = []
			for line in c.key_rows:
				all_keys.append_array(line)
			for dead in CodeEntry.DEAD_KEYS + ["-"]:
				check(not dead in all_keys, "Finger: keine graue Taste „%s“" % dead)
		else:
			check(not c.finger, "ohne Finger: Code-Tastatur wie bisher")
		check(Rect2(Vector2.ZERO, Vector2(vp.size)).encloses(c.get_global_rect()), "Code-Tafel ganz im Bild")
		print("touch_test: Code-Tasten %s: %s" % ["Finger" if f == 1 else "Maus", ck])
		vp.queue_free()
		await frames(2)
	TouchScale.force = 0
	preload("res://scripts/ui/ui_theme.gd").text_scale = keep_text


## Klau-Minispiel mit dem Finger: erstes Tippen hebt die Karte, zweites auf dieselbe zieht sie; Gegner per Tippen
## aufs Medaillon; der Fächer passt auch auf kleine Flächen.
func test_klau_touch() -> void:
	var gs = await _board_game()
	var p: int = gs.mode_player
	var victims: Array = []
	for v in gs.game.players.size():
		if v != p:
			victims.append(v)
	for v in victims:
		gs.game.players[v].res = [1, 1, 1, 1, 1]
	gs._steal_fan(p, victims)
	await frames(40)
	var show = gs._steal_show
	check(is_instance_valid(show) and not show.busy(), "Klau: Fächer offen")
	eq(show.count(), 5, "Klau: fünf Karten")
	var st: Control = show._stage
	var k: float = show._k
	# Karte links außen antippen: erst markiert, dann gezogen.
	var target := 0
	var pos: Vector2 = st.global_position + (show._cards[target].pos as Vector2) * k
	await tap(pos)
	eq(show.index(), target, "Klau: erstes Tippen hebt die Karte")
	check(not show.busy(), "Klau: erstes Tippen zieht noch nicht")
	pos = st.global_position + (show._cards[target].pos as Vector2) * k
	await tap(pos, false)
	check(show.busy(), "Klau: zweites Tippen zieht die Karte")
	eq(show.index(), target, "Klau: die angetippte Karte wird gezogen")
	await frames(120)
	# Gegner wechseln per Tippen aufs Medaillon.
	gs._advance()
	gs.game.phase = P.STEAL
	gs._steal_fan(p, victims)
	await frames(40)
	show = gs._steal_show
	if victims.size() > 1 and check(show._medals.size() > 1, "Klau: mehrere Medaillons"):
		var second: Control = show._medals[1]
		await tap(center(second))
		eq(show.victim(), int(victims[1]), "Klau: Tippen aufs Medaillon wählt den Gegner")
	remove_child(gs)
	gs.free()


## Abwurf nach einer 7 mit dem Finger: nichts vorbelegt, Karte antippen = +1, „−“-Feld = −1.
func test_abwurf_touch() -> void:
	var gs = await _board_game()
	var p: int = gs.mode_player
	gs.game.players[p].res = [4, 3, 0, 0, 0]
	gs.game.discard_needed[p] = 3
	gs.game.phase = P.DISCARD
	gs.game.active = p
	TouchScale.force = 1
	gs._advance()
	await frames(6)
	var pk = gs._widget
	if not check(pk != null and pk.has_method("setup_counts"), "Abwurf: Auswahl offen"):
		remove_child(gs)
		gs.free()
		TouchScale.force = 0
		return
	eq(pk._counts, [0, 0, 0, 0, 0], "Abwurf: nichts vorbelegt")
	eq(pk._minus.size(), 5, "Abwurf: „−“-Feld je Rohstoff")
	var cell0: Control = pk._row.get_child(0)
	await tap(center(cell0.get_child(0).get_child(0)))
	await tap(center(cell0.get_child(0).get_child(0)))
	eq(pk._counts[0], 2, "Abwurf: Karte zweimal antippen = 2")
	var minus0: Control = pk._minus[0]
	check(minus0.size.x >= 44.0 or minus0.size.y >= 30.0, "Abwurf: „−“-Feld hat Fläche")
	await tap(center(minus0))
	eq(pk._counts[0], 1, "Abwurf: „−“ antippen = −1")
	TouchScale.force = 0
	remove_child(gs)
	gs.free()
