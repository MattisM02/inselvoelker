extends Node
## Gesamtansicht je Brettgröße und im Archipel (Lage der Insel prüfen, siehe tools/brett_lage.gd):
##   godot --path . --resolution 1280x720 --audio-driver Dummy --screen 1 res://tools/brett_lage_shots.tscn -- --out=<ordner> [--seed=3]

var _out := "entwuerfe/brett_lage"
var _seed := 3
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var size := DisplayServer.window_get_size()
	for mode in ["standard", "gross", "riesig", "archipel"]:
		_main = load("res://scenes/main.tscn").instantiate()
		_main.game_seed = _seed
		_main.settings_path = ""
		_main.saves_dir = "user://brett_lage_saves_%s" % mode
		add_child(_main)
		await _frames(20)
		var seats := [
			{"device": InputRouter.KEYBOARD, "people": "handelsliga", "bot": false, "name": "Mattis"},
			{"device": -10, "people": "bergvolk", "bot": true, "name": "", "level": "medium"},
			{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
			{"device": -10, "people": "seefahrerbund", "bot": true, "name": "", "level": "medium"},
		]
		var opts := {"mode": "archipel", "speed": "fast"} if mode == "archipel" else {"board": mode, "speed": "fast"}
		_main._launch(seats, opts, 0)
		await _frames(60)
		var gs = _main.get("_game")
		# Klassisch: „Wer spielt mit?“ bestätigen.
		for i in 20:
			if mode == "archipel" or str(gs.get("mode")) != "intro":
				break
			InputRouter.pressed.emit(gs.intro_device(), &"accept")
			InputRouter.released.emit(gs.intro_device(), &"accept")
			await _frames(10)
		await _frames(240)
		await _shot("brett_%s_%dx%d" % [mode, size.x, size.y])
		# Ganz nah herangezoomt: der Fokus (Heimatinsel bzw. Brettmitte) bleibt mitten im freien Bereich.
		gs.view.zoom_by(-1.0)
		await _frames(150)
		await _shot("brett_%s_nah_%dx%d" % [mode, size.x, size.y])
		_main.queue_free()
		await _frames(5)
	get_tree().quit()


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out.path_join(shot_name + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("Bild: ", path)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
