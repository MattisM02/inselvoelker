extends Node
## Standbild des geteilten Bildschirms im Dorf (zwei Menschen, ein Computer). Mit Fenster:
##   godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_sofa_shots.tscn -- --out=<ordner>
## Schreibt sofa_wartet.png (zweite Hälfte wartet auf ihr Gerät) und sofa.png (beide spielen, Leiste offen).

const DScreen = preload("res://scripts/dorf/d_screen.gd")

var _out := "user://"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(4)
	get_viewport().get_texture().get_image().save_png(_out.path_join(name))
	print("Bild: ", _out.path_join(name))


func _run() -> void:
	get_window().size = Vector2i(1920, 1080)
	var scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": -1, "people": "waldlaeufer", "bot": false, "name": "Eins"},
		{"device": -1, "people": "bergvolk", "bot": false, "name": "Zwei"},
		{"device": -10, "people": "handelsliga", "bot": true, "level": "medium"}], {"test": true, "fresh": true}, 7)
	print("gestartet")
	await _frames(30)
	print("Bilder gezeichnet ", scr._half, " vp=", scr._half.vp.size, " hud=", scr.hud.size, " pane hud=", scr.pane.hud.size, " root=", get_viewport().get_visible_rect().size)
	await _shot("sofa_wartet.png")
	InputRouter.pressed.emit(0, &"accept")
	for k in 600:
		scr.game.step()
		for p in scr.bots:
			scr.bots[p].tick()
	scr.world.sync()
	InputRouter.pressed.emit(0, &"y")
	await _frames(30)
	await _shot("sofa.png")
	get_tree().quit()
