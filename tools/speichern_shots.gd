extends SceneTree
## Bildschirmfotos zu den Speicher-Randfällen: Moduswahl mit beschädigtem bzw. neuerem Archipel-Spielstand.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 --resolution 1920x1080 -s res://tools/speichern_shots.gd
##   -- --out=entwuerfe/abend_1712/rand_speichern [--lang=en]

const ASave = preload("res://scripts/archipel/a_save.gd")
const I18n = preload("res://scripts/core/i18n.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "entwuerfe/abend_1712/rand_speichern"
	var lang := "de"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
		elif a.begins_with("--lang="):
			lang = a.get_slice("=", 1)
	var dir := "user://speichern_shots_%d" % OS.get_process_id()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	main.saves_dir = dir
	root.add_child(main)
	for i in 10:
		await process_frame
	I18n.setup()
	I18n.apply(lang)
	DirAccess.make_dir_recursive_absolute(ASave.dir)
	for kind in ["broken", "newer"]:
		var f := FileAccess.open(ASave.path(), FileAccess.WRITE)
		f.store_string("{ kaputt" if kind == "broken" else JSON.stringify({"format": ASave.FORMAT, "version": ASave.VERSION + 1}))
		f.close()
		main._show_menu()
		for i in 5:
			await process_frame
		var menu = main.get("_menu_layer").get_child(0)
		menu._show_new()
		for i in 5:
			await process_frame
		var t = menu._widget
		t.mode = "archipel_load"
		t._render()
		for i in 30:
			await process_frame
		var img := root.get_texture().get_image()
		var file := ProjectSettings.globalize_path("res://").path_join(out).path_join("archipel_%s_%s.png" % [kind, lang])
		img.save_png(file)
		print("Bild: ", file)
	ASave.delete()
	DirAccess.remove_absolute(ASave.path() + ".broken")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ASave.dir))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))
	quit(0)
