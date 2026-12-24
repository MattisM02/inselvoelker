extends "res://tests/testpartie_test.gd"
## Wiederholt genau den Testschritt aus testpartie_test, nach dem einmal ein Absturz kam: Testpartie, Sieg per
## Testhilfe, Siegtafel, Revanche, sofort danach Abbau der Hauptszene und Hot-Seat-Partie.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tools/revanche_schleife.tscn -- [--runden=50]


func _ready() -> void:
	preload("res://tests/error_log.gd").add(_script_log)
	var saves := TestSaves.isolate("revanche_schleife_saves")
	load("res://scripts/ui/main_menu.gd").force_dev = true
	load("res://scripts/ui/main_menu.gd").online_enabled = false
	load("res://scripts/core/player_names.gd").path = ""
	var rounds := 50
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runden="):
			rounds = int(a.get_slice("=", 1))
	for r in rounds:
		await test_debug_win_and_hotseat()
		print("SCHLEIFE %d: %d bestanden, %d fehlgeschlagen" % [r, passed, failed])
	print("REVANCHE_SCHLEIFE fertig: %d Runden, %d fehlgeschlagen" % [rounds, failed])
	TestSaves.clear(saves)
	preload("res://tests/error_log.gd").release_all()
	Audio.quit_game(0)
