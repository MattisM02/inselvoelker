extends Node
## Aufnahme der Lobby (mit Fenster) zum Prüfen der Fußzeile.
## Aufruf: godot --path . --resolution 1280x720 --audio-driver Dummy res://tools/lobby_shot.tscn -- --out=<datei.png>
##   [--menu] (Hauptmenü statt Lobby) [--release] (Menü wie im exportierten Spiel) [--lang=en] [--bot] (zusätzlich einen Computer holen, Einstellung offen)
##   [--board=<0|1|2>] (Brettgröße: Normal, Groß, Sehr groß) [--rt=<n>] (Siegpunkt-Ziel n-mal erhöhen)

var _out := "user://lobby.png"
var _lang := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--lang="):
			_lang = a.get_slice("=", 1)
	if "--release" in OS.get_cmdline_user_args():
		load("res://scripts/ui/main_menu.gd").force_release = true  # Menü wie im exportierten Spiel
	var main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	add_child(main)
	if _lang != "":
		preload("res://scripts/core/i18n.gd").apply(_lang)
	await _frames(20)
	if "--menu" in OS.get_cmdline_user_args():
		await _frames(40)
		get_viewport().get_texture().get_image().save_png(_out)
		var menu = main.get("_menu_layer").get_child(0)
		print("MENU_SHOT ", _out, " Einträge ", menu.items().size(), " Knopf ", menu._buttons[0].size, " min ", menu._buttons[0].custom_minimum_size)
		Audio.quit_game(0)
		return
	main._show_lobby()
	await _frames(20)
	InputRouter.pressed.emit(InputRouter.KEYBOARD, &"accept")
	InputRouter.released.emit(InputRouter.KEYBOARD, &"accept")
	await _frames(10)
	if "--bot" in OS.get_cmdline_user_args():
		InputRouter.pressed.emit(InputRouter.KEYBOARD, &"x")
		InputRouter.released.emit(InputRouter.KEYBOARD, &"x")
	await _frames(60)
	var lobby = main.get("_lobby_layer").get_child(0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--board="):
			lobby._board_idx = int(a.get_slice("=", 1))
			lobby._refresh()
			await _frames(10)
		elif a.begins_with("--rt="):
			# Siegpunkt-Ziel n-mal erhöhen (RT, Platz 1).
			for k in int(a.get_slice("=", 1)):
				InputRouter.pressed.emit(InputRouter.KEYBOARD, &"rt")
				InputRouter.released.emit(InputRouter.KEYBOARD, &"rt")
			await _frames(10)
	var root: Control = lobby.get_child(0).get_child(0)
	print("LOBBY Mindesthöhe gesamt %d, Kopf %d, Karten %d, Leiste %d" % [root.get_combined_minimum_size().y, root.get_child(0).get_combined_minimum_size().y, root.get_child(1).get_combined_minimum_size().y, root.get_child(2).get_combined_minimum_size().y])
	for c in lobby._cards:
		print("  Karte ", c.panel.get_combined_minimum_size())
	get_viewport().get_texture().get_image().save_png(_out)
	print("LOBBY_SHOT ", _out, " ", get_viewport().get_visible_rect().size)
	Audio.quit_game(0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
