extends SceneTree
## Bilder der Spielstand-Karten: heil, aus der Sicherung, beschädigt, frei bzw. neuere Version.
##   godot --path . --audio-driver Dummy --resolution 1280x720 -s res://tools/save_shots.gd -- --out=<Ordner>

const SaveSlots = preload("res://scripts/core/save_slots.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const Game = preload("res://scripts/core/game.gd")


func _init() -> void:
	_run.call_deferred()


func _text(file: String, text: String) -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _run() -> void:
	var out := "user://save_shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	var dir := "user://save_shots_%d" % OS.get_process_id()
	SaveSlots.dir = dir
	var g = Game.new()
	var people := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
	g.setup(Game.load_config("res://data/balance.json", "standard"), people, 5)
	var seats: Array = people.map(func(p): return {"people": p, "bot": false})
	for s in [1, 1, 2, 2, 3]:
		g.turn_number += 7
		SaveSlots.write(s, {"meta": SaveSlots.make_meta(g, seats), "state": SaveGame.to_dict(g), "seats": seats})
	_text(SaveSlots.path(2), "{kaputt")
	_text(SaveSlots.path(3), "{kaputt")
	_text(SaveSlots.path(4), JSON.stringify({"format": SaveSlots.FORMAT, "version": SaveGame.VERSION + 1, "payload": ""}))
	var main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	main.saves_dir = dir
	root.add_child(main)
	for i in 60:
		await process_frame
	main.get("_menu_layer").get_child(0)._on_main_choice("load")
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join("spielstaende.png"))
	for s in range(1, SaveSlots.SLOTS + 1):
		SaveSlots.delete(s)
	DirAccess.remove_absolute(dir)
	quit()
