extends Node
## Hilfe für ladezeit.gd: Übersetzungszeit der Skriptgruppen in einem frischen Prozess, in Ladereihenfolge.
## godot --path . --headless res://tools/ladezeit_compile.tscn -- [--order=menu,game,archipel]
##   [--deps=res://scripts/ui/main_menu.gd] (die direkten preloads eines Skripts einzeln, ab 5 ms)
## Was das Hauptmenü vor seinem ersten Bild nicht braucht, gehört in scripts/core/late_load.gd.
const GROUPS := {
	"menu": ["res://scripts/ui/main_menu.gd", "res://scripts/ui/menu_backdrop.gd", "res://scripts/ui/lobby.gd", "res://scripts/ui/ui_theme.gd"],
	"board": ["res://scripts/view/board_view.gd"],
	"theme": ["res://scripts/ui/ui_theme.gd"],
	"mainmenu": ["res://scripts/ui/main_menu.gd"],
	"backdrop": ["res://scripts/ui/menu_backdrop.gd"],
	"lobby": ["res://scripts/ui/lobby.gd"],
	"core": ["res://scripts/core/game.gd"],
	"bot": ["res://scripts/ai/bot.gd"],
	"fx": ["res://scripts/view/fx.gd"],
	"hud": ["res://scripts/game/hud.gd"],
	"game": ["res://scripts/game/game_screen.gd"],
	"archipel": ["res://scripts/archipel/a_screen.gd"],
	"tutorial": ["res://scripts/game/tutorial.gd"],
	"online": ["res://scripts/net/online_session.gd"],
	"main": ["res://scripts/main.gd"],
}
func _ready() -> void:
	var order := "menu,board,game,archipel,tutorial,online,main"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--order="):
			order = a.get_slice("=", 1)
	var parts: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--deps="):
			# Direkte preloads eines Skripts der Reihe nach, jedes mit allem, was es selbst noch braucht.
			var src := FileAccess.get_file_as_string(a.get_slice("=", 1))
			var re := RegEx.create_from_string("preload\\(\"(res://[^\"]+\\.gd)\"\\)")
			for m in re.search_all(src):
				var t := Time.get_ticks_usec()
				load(m.get_string(1))
				var ms := (Time.get_ticks_usec() - t) / 1000
				if ms >= 5:
					parts.append("%s=%d" % [m.get_string(1).get_file(), ms])
			print("DEPS|", "|".join(parts))
			get_tree().quit()
			return
	for g in order.split(","):
		var t := Time.get_ticks_usec()
		for p in GROUPS[g]:
			load(p)
		parts.append("%s=%d" % [g, (Time.get_ticks_usec() - t) / 1000])
	print("COMPILE|", "|".join(parts))
	get_tree().quit()
