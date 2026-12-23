extends Node
## Ladezeiten messen (mit Fenster): Programmstart bis Hauptmenü, „Neues Spiel“ je Brettgröße, Laden eines
## Spielstands und Archipel. Je Fall: Dauer des Aufrufs, Zeit bis das Bild ruhig läuft (10 Bilder unter 20 ms)
## und das längste Bild in den 3 Sekunden danach.
## Aufruf: godot --path . --audio-driver Dummy --screen 1 --resolution 1280x720 res://tools/load_probe.tscn

const SaveSlots = preload("res://scripts/core/save_slots.gd")

var _main: Node


func _ready() -> void:
	var engine_ms := Time.get_ticks_msec()
	var t := Time.get_ticks_usec()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var t_load := Time.get_ticks_usec()
	_main = packed.instantiate()
	var t_inst := Time.get_ticks_usec()
	_main.game_seed = 11
	_main.settings_path = ""
	_main.saves_dir = "user://ladeprobe"
	add_child(_main)
	for i in range(1, SaveSlots.SLOTS + 1):
		SaveSlots.delete(i)  # Reste eines abgebrochenen Laufs: sonst fragt „Neues Spiel“ nach dem Überschreiben
	print("LADEN Start: Szene laden %.0f ms, Instanz %.0f ms, in den Baum %.0f ms" % [(t_load - t) / 1000.0, (t_inst - t_load) / 1000.0, (Time.get_ticks_usec() - t_inst) / 1000.0])
	await _report("Start bis Hauptmenü (Engine davor %d ms)" % engine_ms, t)
	for board in ["standard", "gross", "riesig"]:
		_main.call("_show_menu")
		await _frames(20)
		t = Time.get_ticks_usec()
		_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "normal", "board": board})
		await _report("Neues Spiel (%s)" % board, t)
	var gs = _main.get("_game")
	var err: String = gs.save_now() if gs != null else "kein Spiel"
	var slot: int = gs.save_slot if gs != null else 0
	_main.call("_show_menu")
	await _frames(20)
	if err == "":
		t = Time.get_ticks_usec()
		var info: Dictionary = SaveSlots.read(slot)
		if info.status != "ok":
			print("LADEN Platz %d: %s" % [slot, info.status])
		# Wie im Spiel: Platzwahl öffnen und ihr Ergebnis übernehmen (Geräte für Menschen und Computer).
		_main.show_assign(slot)
		var layer = _main.get("_lobby_layer")
		var seats: Array = layer.get_child(0).result() if layer != null and layer.get_child_count() > 0 else info.data.seats
		_main.call("_start_loaded", seats, info.data, slot)
		await _report("Spielstand laden (riesig)", t)
	else:
		print("LADEN übersprungen: ", err)
	_main.call("_show_menu")
	await _frames(20)
	t = Time.get_ticks_usec()
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "archipel", "opponents": 3, "speed": "normal"})
	await _report("Archipel", t)
	for i in range(1, SaveSlots.SLOTS + 1):
		SaveSlots.delete(i)
	get_tree().quit()


## Aufruf fertig (call), bis ruhig (stable) und längstes Bild danach.
func _report(label: String, t: int) -> void:
	var call_ms := (Time.get_ticks_usec() - t) / 1000.0
	# Das Fenster auf dem Zweitbildschirm hat keinen Fokus: ohne das liefe das Spiel im Hintergrundtakt (30 Bilder/s).
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var last := Time.get_ticks_usec()
	var calm := 0
	var stable_ms := -1.0
	var worst := 0.0
	var after := -1
	while true:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1000.0
		last = now
		if stable_ms < 0.0:
			calm = calm + 1 if dt < 20.0 else 0
			if calm >= 10:
				stable_ms = (now - t) / 1000.0
				after = now
		else:
			worst = maxf(worst, dt)
			if (now - after) / 1e6 > 3.0:
				break
		if (now - t) / 1e6 > 30.0:
			break
	print("LADEN %s: Aufruf %.0f ms, ruhig nach %.0f ms, danach längstes Bild %.1f ms" % [label, call_ms, stable_ms, worst])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
