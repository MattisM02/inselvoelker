extends Node
## Probe des Musiksystems mit Fenster (Ausklingen, Pause, nächstes Stück, Überblendung).
## Start: Godot --audio-driver Dummy --screen 1 res://tools/musik_probe.tscn

func _ready() -> void:
	var a = get_node("/root/Audio")
	a.set_music("menu")
	await get_tree().create_timer(0.5).timeout
	print("PROBE start ", a.piece_path, " playing=", a._music.playing, " db=", a._music.volume_db)
	a._tail_timer.start(0.1)
	await get_tree().create_timer(6.8).timeout
	print("PROBE nach Ausklingen piece='", a.piece_path, "' playing=", a._music.playing, " pause=", snappedf(a._pause_timer.time_left, 0.1))
	a._pause_timer.start(0.1)
	await get_tree().create_timer(3.5).timeout
	print("PROBE nächstes ", a.piece_path, " playing=", a._music.playing, " db=", snappedf(a._music.volume_db, 0.1), " cutoff=", a._warmth.cutoff_hz)
	a.set_music("game")
	await get_tree().create_timer(4.5).timeout
	print("PROBE Spiel ", a.piece_path, " playing=", a._music.playing, " alt=", a._music_old.playing, " tail=", snappedf(a._tail_timer.time_left, 1))
	a.quit_game()
