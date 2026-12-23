extends Node
## Spielertafeln mit Porträt, Wappenschild und Ladering der Volksfähigkeit (bereit, lädt, leer) für Vorher/Nachher.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 --resolution 1920x1080 res://tools/wappen_shots.tscn --
##   --out=<ordner> [--prefix=nachher] [--ui=125]
## Speichert <prefix>_<breite>x<hoehe>[_ui125].png (ganzes Bild) und dazu _tafeln.png (Tafeln, doppelt vergrößert).

const Game = preload("res://scripts/core/game.gd")
const Hud = preload("res://scripts/ui/hud.gd")

var _out := ""
var _prefix := "nachher"
var _ui := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--prefix="):
			_prefix = v
		elif a.begins_with("--ui="):
			_ui = int(v)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("wappen_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	if _ui > 0:
		get_tree().root.content_scale_factor = _ui / 100.0
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json"), ["waldlaeufer", "bergvolk", "seefahrerbund", "handelsliga"], 5)
	g.phase = Game.Phase.MAIN
	g.active = 0
	var cd: int = g.ability_cooldown(0)
	var charges := [cd, maxi(0, cd - 1), 1, 0]
	for i in 4:
		g.players[i].ability_charge = mini(charges[i], g.ability_cooldown(i))
	var bg := ColorRect.new()
	bg.color = Color("3f8f95")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var hud = Hud.new()
	add_child(hud)
	hud.update_players(g)
	for k in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var tag := "%s_%dx%d%s" % [_prefix, img.get_width(), img.get_height(), "_ui%d" % _ui if _ui > 0 else ""]
	img.save_png(_out.path_join(tag + ".png"))
	# Ausschnitt der Tafeln: linke Spalte, oberer Teil.
	var crop := Rect2i(0, 0, img.get_width() / 4, img.get_height() * 62 / 100)
	var part := img.get_region(crop)
	part.resize(part.get_width() * 2, part.get_height() * 2, Image.INTERPOLATE_NEAREST)
	part.save_png(_out.path_join(tag + "_tafeln.png"))
	get_tree().quit(0)
