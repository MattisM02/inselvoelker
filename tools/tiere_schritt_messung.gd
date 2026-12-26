extends Node
## Aufbau („Dorf“): misst im echten Spiel (Standardkarte, Stillstand am Lager), was die Tiere kosten:
## Bilder je Sekunde mit laufender Welt (ohne Bildabgleich) und die Zeit von TierLeben.schritt() je Bild.
## Braucht ein Fenster.
## Aufruf: godot --audio-driver Dummy --screen 1 --path . res://tools/tiere_schritt_messung.tscn

const DScreen = preload("res://scripts/dorf/d_screen.gd")

var scr


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("tiere_schritt_messung: ein Fenster nötig")
		get_tree().quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": -1, "people": "bergvolk", "bot": false, "name": "Mattis"}], {"test": true}, 7)
	_run.call_deferred()


func _run() -> void:
	var leben = scr.world.leben
	# Einlaufen, dann fünf Sekunden Bilder zählen (Welt und Tiere laufen wie im Spiel).
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000:
		await get_tree().process_frame
	var bilder := 0
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5000:
		await get_tree().process_frame
		bilder += 1
	var fps := bilder / 5.0
	# Jetzt nur die Tiere: Welt anhalten, schritt() von Hand und gestoppt.
	scr.set_process(false)
	leben.set_process(false)
	var summe := 0
	for i in 600:
		var a := Time.get_ticks_usec()
		leben.schritt(1.0 / 60.0)
		summe += Time.get_ticks_usec() - a
		await get_tree().process_frame
	print("TIERE_MESSUNG %d Tiere: %.0f Bilder je Sekunde, schritt() im Mittel %.2f ms" % [leben.anzahl(), fps, summe / 600.0 / 1000.0])
	get_tree().quit()
