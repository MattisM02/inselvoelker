extends Node
## Bilder des Klau-Fächers auf iPad-Fläche (quer, hoch) und Handy quer, mit Finger-Anhebung.
## Aufruf: godot --audio-driver Dummy --screen 1 --resolution 1280x960 --path . res://tools/klau_touch_shots.tscn -- --out=entwuerfe/klau_touch
const GameScreen = preload("res://scripts/game/game_screen.gd")
const TouchScale = preload("res://scripts/ui/touch_scale.gd")


func _ready() -> void:
	var out := "entwuerfe/klau_touch"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var router := get_tree().root.get_node("InputRouter")
	router.set_touch_mode(true)
	var gs = GameScreen.new()
	add_child(gs)
	gs.start([
		{"device": router.KEYBOARD, "people": "handelsliga"},
		{"device": 0, "people": "bergvolk"},
		{"device": 1, "people": "waldlaeufer"},
	], {"start_roll": false}, 7)
	for i in 30:
		await get_tree().process_frame
	var p: int = gs.mode_player
	var victims: Array = []
	for v in gs.game.players.size():
		if v != p:
			victims.append(v)
			gs.game.players[v].res = [2, 1, 2, 1, 1]
	gs._steal_fan(p, victims)
	for i in 60:
		await get_tree().process_frame
	var size := get_tree().root.get_visible_rect().size
	get_viewport().get_texture().get_image().save_png("%s/klau_%dx%d.png" % [out, size.x, size.y])
	print("KLAU_SHOT ", size, " k=", gs._steal_show._k)
	get_tree().quit()
